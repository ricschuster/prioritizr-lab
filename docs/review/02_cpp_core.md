# 02 C++ core review

Area 2 of `docs/design/01_code_review_plan.md`. Target: prioritizr `main` at
commit `e128ed9f`. All `file:line` references are at that commit.

Wording: no finding is called a bug until a prioritizr maintainer agrees.
"Suspected bug" means the behaviour looks wrong to us against the
documentation or the formulation; "reproduced" means the behaviour was
shown by running code, not that it is wrong. See
`docs/decisions/0002-no-bug-label-without-maintainer.md`.

Reproduction scripts are in `repro/02_cpp_core/` (index in its README). They
were run against a clean install of `e128ed9f` (R 4.6.1, highs solver).

Status: complete as of 2026-12-04. See "Coverage" at the end.

## Findings

### C1. Appending a constraint picks its row from the last `A_i`, not the row count

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced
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

```text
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

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced for min shortfall; same code in six more objectives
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

- **Severity**: suspected bug (unexpected portfolio), pending a check on intent
- **Status**: reproduced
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
- **Status**: read in the code
- **Where**: `src/optimization_problem.h:18`, `:21-22`

`_rhs` (one per row) is reserved with `ncol`; `_lb` and `_ub` (one per
column) with `nrow`. In practice `rcpp_new_optimization_problem()` is always
called with its defaults (`R/optimization_problem.R:98`), so all three are
1e6 and the swap does nothing today. The bigger point for workstream 2 is
the defaults themselves: every `compile()` reserves 1e6 entries in eleven
vectors, four of them `std::string` (about 32 bytes each), roughly 180 MB of
address space before any data, whatever the problem size.

### C6. Cost constraints are dropped when the costs sum to zero or less

- **Severity**: suspected bug (unexpected result, no warning, edge case)
- **Status**: reproduced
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

- **Severity**: suspected bug (unexpected solution)
- **Status**: reproduced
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

- **Severity**: documentation
- **Status**: reproduced
- **Where**: `src/rcpp_apply_neighbor_constraints.cpp:67-70`, `:108`

**Verification** (`07_verification.md`, 2026-12-04): real but plausibly
intended. `NEWS.md:411-416` says `clamp = TRUE` will "not apply this
constraint to any locked in or locked out planning units". Only the help
text for `clamp` is silent, so this is a documentation fix.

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

### C9. Contiguity constraints appear to exclude some connected solutions

- **Severity**: suspected bug (suboptimal solutions, possibly false infeasibility)
- **Status**: reproduced for `add_contiguity_constraints()`; same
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
- **Status**: not reproduced (needs a very large problem)
- **Where**: `src/rcpp_compile_multi_obj_problem.cpp:83`, `:86`, `:88`, `:93`

The seed `0` makes each sum an `int`, so `size_t` counts are narrowed on
every addition. Total nonzeros above 2^31 across the constituent problems
would overflow. Use `std::size_t{0}` as the seed.

### C10. Budget-limited objectives turn `=` and `<=` targets into hard constraints

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced for `add_max_n_targets_met_objective()`; same
  construction in max phylo, min shortfall and min largest shortfall
  (by reading)
- **Where**: `src/rcpp_apply_max_n_targets_met_objective.cpp:35-36`,
  `:74-75`; `src/rcpp_apply_max_phylo_objective.cpp:47-48`, `:101-102`;
  `src/rcpp_apply_min_shortfall_objective.cpp:35-36`, `:74-75`;
  `src/rcpp_apply_min_largest_shortfall_objective.cpp:35-36`, `:66-67`

`add_manual_targets()` accepts `sense` values `">="`, `"<="` and `"="`, and
nothing on the R side restricts which objectives may use them. The max n
targets met objective writes each target as
`sum_i r_ij x_i - t_j y_j (sense_j) 0` with a binary `y_j`. That indicator
trick is only valid for `>=` with nonnegative data, where `y_j = 0` makes the
row `sum >= 0`, which is always true. For the other senses `y_j = 0` does not
switch the row off:

- `"="`: `y_j = 0` forces the amount held to be exactly 0, so the solver
  may not select any unit that contains the feature unless it hits the
  target exactly.
- `"<="`: `y_j = 0` forces `sum <= 0`, which is stricter than `y_j = 1`, so
  the solver always sets `y_j = 1` and the limit becomes a hard constraint
  that is counted as "met" whatever happens to the other targets.
- `">="` with negative feature data (allowed with the compressed
  formulation): `y_j = 0` still forces `sum >= 0`, a hidden constraint.
  Not reproduced.

The documented formulation (`R/add_max_n_targets_met_objective.R`, roxygen
"Mathematical formulation") only covers `>=`. Max phylo uses the same
`-t * y` row. In min shortfall and min largest shortfall the shortfall
variable can only tighten a `"<="` row (`sum + t * s <= t`), so a `"<="`
target is a hard limit and its shortfall is always 0.

**Reproduction**: `problem(get_sim_pu_raster(), c(f1, f2, f3))` where `f1`
and `f2` are the first two simulated features and `f3` holds 1 unit in
every planning unit. Max n targets met with a budget of 15% of total cost,
absolute targets `f1 >= 8`, `f2 >= 3` and a third target on `f3`, binary,
highs with `gap = 0`.

| target on `f3` | units | objective | held f1 / f2 / f3 | true optimum |
| --- | --- | --- | --- | --- |
| `>= 2.5` (control) | 10 | 3 | 8.82 / 3.12 / 10 | 3 |
| `= 2.5` (cannot be met exactly) | 0 | 0 | 0 / 0 / 0 | 2 |
| `<= 0.5` (met only by selecting nothing) | 0 | 1 | 0 / 0 / 0 | 2 |

In both non-`>=` runs the solver returns an empty selection, because
meeting the `f1` and `f2` targets would require holding some `f3`.

**Fix direction**: either reject non-`>=` senses (and negative data) for
these objectives in R with a clear message, or use a sound indicator
formulation: for `<=`, `sum <= t y + U (1 - y)` with `U` the sum of
positive amounts; for `=`, both bounds; for `>=` with negative data,
`sum >= t y + L (1 - y)` with `L` the sum of negative amounts. Rejecting is
the smaller change and matches the documented formulation.

### C11. Asymmetric connectivity counts the diagonal, which the documented formula does not appear to include

- **Severity**: documentation
- **Status**: reproduced
- **Where**: `src/rcpp_apply_asym_connectivity_penalties.cpp:94-97`;
  documented formula `R/add_asym_connectivity_penalties.R:42-51`

**Verification** (`07_verification.md`, 2026-12-04): real but plausibly
intended. The inherited "Data format" section says diagonal cells "are
treated as weights which indicate that planning units are more desirable",
and the tests check this, so only the formula leaves the diagonal out. A
documentation fix, not a behaviour question for Jeff.

The documented penalty is
`p * sum_ij X_i D_ij - p * sum_ij X_i X_j D_ij`. For a diagonal entry
(`i = j`, same zone) the two terms cancel for binary `X`, so self
connectivity should have no effect. The C++ instead skips the first term
for diagonal entries and adds only the second, so each diagonal value
becomes a reward of `-p * D_ii * X_i` on the planning unit. Self
recruitment on the diagonal is common in larval dispersal matrices, so this
is not only a corner case. `eval_asym_connectivity_summary()`
(`src/rcpp_asym_connectivity.cpp`) also counts the diagonal as retained
connectivity, so the code is internally consistent; it is the docs that
disagree.

**Reproduction**: 4x4 raster (`crs = "local"`), cost 1 everywhere, one
feature with 1 unit everywhere, absolute target 4, min set, binary, highs
with `gap = 0`. `D` has 60 random off-diagonal entries and a diagonal of 0
except 5 in cells 13 to 16. `add_asym_connectivity_penalties(1, data = D)`.

| `D` | cells selected | solver objective | documented formula |
| --- | --- | --- | --- |
| with diagonal | 13, 14, 15, 16 | -10.05 | 9.95 |
| diagonal zeroed | 5, 7, 12, 16 | 5.47 | 5.47 |

Under the documented formula the diagonal is irrelevant, so the second
solution (5.47) is also optimal for the first problem, yet the solver
returns one worth 9.95. The objective gap is exactly `p * sum(D_ii x_i)`
(20).

**Fix direction**: decide with Jeff which is intended. If the reward is
wanted, document the diagonal term in the formulation section; if not,
skip diagonal entries in the same-zone branch (or zero them in R).

### C12. Ferrier score standard deviation may not measure spread

- **Severity**: suspected bug (unexpected importance scores), pending a check against the
  original C-Plan code
- **Status**: read (shown by algebra; no authoritative source code found)
- **Where**: `src/rcpp_ferrier_score.cpp:96-103`; the test oracle
  `tests/testthat/helper_ferrier_scores.R` (`internal_calculate_standard_dev`)
  has the same expression, so the tests cannot catch it

**Verification** (`07_verification.md`, 2026-12-04): holds by algebra. The
code computes `sqrt(Q - (S^2 / n) / n)`, a population standard deviation
with a misplaced parenthesis: (1, 2, 3, 4, 10) gives 10.68 against 3.16,
and five equal values give 10, not 0. The reference formula is still not
found.

The code computes `sqrt(ss - (s^2 / n) / n)`, where `s` and `ss` are the
(leave-one-out, rescaled) sum and sum of squares of a feature's amounts over
`n` planning units. The population standard deviation is
`sqrt((ss - s^2 / n) / n)`, that is `sqrt(ss / n - mean^2)`. Ferrier et al.
(2000) use the mean and standard deviation of the per-unit amounts to
approximate, via the central limit theorem, the distribution of the amount
held by a random set of units; the rest of the code (`adj_sd` scaling by
`sqrt(portfolio_size) / portfolio_size`, comparing against
`target / portfolio_size`) is consistent with that reading. The expression
as written is not a standard deviation: for a feature with the same amount
in every unit it returns a positive value (about `sqrt(n - 1)` for amounts
of 1) instead of 0.

I could not find C-Plan's source or another reference implementation to
rule out a deliberate, bug-compatible port. Marxan's
`heuristics.cpp` "Irreplaceability" is a different heuristic.

**Reproduction** (pure-R port of the C++, checked equal to
`rcpp_ferrier_score()` to machine precision, with a switchable SD): constant
amounts over 100 units give an SD of 9.95 as written and 0 for the
population SD. On a random 4 x 30 `rij` (60% density, amounts 1 to 10,
relative targets 0.1, 0.3, 0.5, 0.3, 12 units selected), the total score
per feature is:

| SD used | feature 1 | feature 2 | feature 3 | feature 4 |
| --- | --- | --- | --- | --- |
| as written (line 101) | 0.115 | 0.161 | 0.143 | 0.163 |
| population SD | 0.012 | 0.551 | 1.48 | 0.641 |

The largest change in a single score is 0.39. The inflated SD flattens the
normal tail probabilities, so scores are pulled toward each other and the
ranking of units by importance changes.

**Fix direction**: confirm the intended formula with Jeff (and Brandon
Edwards, who wrote the R reference implementation), then fix both the C++
and the test helper and add a test with constant amounts.

### C13. Min penalties dummy constraint lands on the first target row

- **Severity**: suspected bug (unexpected result, no warning, narrow edge case)
- **Status**: reproduced
- **Where**: `src/rcpp_apply_min_penalties_objective.cpp:80-87` (target rows
  pushed at `:38-45`)

With no budget and a single zone, the objective adds a dummy row
`0.1 x_0 <= 1` when the matrix has no coefficients yet (`ncell() == 0`),
so that solvers get at least one constraint. Its coefficient is placed on
row 0, but its `rhs` and sense are pushed as a new row. This is the C1
family again. When there are no targets, row 0 is the new row and all is
well, which is the common case. When targets exist but every targeted
feature has zero amount everywhere (`problem()` only warns), the target rows
are already present and empty, so the `0.1` lands on the first target row.
That row changes from `0 >= t` (infeasible for `t > 0`) to
`0.1 x_0 >= t`, which is feasible for `t <= 0.1`.

**Reproduction**: `problem(get_sim_pu_raster(), f)` with the first two
simulated features, the first multiplied by 0;
`add_min_penalties_objective(budget = NULL)`, a manual absolute target of
0.05 on the zero feature only, `add_boundary_penalties(1)`, binary, highs.
The compiled row 1 (`spp_target`) reads `0.1 x_1 >= 0.05` and the `dum_mp`
row has no coefficients. Instead of reporting infeasibility, solve returns
a solution with planning unit 1 selected and 0 of the targeted feature
held.

**Fix direction**: use `ptr->_rhs.size()` as the row index for the dummy
coefficient (as in C1), or drop the dummy row and handle "no constraints" in
the solver wrappers. Low priority; fix with C1 and C2.

### C14. `rcpp_connectivity()` is quadratic in the number of planning units

- **Severity**: perf
- **Status**: reproduced (timing)
- **Where**: `src/rcpp_connectivity.cpp:33-36`; callers
  `R/eval_connectivity_summary.R:303`, `:318`

To zero out unselected units, the function scales each row and each column
of a CSC sparse matrix in a loop over planning units. Armadillo's sparse
row access scans every column, so each zone pair costs roughly
O(n_pu x nnz) instead of O(nnz). The result is just
`sum_ij D_ij s_i s_j`, which a single pass over the nonzeros gives.

**Reproduction**: rook adjacency of a square grid, random 0/1 solution,
`prioritizr:::rcpp_connectivity()` against a one-line sum over the nonzero
entries (same value in every case):

| planning units | nonzeros | `rcpp_connectivity()` | nonzero sum |
| --- | --- | --- | --- |
| 2,500 | 9,800 | 0.12 s | < 0.01 s |
| 10,000 | 39,600 | 1.9 s | < 0.01 s |
| 19,881 | 78,960 | 8.5 s | < 0.01 s |
| 40,000 | 159,200 | 38.8 s | < 0.01 s |

`eval_connectivity_summary()` calls it once overall and again for each zone,
so a multi-zone problem with 10^5 units takes many minutes for a summary
statistic.

**Fix direction**: iterate over the nonzeros as `rcpp_asym_connectivity()`
already does (`out += v * s(i, z1) * s(j, z2)`, keeping the zero diagonal
rule for `z1 != z2`). Good first candidate for the workstream 2 harness.

### C15. `rcpp_branch_matrix()` rescans the edge list for every ancestor step

- **Severity**: perf (minor)
- **Status**: reproduced (timing)
- **Where**: `src/rcpp_branch_matrix.cpp:219-235`; callers
  `R/branch_matrix.R:47`, `:63`, used by `add_max_phylo_div_objective()`
  and `add_max_phylo_end_objective()`

For each tip, the loop walks up to the root and finds each node's parent
edge with `std::find` over the whole edge column, so the cost is
O(n_tips x depth x n_edges). Building a node-to-edge index once makes it
O(nnz of the output). On random trees this does not matter (4,000 tips in
0.08 s), but on unbalanced (caterpillar) trees it does: 1,000 tips 0.18 s,
2,000 tips 1.1 s, 4,000 tips 8.0 s, 8,000 tips 61 s, where the output
itself is only 32 million ones.

**Fix direction**: precompute `parent_edge[node]` in one pass over `edge`,
then walk it. A malformed `edge` matrix with a cycle would also loop
forever today; `ape::as.phylo()` checks make that unlikely, so no separate
finding.

## Coverage

Read in full (prioritizr `src/` at `e128ed9f`):

- Core: `optimization_problem.{h,cpp}`, `functions.{h,cpp}`, `package.h`,
  `rcpp_add_rij_data.cpp`, `rcpp_apply_decisions.cpp`,
  `rcpp_add_zones_constraints.cpp`, `rcpp_forbid_solution.cpp`,
  `rcpp_compile_multi_obj_problem.cpp`, `rcpp_convert_ref_point_method.cpp`.
- Objectives: `rcpp_apply_min_set_objective.cpp`,
  `rcpp_apply_min_shortfall_objective.cpp`,
  `rcpp_apply_max_cover_objective.cpp`,
  `rcpp_apply_max_n_targets_met_objective.cpp`,
  `rcpp_apply_max_wtd_sum_objective.cpp`,
  `rcpp_apply_max_phylo_objective.cpp`,
  `rcpp_apply_min_largest_shortfall_objective.cpp`,
  `rcpp_apply_min_penalties_objective.cpp`.
- Constraints: linear, locked, bounded, cost, neighbor, contiguity, feature
  contiguity, and both xor constraint files.
- Penalties: linear, both boundary penalty files,
  `rcpp_apply_connectivity_penalties.cpp`,
  `rcpp_apply_asym_connectivity_penalties.cpp`.
- Evaluation and utilities: `rcpp_boundary.cpp`, `rcpp_connectivity.cpp`,
  `rcpp_asym_connectivity.cpp`, `rcpp_absolute_amount_held_by_solution.cpp`,
  `rcpp_list_to_matrix_indices.cpp`, `rcpp_ferrier_score.{h,cpp}`,
  `rcpp_branch_matrix.cpp`.
- `RcppExports.cpp` (generated): skimmed; 64 wrappers, standard Rcpp
  boilerplate, nothing unusual.

R callers read where needed to judge reachability: `R/compile.R`,
`R/optimization_problem.R`, `R/add_manual_targets.R`, and the R6 `apply()`
methods of the objectives, penalties and constraints above.

Checked and found no problem:

- xor constraints: the modulo on 1-based indices still compares planning
  units correctly; xor2 deduplicates conflicts correctly.
- `rcpp_ferrier_score.cpp:31-37` assigns into `out` while iterating it,
  which looked unsafe when a score is 0. A pure-R port of the formula
  matched the C++ on 29 entries with zero-target features, so no bug shown
  (`f_ferrier.R`).
- `rcpp_apply_max_wtd_sum_objective.cpp:175-177`: the upper bound on each
  amount variable is `max(abundance, 0)`, which would be too tight with
  mixed-sign data, but the R side passes
  `feature_positive_abundances_in_planning_units()`, so it is the sum of
  positive amounts and correct.
- `rcpp_apply_connectivity_penalties.cpp:76-109` (noted earlier as making
  two auxiliary variables per symmetric pair): dropped. The R side reduces
  each matrix to `Matrix::tril()` first (`R/add_connectivity_penalties.R:599`),
  so there is one variable per unordered pair per zone pair. The only slip
  is that `n_non_zero` (`:59-62`) counts `z2 >= z1` while the loop visits
  all zone pairs, which under-reserves and costs a reallocation, nothing
  more. The same applies to `rcpp_apply_asym_connectivity_penalties.cpp:61-64`.
- `rcpp_apply_asym_connectivity_penalties.cpp:142` starts the row counter
  at `A_original_nrow - 1` on a `size_t`; with no rows this wraps and the
  first `++` brings it back to 0, which is well defined for unsigned types.

Handed to area 1 (R code, not findings that change results):

- `R/optimization_problem.R:121`: `assertthat::noNA(is.na(x$vtype))` always
  passes, since `is.na()` never returns `NA`. Should be
  `assertthat::noNA(x$vtype)`. `all_match_of()` on the next line likely
  catches `NA` anyway.
- `R/optimization_problem.R:125`: `length(x$rhs) >= length(x$number_of_features)`
  compares with `length()` of a scalar, so it only checks that there is at
  least one row. Probably meant `x$number_of_features`, but that would be
  wrong too for objectives without targets; best removed or rewritten.
- `R/optimization_problem.R:139` (`max(x$A_i) == length(x$rhs) - 1`) rejects
  valid problems whose last row is empty; see C1.
