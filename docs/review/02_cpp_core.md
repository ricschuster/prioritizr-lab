# 02 C++ core review

Area 2 of `docs/design/01_code_review_plan.md`. Target: prioritizr `main` at
commit `e128ed9f`. All `file:line` references are at that commit.

Reproduction scripts live with each finding. They were run against a scratch
install of `e128ed9f` (R 4.6.1, highs solver).

Status: in progress (paused 2026-12-04). See "Coverage so far" at the end.

## Findings

### C1. Appending a constraint picks its row from the last `A_i`, not the row count

- **Severity**: bug (silent wrong result)
- **Status**: confirmed
- **Where**: `src/optimization_problem.cpp:295-297` (append),
  `src/optimization_problem.cpp:261-277` (remove)

`rcpp_append_optimization_problem_linear_constraints()` sets the first new
row to `max(_A_i) + 1`. Every other component uses `_rhs.size()`. The two
differ whenever the last row(s) of the problem have no nonzero coefficients.
The new coefficients then land in that empty row, while the new `rhs` and
`sense` go to the next index, which ends up with no coefficients. The new
constraint is effectively dropped and an existing row is rewritten.

`rcpp_remove_optimization_problem_last_linear_constraint()` has the matching
problem: it takes the row to delete from `_A_i.back()`, so after an append
whose row was empty it deletes the coefficients of an earlier constraint
while popping the `rhs` of the empty one.

Empty rows are easy to get: `drop0()` on an all-zero objective (both callers
use it), or a target row for a feature whose amounts are all zero (problem()
only warns about such features).

Callers: `R/Solver-class.R:222` and `:252` (hierarchical multi-objective
approach), `R/calibrate_cohon_penalty.R:310`, `:335`, `:359`.

**Reproduction 1, mechanism** (direct `OptimizationProblem` calls): start from
one target row `x1 + x2 + x3 >= 2`, append an all-zero row (rhs 10), then a
row `5x1 + 5x2 + 5x3 <= 1`.

```
after 2 appends: A rows = (1,1,1), (5,5,5), (0,0,0); rhs = 2, 10, 1
after 2 removes: A rows = (0,0,0); rhs = 2
```

The `(5,5,5)` coefficients sit on the row with rhs 10. After both removals
the original target row has lost its coefficients, so the problem reads
`0 >= 2` and is infeasible.

**Reproduction 2, user level** (hierarchical approach): `p1` is
min shortfall with a 30% budget on `get_sim_features()[[4:5]]`; `p2` is
min set with relative targets of 0.2 on three features whose last one is all
zeros. `multi_problem(p1, p2) %>% add_hier_approach(rel_tol = 0.01,
priority = c(2, 1))`.

| run | obj1 shortfall of result | allowed max (optimum x 1.01) |
| --- | --- | --- |
| last feature all zero | 1.108 | 0.612 |
| control, real third feature | 0.606 | 0.612 |

The tolerance constraint from the first objective is dropped, so the result
is far worse on the higher-priority objective than the user asked for.

**Fix direction**: use `ptr->nrow()` as the first new row in append; in
remove, delete the row `nrow() - 1` and only pop `A` entries with that row
index. The R-side check in `optimization_problem()`
(`R/optimization_problem.R:139`, `max(x$A_i) == length(x$rhs) - 1`) encodes
the same wrong assumption and rejects valid problems whose last row is empty.

### C2. Expanded formulation offsets objective rows from the last `A_i`

- **Severity**: bug (silent wrong result)
- **Status**: confirmed for min shortfall; same code in six more objectives
- **Where**: `src/rcpp_apply_min_shortfall_objective.cpp:25`,
  `rcpp_apply_max_cover_objective.cpp:21`,
  `rcpp_apply_max_n_targets_met_objective.cpp:25`,
  `rcpp_apply_max_wtd_sum_objective.cpp:24`,
  `rcpp_apply_max_phylo_objective.cpp:29`,
  `rcpp_apply_min_largest_shortfall_objective.cpp:25`,
  `rcpp_apply_min_penalties_objective.cpp:20`

Same root cause as C1. In the expanded formulation, these objectives compute
the first target row as `*_A_i.rbegin() - n_targets + 1`, assuming the last
target row has at least one coefficient. When the last target's feature is
all zeros, the offset is one too small. Every shortfall (or met/present)
variable and the budget row shift up by one: the first feature's variable
lands on a `pu_ijz` row and the budget coefficients land on the last target
row.

**Reproduction**: `problem(get_sim_pu_raster(), f)` with `f` = first three
simulated features, last one multiplied by zero,
`add_min_shortfall_objective(budget = 10% of total cost)`,
`add_relative_targets(0.2)`, binary decisions, highs.

| run | `spp_met` columns on rows | target rows | objective compressed | objective expanded |
| --- | --- | --- | --- | --- |
| control | 271, 272, 273 | 271, 272, 273 | 1.557 | 1.557 |
| last feature zero | 270 (`pu_ijz`), 271, none | 271, 272, 273 | 1.036 | 0 |

The expanded solve reports a shortfall of 0 (all targets met) when the true
optimum is 1.036. The expanded formulation is chosen automatically when a
constraint needs it (for example feature contiguity), or by
`compressed_formulation = FALSE`.

**Fix direction**: use `ptr->_rhs.size()` (the number of rows already
present) for `A_extra_nrow`, as the constraint and penalty code already does.

### C3. Cuts portfolio forbids far more than the previous solution

- **Severity**: bug (wrong portfolio), pending a check on intent
- **Status**: confirmed
- **Where**: `src/rcpp_forbid_solution.cpp:13-16`

The comment says "convert 1s to 1 and 0s to -1", but the code does
`solution[i] *= 2; solution[i] -= 0;`, giving coefficients 2 and 0. With
`rhs = k - 1` (k = units selected), the cut reads
`2 * sum(x_i for selected i) <= k - 1`, so every later solution may share at
most (k-1)/2 of the previous solution's units. The canonical no-good cut,
which the comment describes and the docs promise ("forbid previously
obtained solutions"), uses `2x - 1`. The line has been unchanged since
2017 (`7ca1f667`).

Two related risks in the same function: the cut spans every column,
including continuous auxiliary variables, and `solution` arrives as an
`IntegerVector`, so a solver value of `0.9999999` truncates to 0.

**Reproduction**: `problem(get_sim_pu_raster(), get_sim_features())`, min set,
relative targets 0.1, binary, highs with `gap = 0`,
`add_cuts_portfolio(3)`.

| | units selected | cost | overlap with solution 1 |
| --- | --- | --- | --- |
| solution 1 | 10 | 1978.9 | |
| solution 2 (cuts portfolio) | 10 | 1985.7 | 4 |
| solution 3 (cuts portfolio) | 10 | 1988.2 | 4 |
| second solution, canonical cut | 10 | 1979.6 | 7 |

**Fix direction**: `solution[i] -= 1`, restrict the cut to planning unit
columns, and round rather than truncate. Ask Jeff whether the extra
diversity was ever intended before changing it, since it alters user-visible
portfolios.

### C4. Sized constructor reserves `_rhs` by columns and bounds by rows

- **Severity**: perf (pre-allocation only, no effect on results)
- **Status**: confirmed by reading
- **Where**: `src/optimization_problem.h:18`, `:21-22`

`_rhs` (one per row) is reserved with `ncol`; `_lb` and `_ub` (one per
column) with `nrow`. In practice `rcpp_new_optimization_problem()` is always
called with its defaults (`R/optimization_problem.R:98`), so all three are
1e6 and the swap does nothing today. The bigger point for workstream 2 is
the defaults themselves: every `compile()` reserves 1e6 entries in eleven
vectors, four of them `std::string` (about 32 bytes each), roughly 180 MB of
address space before any data, whatever the problem size.

### C6. Cost constraints are dropped when the costs sum to zero or less

- **Severity**: bug (silent wrong result, edge case)
- **Status**: confirmed
- **Where**: `src/rcpp_apply_cost_constraints.cpp:24`, `:46`

The constraint row is only added when `total_cost > 1e-15` (or the zone's
total, for per-zone budgets). The intent is to skip an all-zero row, but the
test is on the signed sum, so negative or mixed-sign cost data that net to
zero or below also skip it. There is no message.

**Reproduction**: `problem(-get_sim_pu_raster(), get_sim_features())`,
min set, relative targets 0.1, binary,
`add_cost_constraints(budget = -1000, sense = ">=")`. The compiled problem
has 0 rows with id `budget`, and the solution's total cost is -18487, which
breaks the `>= -1000` constraint.

**Fix direction**: test for any nonzero coefficient (`data.n_nonzero > 0`
or `accu(abs(...))`) instead of the signed sum. If an all-zero row is
skipped, decide whether that should warn, since with `>=` and a positive
budget the honest answer is infeasible.

### C7. Knapsack boundary penalties accept a negative penalty when `data` is NULL

- **Severity**: bug (wrong solution)
- **Status**: confirmed
- **Where**: `R/add_boundary_penalties.R:355-389` (guard),
  `src/rcpp_apply_boundary_penalties2.cpp:163-236` (formulation)

The knapsack linearization only works when the auxiliary variable `b_i` is
pushed down by the objective, that is when `penalty * zones` is positive.
The R guards (`all_positive(penalty)`, `all_positive(zones)`) sit inside
`if (!is.null(data))`, so with the default `data = NULL` a negative penalty
reaches the C++. There, every `b_i` goes to its upper bound of 1 (it is not
tied to `x_i`), and the shared-boundary term becomes a constant. The solver
then optimizes cost plus exposed boundary only and reports a meaningless
objective.

**Reproduction**: `problem(get_sim_pu_raster(), get_sim_features())`, min
set, relative targets 0.1, binary, highs with `gap = 0`,
`add_boundary_penalties(penalty = -20, method = m)`. True objective is
cost + penalty x `eval_boundary_summary()`.

| method | solver objective | true objective of its solution |
| --- | --- | --- |
| simple | 1812.59 | 1812.59 |
| knapsack | 502.09 | 1867.09 |

With `penalty = -0.5` the two methods happen to pick the same units, but
the knapsack solver objective is still wrong (1942.10 vs 1976.22).

**Fix direction**: move the penalty and zones positivity checks out of the
`data` branch. The `zones` check also needs to run when `zones` is the
default diagonal matrix (it passes then).

### C8. `clamp = TRUE` drops the neighbor requirement for locked-in units

- **Severity**: bug or undocumented behavior (ask Jeff which)
- **Status**: confirmed
- **Where**: `src/rcpp_apply_neighbor_constraints.cpp:67-70`, `:108`

A connection counts as feasible only if `_lb[curr_i] < 0.5`, that is, only
if the unit *itself* is not locked in. So with `clamp = TRUE` a locked-in
unit has no feasible connections, its clamped k is `min(k, 0) = 0`, and its
neighbor constraint becomes `0 >= 0`. The docs for `clamp` only describe
lowering k to the number of feasible neighbors. The neighbor's own lock-out
is already handled by `_ub[curr_j]`, so the `_lb[curr_i]` test may have been
meant for something else.

**Reproduction**: `problem(get_sim_pu_raster(), get_sim_features())`, min
set, relative targets 0.05, binary, highs with `gap = 0`, cell 45 locked in
(3 non-NA rook neighbors), `add_neighbor_constraints(k = 2, clamp = cl)`.

| clamp | cell 45 selected | its selected neighbors |
| --- | --- | --- |
| TRUE | yes | 0 |
| FALSE | yes | 2 |

**Fix direction**: drop the `_lb[curr_i]` condition so locked-in units are
clamped to their feasible neighbor count like any other unit, or document
the current behavior if it was intended.

### C9. Contiguity constraints exclude valid connected solutions

- **Severity**: bug (suboptimal solutions, possibly false infeasibility)
- **Status**: confirmed for `add_contiguity_constraints()`; same
  construction in `add_feature_contiguity_constraints()` (suspected)
- **Where**: `R/add_contiguity_constraints.R:338-339`,
  `src/rcpp_apply_contiguity_constraints.cpp:135-203`;
  `R/add_feature_contiguity_constraints.R:442-443`,
  `src/rcpp_apply_feature_contiguity_constraints.cpp:174-246`

The R side reduces the adjacency matrix to its lower triangle before the
C++ builds one arc variable per entry. So every arc runs from the
higher-index unit to the lower-index one. The constraints are: an arc can be
on only if its tail is selected (`c1`), each unit has at most one incoming
arc and only if selected (`c2`), and the number of arcs is the number of
selected units minus one (`c3`). Together these mean exactly one selected
unit has no incoming arc, so every other selected unit needs a selected
neighbor *with a higher index*. A connected set with two "local maxima"
(selected units whose selected neighbors all have lower indices) is
therefore infeasible, even though it is connected.

The one-way orientation does rule out cycles. That is why the constraints
never accept a disconnected solution: a 2x2 cycle plus an isolated cell
was tested and rejected. But they reject some connected ones too.

**Reproduction**: a 5x5 raster (`crs = "local"`), cost 10 everywhere except
cost 1 on cells 1, 2, 3, 6, 11 (an L along the top row and left column).
Feature `a` only in cell 3, feature `b` only in cell 11, absolute targets of
1, min set, binary, highs with `gap = 0`, `add_contiguity_constraints()`.

| | units | cost | connected |
| --- | --- | --- | --- |
| the L, cells 1, 2, 3, 6, 11 | 5 | 5 | yes (rook) |
| solution returned | 5 (cells 3, 8, 11, 12, 13) | 32 | yes |
| solution with the L locked in | 8 (the L plus 8, 12, 13) | 35 | yes |

Cells 3 and 11 are both local maxima in the L, so the solver must either
avoid the L or add cells until only one local maximum remains.

On real data the effect depends on shape: compact blobs are rarely affected,
but corridors, L shapes and irregular polygons with arbitrary ids will be.
It can also make a problem infeasible when the locked-in units already
contain two local maxima that no extra selection can fix.

**Fix direction**: allowing arcs in both directions would bring cycles
back, so this needs a sound connectivity formulation (for example a
single-commodity flow from a chosen root, or Önal and Briers' original
model with a root indicator). That is a design decision with solve-time
cost and belongs in an ADR and a conversation with Jeff, not a one-line
patch.

### C5. `std::accumulate` with an `int` seed in the multi-objective compiler

- **Severity**: risk
- **Status**: suspected (not reproduced; needs a very large problem)
- **Where**: `src/rcpp_compile_multi_obj_problem.cpp:83`, `:86`, `:88`, `:93`

The seed `0` makes each sum an `int`, so `size_t` counts are narrowed on
every addition. Total nonzeros above 2^31 across the constituent problems
would overflow. Use `std::size_t{0}` as the seed.

## Coverage so far

Read: `optimization_problem.{h,cpp}`, `functions.{h,cpp}`, `package.h`,
`rcpp_add_rij_data.cpp`, `rcpp_apply_decisions.cpp`,
`rcpp_add_zones_constraints.cpp`, `rcpp_forbid_solution.cpp`,
`rcpp_compile_multi_obj_problem.cpp`, the min set, min shortfall, max cover,
max phylo, min largest shortfall and min penalties objectives, linear,
locked, bounded, cost, neighbor, contiguity, feature contiguity and xor
(both) constraints, linear, boundary (both) and connectivity penalties,
`rcpp_convert_ref_point_method.cpp`, `rcpp_boundary.cpp`,
`rcpp_connectivity.cpp`, `rcpp_asym_connectivity.cpp`,
`rcpp_absolute_amount_held_by_solution.cpp`,
`rcpp_list_to_matrix_indices.cpp`, `rcpp_ferrier_score.cpp`.

Checked and found no problem:

- xor constraints: the modulo on 1-based indices still compares planning
  units correctly; xor2 deduplicates conflicts correctly.
- `rcpp_ferrier_score.cpp:31-37` assigns into `out` while iterating it,
  which looked unsafe when a score is 0. A pure-R port of the formula
  matched the C++ on 29 entries with zero-target features, so no bug shown.

Notes to write up (not yet findings):

- `rcpp_apply_min_penalties_objective.cpp:80-87`: the dummy constraint puts
  its coefficient on row 0 but its rhs on a new row (same family as C1;
  only reachable when the problem has no coefficients at all).
- `rcpp_connectivity.cpp:106-109`: scaling each row and column of a CSC
  sparse matrix in a loop is about O(n_pu x nnz) per zone pair. Perf
  candidate for `eval_connectivity_summary()`.
- `rcpp_apply_connectivity_penalties.cpp:76-109`: a symmetric matrix makes
  two auxiliary variables (and up to six rows) per pair. Perf candidate.
- `rcpp_ferrier_score.cpp:101`: standard deviation is
  `sqrt(ss - (s^2 / n) / n)`, not `sqrt((ss - s^2 / n) / n)`. Check against
  the Marxan or C-Plan source before calling it a bug.
- `R/optimization_problem.R:125`: `assertthat::noNA(is.na(x$vtype))` always
  passes; `:121` compares `length(x$rhs)` with `length(number_of_features)`
  (always 1). Area 1 material.

Not yet read: `rcpp_apply_max_n_targets_met_objective.cpp`,
`rcpp_apply_max_wtd_sum_objective.cpp`,
`rcpp_apply_asym_connectivity_penalties.cpp`, `rcpp_branch_matrix.cpp`,
`rcpp_ferrier_score.h`, `RcppExports.cpp` (generated). C5 should move after
C9 when the file is tidied. The reproduction scripts are in the session
scratchpad and still need copying into this repo next to the findings.
