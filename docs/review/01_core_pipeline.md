# 01 Core pipeline review

Area 1 of `docs/design/01_code_review_plan.md`. Target: prioritizr `main` at
commit `e128ed9f`. All `file:line` references are at that commit.

Wording: no finding is called a bug until a prioritizr maintainer agrees.
"Suspected bug" means the behaviour looks wrong to us against the
documentation or the formulation; "reproduced" means the behaviour was
shown by running code, not that it is wrong. See
`docs/decisions/0002-no-bug-label-without-maintainer.md`.

Environment: R 4.6.1 on WSL2 (Ubuntu), 16 cores, 15 GB RAM. Clean install
of `e128ed9f`. Solver packages: gurobi 13.0.3, highs 1.14.0.2, rcbc
0.1.0.9003, cplexAPI 1.4.0, Rsymphony 0.1.33, lpsymphony 1.40.0, and scip
1.10.1-1 (installed for this review into a separate library, since area 5
had no scip). terra 1.9.50, sf 1.1.3.

Reproduction scripts are in `repro/01_core_pipeline/` (index in its
README). Unless a script says otherwise they use the highs solver.

Status: complete as of 2026-12-04. See "Coverage" at the end.

Related findings from other areas are cited by ID and not repeated: C1, C2
and C13 (R and C++ disagree about the row count), C3 (cuts portfolio cut),
T4 (`system.time()` runs a full `gc()` in every solver wrapper).

## Findings

### P1. Shuffle portfolio uses any `x_list` object it can find, including the user's

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced
- **Where**: `R/add_shuffle_portfolio.R:156-160`, `:195`

`generate_single_solution()` decides whether it runs on a parallel worker
with `exists("x_list")`. `x_list` is only created in the parallel branch
(`:195`), but `exists()` searches all enclosing environments by default:
the R6 object, the prioritizr namespace, its imports, base, and then the
global environment. So in the serial branch (the default, `threads = 1`,
with `number_solutions > 1`), any object called `x_list` in the user's
workspace is passed to `optimization_problem()` and solved instead of the
user's problem.

**Reproduction** (`f_shuffle_xlist.R`): `problem(get_sim_pu_raster(),
get_sim_features())`, min set, relative targets 0.1, binary, highs with
`gap = 0`, `add_shuffle_portfolio(2)`.

| global `x_list` | result |
| --- | --- |
| none | cost 1978.9 (the optimum) |
| `list(a = 1)` | error: "`x$modelsense` is not a string" |
| `as.list(compile(p2))`, a different problem (two features, 50% targets) | cost 9928.1; returned as the solution to `p`, holding 50% of features 1 and 2 |

In the last case nothing warns: the solution of another problem comes back
in the format of `p`. `x_list` is a plausible name in user code.

**Fix direction**: decide the branch explicitly, for example pass a flag
or the list as an argument to `generate_single_solution()`, or use
`exists("x_list", inherits = FALSE)` in a local environment. Add a test
that defines `x_list` globally and checks the serial result.

### P2. Hitting the time limit without a feasible solution returns a non-solution (highs, Rsymphony, lpsymphony, cbc)

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced
- **Where**: `R/add_highs_solver.R:245-252`;
  `R/add_rsymphony_solver.R:158-160`; `R/add_lpsymphony_solver.R:166-171`;
  `R/add_cbc_solver.R:307-313`; generic check
  `R/standalone-assertions_misc.R:165-170`, used at `R/solve.R:327`

Each wrapper decides whether the solver found a solution in its own way,
and four of them accept the output of a run that stopped at the time limit
with no incumbent:

- **highs** accepts model status 13 (time limit) whenever
  `primal_solution` has no `NA`. HiGHS fills it with zeros when it has no
  feasible point; `info$primal_solution_status` says so, but is not read.
- **Rsymphony and lpsymphony** only reject `TM_NO_SOLUTION` and
  `PREP_NO_SOLUTION`. On a time limit SYMPHONY returns code 228
  (`TM_TIME_LIMIT_EXCEEDED`) with no stored solution (it prints
  "No solution has been stored!") and the R package returns zeros and an
  uninitialised objective.
- **cbc** only rejects proven infeasible, unbounded and abandoned runs.
  With status `timelimit` it returned a 0/1 vector that misses most
  targets. It also overran the 1 s limit by 70 s (min set) and 774 s
  (max n targets met).

`is_valid_raw_solution()` then only checks that `x` is not `NULL`, so
`solve()` formats the vector as a normal solution.

**Reproduction** (`f_time_limit.R`): random 200 x 200 raster (`crs =
"local"`), 60 features, relative targets 0.08, binary, boundary penalty
0.5, `time_limit = 1`, `gap = 0`, `force = TRUE`.

Min set (selecting nothing is infeasible):

| solver | status attribute | objective attribute | units selected | targets met (of 60) |
| --- | --- | --- | --- | --- |
| highs | `Time limit reached` | `Inf` | 0 | 0 |
| Rsymphony | `228` | `-2.4e-310` | 0 | 0 |
| lpsymphony | `228` | `-2.4e-310` | 0 | 0 |
| cbc (71 s) | `timelimit` | 5322.1 | 2778 | 37 |
| gurobi | `TIME_LIMIT` | 17953.0 | 3291 | 60 |
| cplex | `time limit exceeded` | 219028.2 | 40000 | 60 |
| scip | `timelimit` | 219028.2 | 40000 | 60 |

With max n targets met and a 5% budget (`f_time_limit.R maxn`), selecting
nothing happens to be feasible, so the highs and SYMPHONY zeros are valid
but their objective attributes are still `Inf` and `2.7e-310`; cbc
reported objective 35 for an empty selection that meets 0 targets.

A user who sets a time limit on a large problem gets a "solution" with no
units, or one that misses targets, plus a status that only hints at it.
Every downstream summary then runs on it. Infeasible problems, by
contrast, are handled consistently: all six installed solvers give
"Can't find a solution!" (`f_infeasible.R`).

**Fix direction**: in each wrapper, return `NULL` unless the solver
reports a feasible point (highs: `info$primal_solution_status ==
"Feasible"`; SYMPHONY: treat 228 like `TM_NO_SOLUTION` unless a solution
is stored; cbc: check the rcbc flags for a found solution). A cheap,
solver independent guard in `solve()` would also catch future cases:
check `A %*% x` against `rhs` and the bounds within a tolerance and abort
with the time limit hint when the check fails.

### P3. The `objbound` attribute is a copy of `gap`

- **Severity**: suspected bug (unexpected output)
- **Status**: reproduced
- **Where**: `R/solve.R:528-530`

`solve_solution_format()` fills `attr(x, "objbound")` from the raw
solutions' `"gap"` element instead of `"objbound"`. The docs
(`R/solve.R:144-149`) describe it as the best known bound of the optimal
objective.

**Reproduction** (`f_objbound.R`): sim data, min set, relative targets
0.1, gurobi with `gap = 0.1`.

```text
gurobi: gap attr = 0.02808527  objbound attr = 0.02808527  objective = 1987.399
gurobi direct: objval = 1987.399  objbound = 1931.582  mipgap = 0.02808527
```

**Fix direction**: one word, `"objbound"`. Add a test that checks
`attr(s, "objbound")` against `attr(s, "objective")` and `attr(s, "gap")`.
highs could also supply it (`info$mip_dual_bound`), it is set to `NA` today
(`R/add_highs_solver.R:278`).

### P4. Gurobi hierarchical solve appears to apply each `rel_tol` to a different objective than documented when `priority` is not the input order

- **Severity**: suspected bug (unexpected result)
- **Status**: reproduced
- **Where**: `R/add_gurobi_solver.R:460-469` (`:466`); compare
  `R/Solver-class.R:196-220`

`add_hier_approach()` documents `rel_tol` as one value per constraint added
during the approach, that is, in solve order (highest priority first).
`default_solve_multiobj()` (used by every other solver) follows that:
iteration `i` uses `rel_tol[[i]]` for objective `solve_order[[i]]`. The
gurobi override, used when there are binary variables, builds
`model$multiobj` in input order and gives objective `i` the tolerance
`rel_tol[i]`, with the last objective getting `NA`, turned into 0. When the
priority order differs from the input order, the highest priority
objective gets tolerance 0 and the value meant for it goes to an objective
where it has no effect.

**Reproduction** (`f_hier_gurobi_reltol.R`): two min shortfall problems on
sim data (features 1 to 3 and 4 to 5, 15% budget, relative targets 0.3),
`add_hier_approach(rel_tol = 0.5, priority = p)`, `gap = 0`.
Single-objective optima: obj1 1.5378, obj2 0.9458.

| solver | priority | obj1 | obj2 | allowed obj2 (first objective) |
| --- | --- | --- | --- | --- |
| highs | c(1, 2) | 1.5378 | 1.0704 | <= 1.4187 |
| gurobi | c(1, 2) | 1.7158 | 0.9458 | <= 1.4187 |

With `priority = c(1, 2)` obj2 is solved first. highs uses the 50%
tolerance on obj2 and reaches the optimum of obj1. Gurobi holds obj2 at
its optimum (tolerance 0) and returns a worse obj1. With the default
priority both solvers agree in what they allow.

**Fix direction**: map tolerances by solve order, for example
`reltol = c(rel_tol, 0)[match(i, order(priority, decreasing = TRUE))]`, and
add a test with a non-default priority that compares gurobi with another
solver.

### P5. Hierarchical tolerance tightens instead of relaxing when an objective value is negative

- **Severity**: suspected bug (false infeasibility or over-constrained result)
- **Status**: reproduced
- **Where**: `R/Solver-class.R:214-220`

`default_solve_multiobj()` sets the next constraint's rhs to
`value * (1 + rel_tol)` for a minimized objective and
`value * (1 - rel_tol)` for a maximized one. For a negative `value` both
move the bound the wrong way: a min objective of -79.35 with
`rel_tol = 0.1` becomes `obj <= -87.3`, which is better than the optimum
and so infeasible. Negative objective values arise with net costs
(negative costs are allowed with a warning), negative feature data in
maximization objectives, and negative penalties. Gurobi's own
multi-objective code computes the degradation from `|value|` and is not
affected, so results depend on the solver.

**Reproduction** (`f_hier_negative.R`): `p1` is min set on sim data with
cost minus 200 (costs range from 190 to 216, so net costs range from -10
to 16), relative targets 0.1; `p2` is min set with relative targets 0.2.
`add_hier_approach(rel_tol = 0.1)`, `gap = 0`.

| solver | result |
| --- | --- |
| highs | "Can't find a solution!" |
| cbc | "Can't find a solution!" |
| gurobi | obj1 -74.46 (within the allowed -71.42), obj2 4325.54 |

**Fix direction**: use `value + rel_tol * abs(value)` for min and
`value - rel_tol * abs(value)` for max. The same pattern should be checked
in the other multi-objective approaches (handed to area 4 below).

### P6. Gurobi pool gaps are relative to the bound, so negative objectives give negative gaps and every pool solution is "OPTIMAL"

- **Severity**: suspected bug (unexpected attributes)
- **Status**: reproduced
- **Where**: `R/add_gurobi_solver.R:382`, `:398-408`

For the gap, top and extra portfolios each pool solution's gap is computed
as `abs(objval - objbound) / objbound`. Gurobi's own gap (used for the
first solution) divides by `|objval|`. With a negative bound the pool gaps
are negative, every one is `<= gap`, and every pool solution is labelled
`"OPTIMAL"`. A bound of 0 gives `Inf` or `NaN`.

**Reproduction** (`f_pool_gap.R`): sim data, min set, relative targets
0.1, gurobi with `gap = 0`, `add_gap_portfolio(5, pool_gap = 0.5)`.

| costs | statuses of solutions 2 to 5 | `gap` attribute of solution 5 | gap of solution 5 vs best |
| --- | --- | --- | --- |
| as given (positive) | SUBOPTIMAL | 0.0006 | 0.0006 |
| cost minus 200 (optimum -79.35) | OPTIMAL | -0.0054 | 0.0054 |

**Fix direction**: `abs(objval - objbound) / abs(objval)` (Gurobi's
definition), guarded for 0.

### P7. The highs wrapper drops coefficients smaller than 1e-6 without a message

- **Severity**: suspected bug or intended (unexpected result, solver dependent)
- **Status**: reproduced
- **Where**: `R/add_highs_solver.R:176-179`

**Verification** (`07_verification.md`, 2026-12-04): real but plausibly
intended. The rounding is deliberate (a code comment, since #250); the
suspected problem is that no message is given and that, for costs between
about 6e-7 and 1.2e-6, the plan changes (highs chose 65 units at true cost
5.3e-5, gurobi 15 units at 1.28e-5).

Before calling HiGHS, every constraint coefficient and objective
coefficient with absolute value below 1e-6 is set to 0 and dropped. No
other wrapper does this. Feature amounts in coarse units (for example
species area in km² on small cells, or probabilities times areas) can be
that small. `presolve_check()` does not catch it: its lower threshold on
feature data only fires when most planning units have almost nothing
(`R/run_presolve_check.R:436`).

**Reproduction** (`f_highs_small.R`): sim data with feature 5 multiplied by
1e-6 (largest amount 6.7e-7, total 5.7e-5), min set, relative targets 0.1,
binary, `gap = 0`. `presolve_check()` passes. `problem()` warns that the
layer has "only zero values", which is also not true.

| solver | result |
| --- | --- |
| highs | "Can't find a solution!" (the feature 5 target row became `0 >= 5.7e-6`) |
| gurobi, cbc, cplex | objective 1978.91, feature 5 held 10.5% |

If only some of a feature's amounts are below 1e-6 the problem stays
feasible and highs just ignores those units' contribution, which is
harder to notice.

**Fix direction**: remove the rounding, or make it relative (for example
to the row's largest coefficient) and warn when it removes anything.
HiGHS has its own small matrix value option (`small_matrix_value`) if a
threshold is still wanted.

### P8. The scip wrapper appears to report maximization objectives with the opposite sign

- **Severity**: suspected bug (unexpected output)
- **Status**: reproduced
- **Where**: `R/add_scip_solver.R:136-138`, `:214`

For `modelsense == "max"` the wrapper negates the objective and minimizes,
but returns `x$objval` unchanged.

**Reproduction** (`f_scip_max.R`, needs scip): sim data, binary,
`add_max_utility_objective(budget = 10% of total cost)`, `gap = 0`.

```text
min set      highs  objective attr   1978.910  status Optimal
min set      scip   objective attr   1978.910  status optimal
max utility  highs  objective attr     27.043  status Optimal
max utility  scip   objective attr    -27.043  status optimal
```

The selection is correct; only the attribute is wrong. Anything that uses
the raw objective (hierarchical rhs, `calibrate_cohon_penalty()`) would
also see the sign flip. The scip test for maximization
(`tests/testthat/test_add_scip_solver.R:114-128`) does not check the
objective, and area 5 found the scip tests never run (T6).

**Fix direction**: negate `x$objval` back when the model sense is max.

### P9. `solve()` fails when the planning unit data already have a `solution_1` column

- **Severity**: suspected bug (error in a common workflow)
- **Status**: reproduced
- **Where**: `R/planning_unit_solution_format.R:110-124` (several
  solutions), `:219-224` (data.frame), `:254-261` (sf)

With `append = TRUE` (always, from `solve()`), the solution columns are
`cbind()`ed to all columns of the planning unit data and passed to
`tibble::as_tibble()`, which refuses duplicate names. If the input already
holds a column called `solution_1` (for example it is the output of an
earlier `solve()`, reused as planning units to add a scenario), the new
solve fails after the optimization has finished.

**Reproduction** (`f_format.R`, part a): `s <- solve(p)` on
`get_sim_pu_polygons()`, then `problem(s, f, cost_column = "cost")` and
`solve()`:

```text
Column name `solution_1` must not be duplicated.
```

**Fix direction**: give new columns unique names (for example with
`make.unique()` and a message), or document that existing `solution_*`
columns are replaced and drop them first. Raster output is not affected.

### P10. Numeric planning units: importance scores report the number of units for units with `NA` cost

- **Severity**: suspected bug (unexpected output)
- **Status**: reproduced
- **Where**: `R/planning_unit_solution_format.R:153`; callers
  `R/eval_replacement_importance.R:230`,
  `R/eval_rare_richness_importance.R:143`, `R/eval_rank_importance.R:349`

The `numeric` method starts from `out <- c(NA_real_, n_total)`, a vector
of length 2 holding `NA` and the number of units, instead of
`rep(NA_real_, n_total)`. Entries are then filled at the planning unit
indices. So for numeric planning units (`problem(numeric_cost, features,
rij_matrix = ...)`) the second unit gets the value `n_total` whenever its
cost is `NA`, and the result is too short when the last units have `NA`
cost. `solve()` is not affected (it formats from the cost matrix); the
importance functions are, because they pass the user's solution as the
template.

**Reproduction** (`f_format.R`, part b): six units with costs
`c(1, NA, 3, 2, 5, 4)`, two features, absolute targets of 1, highs.

```text
solution: 1 NA 1 0 0 0
eval_replacement_importance : values 0.505 6.000 0.505 0.000 0.000 0.000
eval_rare_richness_importance : values 0.505 6.000 0.505 0.000 0.000 0.000
eval_rank_importance: values 1.0 6.0 0.5 0.0 0.0 0.0
```

Unit 2 is not a planning unit and should be `NA`; it gets 6.

**Fix direction**: `out <- rep(NA_real_, x$number_of_total_units())`, and
a test with numeric planning units and an `NA` cost for each importance
function.

### P11. `solve()` on a multi-objective problem without an approach fails with "attempt to apply non-function"

- **Severity**: suspected bug (unhelpful error message)
- **Status**: reproduced
- **Where**: `R/solve.R:381`

The check is `!is.Waiver(a$appraoch)`. The misspelt field does not exist,
`$` on the R6 object returns `NULL`, and `is.Waiver(NULL)` is `FALSE`, so
the check always passes. Without an approach, `solve()` then fails at
`a$approach$calculate(opt, a)` (`:443`).

**Reproduction** (`f_no_approach.R`): `multi_problem(obj1 = p1, obj2 =
p2) %>% add_highs_solver()` with no approach, `solve()`:

```text
attempt to apply non-function
```

instead of "`multi_problem()` must have an approach".

**Fix direction**: `a$approach`.

### P12. The parallel shuffle portfolio rejects problems that the serial path solves

- **Severity**: suspected bug (error, edge case)
- **Status**: reproduced
- **Where**: `R/add_shuffle_portfolio.R:157`, `:195`;
  `R/optimization_problem.R:139`

With `threads > 1`, the compiled problem is sent to the workers as a list
and rebuilt with `optimization_problem(x_list)`, which runs the full R
validator. The validator requires `max(A_i) == length(rhs) - 1`, that is,
that the last row has a coefficient. This is the R side of C1: a problem
whose last row is empty is valid, solves fine serially, and fails in
parallel.

**Reproduction** (`f_shuffle_parallel.R`): sim data with the last feature
multiplied by 0 (`problem()` only warns), min set, absolute targets
`c(5, 5, 5, 5, 0)`, highs, `add_shuffle_portfolio(2, threads = th)`.

```text
rows: 5  max(A_i) + 1: 4
shuffle portfolio, threads = 1 : ok, objectives 2745.9, 2745.9
shuffle portfolio, threads = 2 : 2 nodes produced errors; first error: max(x$A_i) not equal to (length(x$rhs) - 1).
```

**Fix direction**: in `optimization_problem()`, check
`max(A_i) <= length(rhs) - 1` (and drop `min(A_i) == 0`, which fails the
same way when the first row is empty). Fix together with C1. The two other
slips in the same validator (handed over from area 2) are under P18.

### P13. A single `feature_units` string is recycled by the number of zones, not features

- **Severity**: suspected bug (spurious error, minor)
- **Status**: reproduced
- **Where**: `R/problem.R:651` (data.frame with `zones()`), `:1180` (sf
  with `zones()`)

`rep(feature_units, length(features))` uses the number of zones of a
`ZonesCharacter` object. The character methods (`:621`, `:1150`) get it
right because there `features` is the vector of feature names.

**Reproduction** (`f_feature_units.R`): data.frame with three feature
columns. `problem(pu, c("a", "b", "c"), cost_column = "cost",
feature_units = "km^2")` works; the same with
`zones(z1 = c("a", "b", "c"), ...)` fails with "length(feature_units) not
equal to number_of_features(features)".

**Fix direction**: `rep(feature_units, number_of_features(features))` in
both methods.

### P14. The SYMPHONY binary clamp recycles a logical index over all columns

- **Severity**: risk
- **Status**: reproduced (mechanism); not reproduced end to end
- **Where**: `R/add_rsymphony_solver.R:164-196`,
  `R/add_lpsymphony_solver.R:175-207`

`x$solution[x$solution[b] > 1] <- 1` builds a logical index over the
binary columns `b` only and applies it to the whole solution vector. R
recycles it, so continuous columns after the binary block are set to 1 (or
0 in the second branch) wherever the recycled pattern is `TRUE`.

**Reproduction** (`f_symphony_clamp.R`, the two lines copied onto made-up
output with four binary and four continuous columns):

```text
before: 1 0 1 0 7.5 3.2 12 0.4
after:  1 0 1 0 1 3.2 12 0.4
```

Planning unit values are unaffected (binary columns come first), but the
raw vector is used beyond them: the hierarchical rhs and the objective
values in `default_solve_multiobj()` (`R/Solver-class.R:214-215`,
`:257-262`) and start solutions. The block is also redundant:
`sanitize_solver_output()` (`R/internal.R:177-184`) rounds and clamps
every column correctly a few lines later.

**Fix direction**: delete both clamp blocks and rely on
`sanitize_solver_output()`; keep the "infeasible solution" abort if wanted,
using `x$solution[b]` on both sides.

### P15. `problem()` builds a dense matrix per zone for features given as columns

- **Severity**: perf
- **Status**: reproduced (timing)
- **Where**: `R/problem.R:700-706` (data.frame), `:1246-1251` (sf)

For features given as column names, each zone's rij matrix is built as
`t(as.matrix(x[idx, z]))` (dense, features x planning units), NAs set to
0, then converted to sparse. The same pattern exists for sf.

**Reproduction** (`f_perf_problem_df.R`): data.frame, 100 feature columns,
2% nonzero.

| planning units | `problem()` | sparse build of the same rij | rij identical |
| --- | --- | --- | --- |
| 100,000 | 2.7 s | 0.2 s | yes |
| 400,000 | 5.9 s | 0.5 s | yes |

The comparison build still goes through `as.matrix()` of the feature
columns, so the gap would be larger with a column-by-column sparse build.
Peak memory includes the dense transpose (about 320 MB at 400,000 x 100).
For workstream 2.

**Spot check correction** (`06_spot_check.md`, 2026-12-04): the table
above sets the whole `problem()` call against the rij build alone, so it
overstates the gain. Measured for the step itself (50 features, 10%
nonzero, `repro/06_spot_check/P15.R`): at 1,000,000 planning units the
dense step peaks at about 1.5 GB against 1.1 GB for a sparse build, and
takes 0.5 to 2.3 s longer across two runs, out of about 3 s for
`problem()`. The cost is a constant factor of the input size, not a
hotspot. Still worth a small PR, with a lower expected payoff.

### P16. `solve()` repeats work outside the solver

- **Severity**: perf (minor)
- **Status**: reproduced (timing)
- **Where**: `R/solve.R:304-325`; `R/OptimizationProblem-class.R:121-127`;
  `R/run_presolve_check.R:59`; `R/add_cplex_solver.R:134-135`; every
  wrapper's `calculate()`

Before the solver starts, `solve()` compiles the problem, runs
`presolve_check()` (which extracts `A` from C++ and converts it to a
triplet matrix), and the wrapper's `calculate()` extracts `A`, `obj`,
bounds and so on again and reshapes them (cplex extracts `A` twice). Each
`x$A()` call copies the triplets across the R/C++ boundary and sorts them
into a `dgCMatrix`.

**Reproduction** (`f_perf_solve_stages.R`): random 400 x 400 raster, 20
features, min set, relative targets 0.1, boundary penalty 0.001; compiled
problem 638,420 rows, 479,200 columns, 1.6 million nonzeros. No solver
run.

| stage | time |
| --- | --- |
| `compile()` (boundary data already cached) | 0.54 s |
| `o$A()` | 0.08 s |
| `presolve_check()` | 0.59 s |
| `calculate()`: highs / gurobi / cbc / cplex | 0.59 / 0.48 / 0.17 / 0.54 s |
| a full `gc()`, which T4's `system.time()` adds | 0.40 s |

So about 2 s of R work per solve at this size. That is small against a
real solve (highs on a min set without penalties on the same grid ran
into a 60 s time limit at `gap = 0.5`), but it is paid again for every solve of a portfolio, of
`eval_replacement_importance()` (one per selected unit) and of the
hierarchical and Cohon procedures, where the problem only changes by a
bound or a row. On the 20-row min set problem without penalties all R
stages together took under 0.3 s.

**Fix direction** (workstream 2, low priority after T4): pass the
already extracted matrices from `presolve_check()` to the solver, or let
the solver keep its `model` between portfolio iterations and apply only
the changed bounds and rows (the `set_variable_ub()` style methods already
exist for this).

### P17. Solver wrappers: duplicated code and inconsistent behaviour

- **Severity**: maintainability
- **Status**: read in the code (status strings reproduced by running)
- **Where**: as listed

The seven wrappers each hand-build the same pieces: argument checks, the
`sense`/`rhs` to row bounds conversion (`R/add_highs_solver.R:140-164`,
`R/add_cbc_solver.R:196-221`, identical), control merging, start
solution padding, `system.time()` (T4), the "no solution" test (P2) and
output sanitizing. Small differences have crept in:

- **Status strings**: Rsymphony and lpsymphony return the numeric code
  (`"231"` for an ordinary run, `"228"` on a time limit) because
  `as.character(x$status)` drops the names
  (`R/add_rsymphony_solver.R:210`, `R/add_lpsymphony_solver.R:221`). The
  others return words, each in its own vocabulary (`f_status_strings.R`).
- **Gap and bound**: only gurobi, highs and scip return `gap`; cplex
  sets `NA` although CPLEX can report it; only gurobi returns `objbound`
  (and then P3 hides it).
- **`time_limit` checks**: `is.count` for most; lpsymphony accepts `-1`
  (`R/add_lpsymphony_solver.R:87-89`); Rsymphony accepts any number,
  including 0 and negatives (`R/add_rsymphony_solver.R:82-84`).
- **Start solution padding** reads `length(model$obj)` in highs
  (`R/add_highs_solver.R:233`) and in gurobi's multi-objective path
  (`R/add_gurobi_solver.R:503`), where the model has no `obj` element,
  so no padding happens. Harmless today (highs sets only the given
  indices, and gurobi accepted the short vector in a hierarchical run),
  but it is not what the code intends.
- **Semi-continuous type `"S"`**: highs maps it to `"SC"`, cplex and both
  SYMPHONY wrappers to `"C"` (dropping the semi-continuity), scip rejects
  it. No C++ code emits `"S"` (`src/` only creates `"B"` and `"C"`), so
  all four mappings are dead code, and three would be wrong if it came
  back.
- **cplex**: `cplex_error_wrap()` reports errors as coming from
  `add_cbc_solver()` (`R/add_cplex_solver.R:214`); the CPLEX environment
  is not closed when `copyLpwNamesCPLEX()` fails (`:308-314`);
  `copyColTypeCPLEX()` is not error checked (`:321`); `x$A()` is
  extracted twice (`:134-135`).
- **Shared state**: the shuffle portfolio (`R/add_shuffle_portfolio.R:134-150`)
  and the hierarchical approach (`R/Solver-class.R:238`) write
  `start_solution` into the solver of the user's problem object, which
  `solve()` does not clone. The next solve of the same object starts from
  that state. Not shown to change a result, but it makes results depend
  on call history.
- **Portfolio validity**: `is_valid_raw_solution()` with `multiple = TRUE`
  only checks the first solution (`R/standalone-assertions_misc.R:167`).
  If a later shuffle run returned `NULL`, it becomes `list()` after
  `s$x <- s$x[reorder_key]` and fails later with an internal error.
  Suspected, not reproduced.

**Fix direction**: a small internal helper layer (row bounds, start
padding, timing, feasibility check, status normalization) would remove
most of the copies and make P2-type fixes one change instead of seven.
Workstream 2 can take this together with T4.

### P18. Dead code and slips in the core files

- **Severity**: maintainability
- **Status**: read in the code
- **Where**: as listed

- `R/optimization_problem.R:121`: `assertthat::noNA(is.na(x$vtype))`
  always passes (handed over from area 2). `all_match_of()` on `:122`
  rejects `NA`, so no effect; should be `noNA(x$vtype)`.
- `R/optimization_problem.R:125`: `length(x$rhs) >=
  length(x$number_of_features)` only checks there is a row (handed over
  from area 2). Remove.
- `R/optimization_problem.R:138-139`: see P12.
- `R/planning_unit_solution_format.R:181`: stray `missing` after the
  opening brace (`if (is.null(prefix)) {missing`). It evaluates the
  `missing` function and discards it.
- `R/ConservationProblem-class.R:90-310` and `:315-529`: `summary()` and
  `print()` are two near-copies (about 200 lines each) that differ in
  `repr(compact = FALSE)` and column widths. `cost_range` is computed and
  unused in both (`:115`, `:340`).
- `R/compile.R:154-161`: the "nocov" defaults block adds
  `add_shuffle_portfolio(x, 1)` if no portfolio is set, while
  `conservation_problem()` sets `add_default_portfolio()`, which is the
  single portfolio. Unreachable today, but the two disagree.
- `R/add_cuts_portfolio.R:151`: the previous solution is taken as
  `sol[[i - 1]][[1]]`, relying on `x` being the first list element; use
  `$x`.

## Checked and found no problem

- **Zone and planning unit ordering, `NA` costs, output formats**
  (`f_zones.R`): three zones, some planning units with
  `NA` cost in one zone only, min set, solved from a `SpatRaster`, an `sf`
  object and a `matrix`. In each case the objective equals
  `sum(cost * solution)` computed in R from the returned object, the
  `NA` pattern of the solution matches the cost data exactly, no unit is
  allocated to more than one zone, and no unit is allocated to a zone
  where its cost is `NA`. So the pu-major, zone-minor column order agrees
  between R (`R/solve.R:577-615`, `R/planning_unit_solution_format.R`) and
  the C++ compiled problem, and the `sf` columns are named
  `solution_1_zone_1` and so on.
- **Infeasible problems**: all six installed solvers abort with
  "Can't find a solution!" (`f_infeasible.R`).
- **Forced compressed formulation**: `compile(p, compressed_formulation =
  TRUE)` with `add_feature_contiguity_constraints()` aborts with "this
  constraint requires the expanded formulation" (`f_compressed.R`).
- **Column shuffle round trip**
  (`src/optimization_problem.cpp:333-388`, `R/add_shuffle_portfolio.R`):
  serial shuffle solutions with `gap = 0` have the same cost as the
  single solve (1978.9 in `f_shuffle_xlist.R`); the reorder key restores
  the column order.
- **Start solutions with auxiliary variables** (`f_start.R`): highs,
  gurobi and cbc accept a planning unit start for min set (90 columns),
  min shortfall (95) and min set with boundary penalties (234) and return
  the same objective as without.
- **Rsymphony and lpsymphony matrices**: both receive sparse matrices and
  convert them to CSC without a dense copy (`make_csc_matrix.dgCMatrix`,
  slam triplets).
- **Shared modifiers after `clone(deep = TRUE)`**: R6 deep clones do not
  copy R6 objects inside list fields, so constraints and penalties are
  shared between a problem and everything derived from it. Their cached
  data cannot go stale because no code replaces a problem's planning unit
  or feature data after `problem()`.
- **`remove_duplicates`** hashes the raw planning unit values; after
  `sanitize_solver_output()` binary values are exact, so binary
  duplicates are found. Proportion decisions with tiny differences would
  not be merged, which is reasonable.
- **Cuts portfolio with proportion decisions** (`f_cuts_proportion.R`):
  runs and returns distinct solutions; the cut is built from truncated
  values (C3).
- **`add_default_solver()`** forwards `...` to whichever solver is
  installed first, so solver specific arguments (for example gurobi's
  `presolve = 2`) fail when another solver is the default. Documented
  behaviour, not a bug.

## Handed to area 1 (from area 2): dispositions

| item | disposition |
| --- | --- |
| `R/optimization_problem.R:121` `noNA(is.na(...))` | read in the code, no effect; P18 |
| `R/optimization_problem.R:125` `length(x$number_of_features)` | read in the code, no effect; P18 |
| `R/optimization_problem.R:139` rejects an empty last row | reproduced as user-visible through the parallel shuffle portfolio; P12 |

## Handed to area 3 / 4

- **Area 3** (`problem()` checks): `problem()` warns "has a layer with
  only zero values" for a raster feature whose amounts are all below
  about 1e-6 but nonzero (`f_highs_small.R`). Check the tolerance in
  `any_nonzero()`.
- **Area 4** (approaches): the negative-objective tolerance pattern of P5
  in `add_ref_point_approach.R` and `add_wtd_sum_approach.R`, and in
  `calibrate_cohon_penalty()`.
- **Area 4** (importance): `eval_replacement_importance()` and
  `eval_rare_richness_importance()` returned identical values in
  `f_format.R` part b (0.505 for both selected units). Possibly a
  coincidence of the tiny example; worth a look.

## Not finished

- Line coverage was not measured (covr not installed, as in area 5).
- CPLEX's gap and bound, and highs' `mip_dual_bound`, were not wired up
  to see whether they agree with gurobi's; noted under P17 only.

## Coverage

Read in full (prioritizr `R/` at `e128ed9f`, roxygen skimmed):

- Core: `ConservationProblem-class.R`, `problem.R` (all methods),
  `compile.R`, `solve.R`, `OptimizationProblem-class.R`,
  `optimization_problem.R`, `planning_unit_indices.R`,
  `planning_unit_solution_status.R`, `planning_unit_solution_format.R`.
- Portfolios: `Portfolio-class.R`, `portfolios.R`,
  `add_default_portfolio.R`, `add_single_portfolio.R`,
  `add_shuffle_portfolio.R`, `add_cuts_portfolio.R`,
  `add_extra_portfolio.R`, `add_gap_portfolio.R`, `add_top_portfolio.R`.
- Solvers: `Solver-class.R`, `solvers.R`, `add_default_solver.R`,
  `add_compile_solver.R`, `add_gurobi_solver.R`, `add_highs_solver.R`,
  `add_cbc_solver.R`, `add_cplex_solver.R`, `add_lpsymphony_solver.R`,
  `add_rsymphony_solver.R`, `add_scip_solver.R`,
  `standalone-assertions_solvers.R`.
- Helpers: `internal.R` (`sanitize_solver_output()`),
  `standalone-assertions_misc.R` (`is_valid_raw_solution()`).

Read in part:

- `src/optimization_problem.cpp:44-106` (list conversion), `:333-388`
  (column shuffle), for R and C++ agreement only (area 2 read the rest).
- `run_presolve_check.R:40-120`, `:405-470` (thresholds and the checks
  `solve()` relies on); `presolve_check.R` (docs).
- `add_hier_approach.R:18-60`, `:363-540` (how `rel_tol` and `priority`
  reach the solver).

Third party code read to judge behaviour: `highs::highs_solve()` and
`hi_solver_set_start()`, `Rsymphony::Rsymphony_solve_LP()`,
`lpsymphony::lpsymphony_solve_LP()`.
