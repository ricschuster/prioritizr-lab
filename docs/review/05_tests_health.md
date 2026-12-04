# 05 Tests and package health review

Area 5 of `docs/design/01_code_review_plan.md`. Target: prioritizr `main` at
commit `e128ed9f`. All `file:line` references are at that commit; paths
under `tests/` are relative to the package root.

Wording: no finding is called a bug until a prioritizr maintainer agrees.
"Suspected bug" means the behaviour looks wrong to us against the
documentation or the formulation; "reproduced" means the behaviour was
shown by running code, not that it is wrong. See
`docs/decisions/0002-no-bug-label-without-maintainer.md`.

Environment: R 4.6.1 on WSL2 (Ubuntu), 16 cores, 15 GB RAM. Solver packages
installed: gurobi, highs, rcbc, cplexAPI, lpsymphony, Rsymphony. Not
installed: scip. Other Suggests that the tests skip on were all installed
(prioritizrdata, igraph, ape, slam, vroom, fields). Line coverage was
measured afterwards with covr 4.1.0 (see "Line coverage").

Helper scripts are in `repro/05_tests_health/` (index in its README).

Status: complete as of 2026-12-04.

## Summary of the run

The full suite was run once against a clean checkout of `e128ed9f` with
`devtools::test(reporter = testthat::ListReporter$new())`, which sets
`NOT_CRAN=true`.

- 1,597 s wall time; 1,221 s inside `test_that()` blocks, the rest is
  loading and file-level code.
- 162 test files, 1,233 `test_that()` blocks, 12,032 expectations passed.
- 0 failures, 0 errors, 0 warnings, 17 skipped blocks (15 for scip, 2 for
  parallel processing).

The suite is healthy in the sense that everything that runs passes. The
findings below are about what it does not test, how it is run, and where
its time goes.

## Findings

### T1. `add_loglinear_targets()` is defined twice; `add_max_features_objective()` is gone

- **Severity**: suspected bug (misleading message for users of removed functions)
- **Status**: reproduced
- **Where**: `R/deprecated.R:234-240` and `R/deprecated.R:243-249`;
  documented at `R/deprecated.R:37-39`; NEWS entry `NEWS.md:176-177`

The second stub was meant to be `add_max_features_objective()` (its body
names that function and its replacement) but was given the name
`add_loglinear_targets`, so it overwrites the first stub. The result
(`repro/05_tests_health/t_deprecated.R`):

```text
add_loglinear_targets() ->
   `add_max_features_objective()` is defunct.
   Use `add_max_n_targets_met_objective()` instead.
add_max_features_objective() ->
   could not find function "add_max_features_objective"
```

A user calling `add_loglinear_targets()` is pointed at the wrong
replacement (it should be `spec_interp_absolute_targets()`), and a user of
the renamed `add_max_features_objective()` gets a bare "could not find
function" with no hint, although the deprecated help page lists it. The
generated `man/prioritizr-deprecated.Rd` shows `add_loglinear_targets(...)`
twice in its usage section. The stubs came in with `45be3113` (PR #401).
None of the 18 functions in `R/deprecated.R` is mentioned by any test (see
T9), which is why this was not caught.

**Fix direction**: rename the second stub to `add_max_features_objective`
(with its `@export`), and add one test that calls every stub and checks
the message names the right old and new function.

### T2. `R CMD check` runs no tests unless `NOT_CRAN=true`

- **Severity**: risk
- **Status**: read in the code
- **Where**: `tests/testthat.R:2`, `:5`

**Verification** (`07_verification.md`, 2026-12-04): the gate is a
deliberate response to CRAN timing (#251, NEWS 7.2.2). The macOS item does
not hold and is removed: `setup-r` exports `NOT_CRAN: true`, and a macOS
CI run shows `[ FAIL 0 | WARN 1 | SKIP 58 | PASS 11784 ]`. The independent
count found 785 of 1,233 blocks (64%) need no solver or network.

`tests/testthat.R` wraps the whole `test_check()` call in
`if (identical(Sys.getenv("NOT_CRAN"), "true"))`. So:

- On CRAN, no test runs at all. The 384 `skip_on_cran()` calls inside the
  tests are never reached there.
- A plain `R CMD check --as-cran` on a maintainer or co-author machine
  (the upstream gate listed in this repo's `CLAUDE.md`) also runs no tests
  and still reports `Status: OK` for the tests step. Only
  `devtools::check()`, `devtools::test()` or an explicit `NOT_CRAN=true`
  run them.

This is a deliberate choice (the full suite takes about 27 minutes and
needs solvers), but it means the 68% of blocks that need no solver and no
network (838 blocks, 472 s here, from `t_skip_census.R`) are not run by
CRAN either, although they could be.

**Fix direction**: drop the outer `NOT_CRAN` gate and rely on the existing
per-test `skip_on_cran()` and solver skips, perhaps adding `skip_on_cran()`
to the handful of slow no-solver blocks so the CRAN run stays short. At the
least, note in this repo's `CLAUDE.md` that the upstream check gate must be
run with `NOT_CRAN=true`.

### T3. Compile tests share formulas with the code, and no test checks optimality by brute force

- **Severity**: risk
- **Status**: read in the code (for each C finding below, by reading the tests
  that touch the path)
- **Where**: across `tests/testthat/`; examples below

Most tests of objectives, constraints and penalties take one of three
forms:

1. **Compile tests**: rebuild the expected constraint matrix in R with the
   same row arithmetic as the C++ (for example
   `tests/testthat/test_add_max_n_targets_met_objective.R:290-314`), and
   compare with `o$A()`. This checks that R and C++ agree, not that the
   formulation is right.
2. **Solve tests**: solve a small problem and check that targets are met,
   that the result has the right class, or that the solution has a
   property (contiguous, distinct from the last). Many solve tests in the
   objective files do compare with a small hand-worked expected solution,
   which is an independent check of optimality on that case; the
   connectivity, neighbor and boundary penalty files have none (see the
   spot check note below).
3. **Reference helpers** in `helper_*.R` that re-implement a calculation,
   sometimes by porting the C++.

No test anywhere enumerates all selections of a tiny problem to check
optimality (a search for brute-force or `expand.grid()` enumeration finds
only data construction). The fixtures also share blind spots: features
always have some nonzero amount, costs are always positive, the last
constraint row always has coefficients.

How each area 2 finding relates to the existing tests:

| ID | path exercised by a test? | why it was not caught |
| --- | --- | --- |
| C1 | yes, `test_OptimizationProblem.R:242` (append), `:306` (remove) | fixtures never have an empty last row; no hierarchical or Cohon test has an all-zero objective or feature |
| C2 | yes, expanded formulation in every objective file (e.g. `test_add_min_shortfall_objective.R:75`) | all features are nonzero somewhere; a zero feature in a compile test would have caught it |
| C3 | yes, `test_add_cuts_portfolio.R:24-101` | checks count, targets met and distinctness only, on a 3-unit problem; never compares the second solution with the true next best |
| C4 | n/a | pre-allocation, not observable in results |
| C5 | no | needs more than 2^31 nonzeros; not unit-testable |
| C6 | yes, `test_add_cost_constraints.R` | positive costs only |
| C7 | partly, `test_add_boundary_penalties_knapsack.R:358-400` | the "positive" checks always pass `data`; the `data = NULL` path with a negative penalty is never tried |
| C8 | yes, clamp in `test_add_neighbor_constraints.R:1-56` | no test combines neighbor constraints with locked-in units |
| C9 | yes, `test_add_contiguity_constraints.R:64-84` | checks the result is one patch, never that it is the cheapest connected set |
| C10 | yes, `<=` targets in `test_add_max_n_targets_met_objective.R:327` and seven more blocks | the `<=` targets are never binding (e.g. 300 on data that cannot reach it), and the compile tests encode the same `-t * y` row |
| C11 | yes, `helper_asym_connectivity.R` | the helper counts the diagonal exactly as the C++ does (`i == j && z1 == z2` branch), so it follows the code, not the documented formula |
| C12 | yes, `helper_ferrier_scores.R:136` | the helper uses the same standard deviation expression as the C++ |
| C13 | yes, `test_add_min_penalties_objective_with_targets.R` | targeted features always have nonzero amounts |
| C14 | yes, `test_eval_connectivity_summary.R` | perf; inputs of 10 units; no timing tests exist |
| C15 | yes, `test_branch_matrix.R` | perf; small balanced trees only |

So all 11 correctness findings (C1 to C3, C6 to C13) sit on paths the
tests run (C7 only partly), and every one was missed for a reason that a
property or oracle test would cover.

**Fix direction** (for discussion with Jeff, not a patch from here):
add a small set of oracle tests that solve 6 to 10 unit problems with
`gap = 0` and compare the objective with a brute-force enumeration in R,
covering each objective, the zero-feature and negative-data cases, and
binding non-`>=` targets. Reference helpers should be written from the
documented formula, not ported from the C++. These tests are cheap (tiny
problems) and would also serve the workstream 2 regression set.

**Spot check correction** (`06_spot_check.md`, 2026-12-04): an
independent recount over the 31 `test_add_*{objective,constraints,penalties}.R`
files found about 126 checks against hand-worked expected solutions,
concentrated in the objective files, so this finding overstated the gap
for objectives. It applies fully to 12 of the 31 files, including every
connectivity, neighbor and boundary penalty file, whose solve tests check
only properties of the result (single patch, distinct zones). No
brute-force test exists anywhere, as stated above.

### T4. Every solve pays a full garbage collection, which dominates the suite

- **Severity**: perf
- **Status**: reproduced (timing)
- **Where**: `R/add_highs_solver.R:237`, `R/add_gurobi_solver.R:338`,
  `:507`, `R/add_cbc_solver.R:303`, `R/add_cplex_solver.R:165`, `:317`,
  `:322`, `R/add_lpsymphony_solver.R:161`, `R/add_rsymphony_solver.R:153`,
  `R/add_scip_solver.R:182`

Each solver wrapper times the solver call with `system.time({...})`.
`system.time()` defaults to `gcFirst = TRUE`, so every solve first runs a
full `gc()`. In a session with sf, terra and the test data loaded that takes
0.4 to 0.8 s, while the solve itself of a small test problem takes a few
milliseconds.

On a 3-unit problem (`t_tiny_solve.R`), one `solve()` with highs takes
0.42 s (0.42 to 0.79 s across the six installed solvers), and `gc()` alone
takes 0.41 s; `compile()` takes 0.002 s and `highs::highs_solve()` on the
compiled model 0.002 s. An `Rprof()` of 20 solves puts 95% of the time in
`gc`, called from `system.time` in `self$run`.

Effect on the tests (`t_gc_overhead.R`, which traces `base::system.time()`
to set `gcFirst = FALSE` and changes nothing else), on four test files
(`add_locked_in_constraints`, `add_cbc_solver`, `eval_rank_importance`,
`add_min_shortfall_objective`), all expectations passing in both runs:

| run | blocks | `system.time()` calls | time in blocks |
| --- | --- | --- | --- |
| as is | 76 | 123 | 129.7 s |
| without the `gc()` | 76 | 123 | 39.0 s |

That is 0.74 s per solve and a 70% cut for these files. The full suite was
not rerun this way (out of scope for this pass), but the same per-solve cost
applies to every file that solves, which suggests the 27-minute suite could
drop to well under half. For users the cost is small per solve but
matters for anything that solves many times: portfolios,
`eval_replacement_importance()` (one solve per selected unit),
`eval_rank_importance()`, hierarchical and Cohon calibrations.

**Fix direction** (workstream 2): `system.time(..., gcFirst = FALSE)` in
every wrapper, or time with `proc.time()` differences. Solution values are
unchanged; only the reported `runtime` attribute shifts slightly. First
item for the `bench/` harness.

### T5. The slowest tests barely check their result

- **Severity**: risk
- **Status**: reproduced
- **Where**: `tests/testthat/test_calibrate_cohon_method.R:69`, `:129-132`

The two slowest blocks in the suite (61 s together, 5% of all test time)
are the `calibrate_cohon_penalty()` min set tests. The first ends with
`expect_equal(x[[1]], y, tolerance = 300)`. In testthat 3 that is a
relative tolerance, so it passes for any `x` up to about 300 times `y`,
including negative values. Rerunning its body (`t_cohon_tolerance.R`):

```text
x = 1078.3, y = 507.3, relative difference = 1.13
expect_equal(2, 1, tolerance = 300) passes: TRUE
expect_equal(250, 1, tolerance = 300) passes: TRUE
expect_equal(-5, 1, tolerance = 300) passes: TRUE
expect_equal(1000, 1, tolerance = 300) passes: FALSE
```

The calibrated penalty is about twice the reference value and the test
passes. That may be acceptable (the reference uses a different route with
`gap = 0.02`), but the assertion cannot tell. The `approx = TRUE` block
compares the two penalties with an absolute tolerance of 800
(`:129-132`). The other expectations in both blocks check only that
attributes are single non-missing numbers.

The same pattern shows up more mildly elsewhere: 27 blocks whose only
expectations are class, length, name or no-error checks
(`t_expectation_census.R`), for example every portfolio `compile` block
and `test_add_extra_portfolio.R:94-119` (9.6 s, checks attribute types
only). Both Cohon blocks also wrap the call in a leftover
`system.time()`.

**Fix direction**: compare with a value computed from the problem's own
extreme solutions using the documented Cohon formula, with a tolerance
derived from `gap`; or fix the reference solution and assert the
penalty to a few percent.

### T6. Some tests never run, here or in a normal development loop

- **Severity**: risk
- **Status**: reproduced
- **Where**: `tests/testthat/test_add_scip_solver.R` (15 skips),
  `tests/testthat/helper_skip.R:65-100`,
  `tests/testthat/test_add_shuffle_portfolio.R:126`,
  `tests/testthat/test_eval_replacement_importance.R:371`,
  `tests/testthat/test_add_highs_solver.R` (12 `skip_on_os("windows")`)

**Verification** (`07_verification.md`, 2026-12-04): holds, overstated.
Upstream CI installs scip and runs the parallel tests; the gaps are a
local `devtools::test()` loop (parallel tests skip against an older
installed copy, reproduced) and 12 of 19 highs blocks skipped on Windows
CI with no recorded reason.

- **scip**: all 15 blocks skip when scip is not installed. It is not
  installed here, and R CMD build of the vignettes fails without it (T10),
  so the scip wrapper had no test coverage in this review.
- **Parallel processing**: `skip_if_not_installed_for_parallel()` starts a
  PSOCK worker and skips unless the *installed* prioritizr is at least the
  version being tested. Under `devtools::test()` the package is loaded
  with `load_all()`, and the installed copy here was 9.0.1 against a
  source version of 9.0.1.2, so both parallel tests skip. They only run
  after a fresh install, that is, effectively only in `R CMD check` with
  `NOT_CRAN=true` (see T2). Both skipped blocks still took 6.2 s each.
- **highs on Windows**: 12 of 19 highs blocks skip on Windows, so on
  Windows CI the highs wrapper is barely tested even though highs is the
  default open-source solver for many users.

Solver dependence overall (`t_skip_census.R`): 390 of 1,233 blocks need a
solver (226 via `skip_if_no_fast_solvers_installed()`, which needs gurobi,
cplexAPI or rcbc; the rest via `skip_if_not_installed("<solver>")`); 384
call `skip_on_cran()`. A run with `NOT_CRAN=true` and no solver would run
838 blocks (68%). With only open-source CRAN solvers (highs, Rsymphony,
lpsymphony) the 226 "fast solver" blocks still skip unless rcbc (GitHub
only) is installed.

**Fix direction**: make the parallel skip compare against the loaded
version or set the worker library path to the one `load_all()` uses; add
highs to the "fast solvers" list now that it is competitive; ask whether
the Windows highs skips are still needed.

### T7. Duplicated and mislabelled test names

- **Severity**: maintainability
- **Status**: reproduced
- **Where**: `tests/testthat/test_assertions_class.R:59`, `:65`;
  `tests/testthat/test_proximity_matrix.R:102`, `:132`;
  `tests/testthat/test_eval_connectivity_summary.R:282`, `:319`;
  `tests/testthat/test_eval_rank_importance.R:912`, `:950`

Four test names are used twice in the same file. Two pairs are exact
copies (`is_spatially_explicit`, `sf (adjacent polygons are proximal)`).
In the other two, the second block is a multiple-zones test still
labelled "single zone". Besides misleading anyone reading a failure,
duplicate names confuse reporters keyed by name: in the ListReporter output
the second `eval_rank_importance` block shows 0 expectations and 6.8 s,
although it has 6 expectations.

**Fix direction**: delete the exact copies and rename the other two to
"(multiple zones)". A lint step (`t_expectation_census.R` does it) would
keep it that way.

### T8. Test hygiene: unseeded randomness and small slips

- **Severity**: maintainability
- **Status**: read in the code
- **Where**: as listed

- **Unseeded random data**: 197 blocks draw random numbers (`runif()`,
  `rpois()`, `sample()` and so on); 155 of them set no seed inside the
  block, so the data depend on test order and on what ran before. Most
  are compile or summary tests where any data will do, but for example
  `tests/testthat/test_eval_ferrier_importance.R:209` picks 803 of the
  units at random with `sample.int()` in the slowest Ferrier test, so a
  failure there would not be reproducible.
- **`solve_fixed_seed()` ignores its `seed` argument**:
  `tests/testthat/helper_solve_fixed_seed.R:18` calls
  `withr::with_seed(500, ...)` instead of `with_seed(seed, ...)`. No caller
  passes `seed` today, so nothing breaks yet.
- **Wrong index in a portfolio check**:
  `tests/testthat/test_add_cuts_portfolio.R:89` multiplies solution `i`'s
  zone-2 layer by `sim_zones_features[[i]]` (zone `i`'s features) instead
  of zone 2's, so for the first solution it checks the wrong data.
- **Console noise**: 18 `verbose = TRUE` solves and several bare
  `print()` calls (e.g. `tests/testthat/test_add_absolute_targets.R:12`,
  `tests/testthat/test_TargetMethod.R:17`) write solver logs and problem
  summaries into the test output (69 KB of log for this run), which
  buries real warnings. With gurobi installed the logs also include
  license lines.
- **Tolerances**: apart from T5, explicit tolerances are tight (1e-5 to
  1e-8), which is good.

### T9. Exported functions with no or thin tests

- **Severity**: maintainability
- **Status**: reproduced (first pass by name matching)
- **Where**: `NAMESPACE` against `tests/testthat/`

`t_export_map.R` maps the 201 exported names (functions, S3 and S4
methods) to `test_that()` blocks that mention them. 118 have a test file of
their own. 34 are not mentioned by any block; most are expected (R6 base
class generators like `Objective` and `Solver`, re-exported `plot`, and the
`solve()` methods, which are tested through `solve()`). The ones that are
real gaps:

- **All 18 stubs in `R/deprecated.R`**, including the clash in T1 and
  `add_max_utility_objective()`, which still forwards to
  `add_max_wtd_sum_objective()` and so still produces solutions.
- **`add_single_portfolio()`** (`R/add_single_portfolio.R:37`): exported,
  no test at all.
- **`knit_print()` methods** for the three problem classes
  (`R/knit_print.R`): untested.
- **Thin** (one or two blocks): `simulate_cost()`, `simulate_species()`,
  `simulate_data()`, `as_per_km2()`, `number_of_problems()`,
  `problem_names()`, `binary_stack()`,
  `marxan_boundary_data_to_matrix()`.

Line coverage is high (98.6%, see "Line coverage"), so the gaps that
matter are in what the tests assert, not in which lines they run (T3).

### T10. Building the package needs every suggested solver, including scip

- **Severity**: maintainability
- **Status**: reproduced
- **Where**: `vignettes/package_overview.Rmd:878-890`; `DESCRIPTION:81`
  (scip in Suggests)

**Verification** (`07_verification.md`, 2026-12-04): holds, overstated.
Without scip, `R CMD build` fails after 5 min 19 s at the scip chunk.
Upstream CI is unaffected (`eval = !is_check`); the cost falls on local
builds.

`R CMD build` re-builds the vignettes, and the `package_overview` chunk
that demonstrates `add_scip_solver()` has no guard, so the build fails
without scip after 340 s:

```text
Error in `add_scip_solver()`:
! The scip package must be installed.
```

The vignette's `eval = !is_check` switch (`:20-29`) only turns evaluation
off under check or CI environments, not when a solver is missing. The
gurobi and cplexAPI chunks next to it would fail the same way on a machine
without those. `R CMD check --as-cran` then stops at "checking package
dependencies ... ERROR: Package suggested but not available: 'scip'" unless
`_R_CHECK_FORCE_SUGGESTS_=false`. Contributors without all six solvers
cannot build the package with the standard commands.

**Fix direction**: guard solver chunks with
`eval = requireNamespace("scip", quietly = TRUE)` (and so on), or set
`eval = FALSE` for chunks that only print a problem.

## Package check

`R CMD build` with vignettes fails (T10). With `--no-build-vignettes`
the build takes 4 s. `R CMD check --as-cran --no-tests --no-manual
--ignore-vignettes` with `_R_CHECK_CRAN_INCOMING_REMOTE_=false` and
`_R_CHECK_FORCE_SUGGESTS_=false` took 375 s and ended with
**Status: 2 NOTEs**, no WARNINGs, no ERRORs:

- **CRAN incoming feasibility (NOTE)**: "Unknown, possibly misspelled,
  fields in DESCRIPTION: 'Remotes'" (`DESCRIPTION:320-323`, needed for
  rcbc, cplexAPI and lpsymphony, but CRAN rejects it at submission, so it
  has to be stripped before each release), and "Package has a
  VignetteBuilder field but no prebuilt vignette index", which comes from
  skipping the vignettes here and would not appear in a full build.
- **Compilation flags (NOTE)**: `-mno-omit-leaf-frame-pointer`. This comes
  from the local R build's flags, not from prioritizr's `src/Makevars`;
  local only.
- INFO lines: scip unavailable for checking and for Rd cross-references;
  installed size 41.7 MB, of which 30 MB is the compiled library (`libs`).
  Installing (compiling the C++) took 114 s wall with 8 jobs.
- Examples ran in 78 s and passed. R code, Rd, and the rest of the checks
  were OK.

Without `_R_CHECK_FORCE_SUGGESTS_=false` the check stops at the
dependencies step because scip is missing (T10). The macOS, Ubuntu and
Windows CI workflows already set that variable and pass
`--no-build-vignettes`, which is why CI does not see T10.

## Timings

Sum of block times 1,221 s over 162 files (`t_timings.R`). The time is
spread thin: the slowest file takes 6.6%, the top 21 files take half,
47 take 80%, and 55 files take under 1 s each. 25 blocks take over 5 s
(222 s together); 4 take over 10 s (91 s).

By area: objectives 198 s, multi-objective (approaches, Cohon, multi
problem) 186 s, importance (`eval_*_importance`) 143 s, constraints
130 s, penalties 129 s, solver wrappers 125 s, portfolios 53 s.

### Slowest files

| rank | file | blocks | time (s) | share | cumulative | what makes it slow |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `eval_rank_importance` | 21 | 81.1 | 6.6% | 6.6% | 57 calls to `eval_rank_importance()`, each solving once per budget step |
| 2 | `calibrate_cohon_method` | 5 | 77.2 | 6.3% | 13.0% | rcbc with boundary penalties on the 90-cell simulated data, several solves per calibration plus reference solves (T5) |
| 3 | `eval_replacement_importance` | 13 | 40.1 | 3.3% | 16.2% | one solve per selected planning unit |
| 4 | `rij_matrix` | 11 | 35.6 | 2.9% | 19.2% | Tasmania polygons from prioritizrdata through exactextractr, three memory modes each |
| 5 | `add_hier_approach` | 9 | 32.5 | 2.7% | 21.8% | one solve per objective per run, with gurobi and generic solver variants |
| 6 | `solve_ConservationProblem` | 14 | 28.3 | 2.3% | 24.1% | many tiny solves and portfolios; per-solve `gc()` (T4) |
| 7 | `add_ref_point_approach` | 7 | 25.8 | 2.1% | 26.3% | several solves per approach |
| 8 | `add_cbc_solver` | 18 | 25.4 | 2.1% | 28.3% | many tiny solves (T4) |
| 9 | `add_cplex_solver` | 14 | 24.9 | 2.0% | 30.4% | many tiny solves (T4) |
| 10 | `add_min_shortfall_objective` | 16 | 24.0 | 2.0% | 32.3% | solves in single and multiple zones |
| 11 | `add_asym_connectivity_penalties` | 9 | 23.7 | 1.9% | 34.3% | R reference helper loops over all unit and zone pairs |
| 12 | `add_boundary_penalties_simple` | 12 | 23.3 | 1.9% | 36.2% | boundary penalties with large weights make harder MILPs |
| 13 | `add_locked_in_constraints` | 21 | 22.6 | 1.9% | 38.0% | many small solves (T4) |
| 14 | `add_highs_solver` | 19 | 21.9 | 1.8% | 39.8% | many small solves (T4) |
| 15 | `add_max_cover_objective` | 16 | 21.7 | 1.8% | 41.6% | solves in single and multiple zones |

### Slowest blocks

| rank | file | test | time (s) |
| --- | --- | --- | --- |
| 1 | `calibrate_cohon_method` | min set objective (approx = FALSE) | 31.2 |
| 2 | `calibrate_cohon_method` | min set objective (approx = TRUE) | 30.3 |
| 3 | `eval_ferrier_importance` | data.frame (complex dataset) | 18.1 |
| 4 | `rij_matrix` | x = sf (complex polygons), y = SpatRaster (fun = sum) | 11.1 |
| 5 | `add_extra_portfolio` | solver information | 9.6 |
| 6 | `add_boundary_penalties_simple` | minimum set and shortfall objective (solve, single zone) | 9.2 |
| 7 | `add_hier_approach` | expected trade-off behavior (gurobi solver) | 8.5 |
| 8 | `solve_ConservationProblem` | remove_duplicates = TRUE | 6.9 |
| 9 | `eval_rank_importance` | default budget-limited objective (single zone) | 6.8 (see T7) |
| 10 | `eval_rank_importance` | default budget-limited and explicit objectives give same result | 6.7 |
| 11 | `eval_replacement_importance` | parallel processing (skipped) | 6.2 |
| 12 | `add_shuffle_portfolio` | solve (parallel processing) (skipped) | 6.2 |
| 13 | `add_hier_approach` | expected trade-off behavior (generic solver, verbose = TRUE) | 6.1 |
| 14 | `add_asym_connectivity_penalties` | minimum set objective (solve, multiple zones) | 6.1 |
| 15 | `calibrate_cohon_method` | min shortfall objective (approx = FALSE) | 6.0 |

Notes on the slow blocks: the Ferrier "complex dataset" block scores 803
randomly chosen units of a real data set from `inst/testdata` (no solve;
the R reference implementation in `helper_ferrier_scores.R` is the slow
part). `remove_duplicates = TRUE` solves a 3-unit problem five times; its
6.9 s is almost all per-solve `gc()` (T4). The extra portfolio "solver
information" block asks gurobi for its whole solution pool on the
simulated data with `gap = 0`.

## Skips

All 17 skipped blocks in this run:

| reason | blocks | where |
| --- | --- | --- |
| `skip_if_not_installed("scip")`: scip not installed | 15 | `tests/testthat/test_add_scip_solver.R:3`, `:33`, `:57`, `:82`, `:110`, `:133`, `:155`, `:183`, `:213`, `:241`, `:270`, `:305`, `:348`, `:391`, `:416` |
| `skip_if_not_installed_for_parallel("prioritizr")`: installed prioritizr older than the loaded source (T6) | 2 | `tests/testthat/test_add_shuffle_portfolio.R:126`, `tests/testthat/test_eval_replacement_importance.R:371` |

No block skipped for OS, for `skip_on_cran()` (NOT_CRAN was true), or for a
missing non-solver package.

Skip helpers used across all 1,233 blocks (`t_skip_census.R`; a block can
use several):

| helper | blocks |
| --- | --- |
| `skip_on_cran()` | 384 |
| `skip_if_no_fast_solvers_installed()` (gurobi, cplexAPI or rcbc) | 226 |
| `skip_if_not_installed("gurobi")` | 40 |
| `skip_if_not_installed("ape")` | 38 |
| `skip_if_not_installed("igraph")` | 30 |
| `skip_if_not_installed("highs")` | 26 |
| `skip_if_not_installed("rcbc")` | 24 |
| `skip_if_not_installed("Rsymphony")` | 22 |
| `skip_if_not_installed("cplexAPI")` | 17 |
| `skip_if_not_installed("prioritizrdata")` | 17 |
| `skip_if_not_installed("lpsymphony")` | 15 |
| `skip_if_not_installed("scip")` | 15 |
| `skip_if_not_installed("slam")` | 14 |
| `skip_if_not_installed("vroom")` | 13 |
| `skip_on_os("windows")` | 12 |
| `skip_if_no_solvers_installed()` | 8 |
| `skip_if_not_installed("fields")` | 4 |
| `skip_if()` / `skip_if_not()` (native pipe, thread count, internal) | 6 |
| `skip_if_not_installed_for_parallel("prioritizr")` | 2 |

What different runs would cover:

| run | blocks that run | time in those blocks here |
| --- | --- | --- |
| CRAN (`NOT_CRAN` unset) | 0 (T2) | 0 |
| `NOT_CRAN=true`, no solver | 838 (68%) | 472 s |
| `NOT_CRAN=true`, all solvers except scip (this run) | 1,216 | 1,221 s |

## Line coverage

`covr::package_coverage(type = "tests")` with `NOT_CRAN=true`, on a fresh
`git archive` of `e128ed9f` (script `t_coverage.R`; about 32 minutes).
scip was not on the library path, so its wrapper shows 0%.

| scope | lines | covered |
| --- | --- | --- |
| R | 11,303 | 98.4% |
| C++ | 2,197 | 99.4% |
| total | 13,500 | 98.6% |

191 files are fully covered. Files with the most uncovered lines:
`R/add_scip_solver.R` (104, solver not installed),
`R/ConservationProblem-class.R` (20), `R/MultiConservationProblem-class.R`
(11), `src/rcpp_ferrier_score.cpp` (11), `R/add_feature_contiguity_constraints.R`
(9), `R/add_separation_constraints.R` (6), `R/add_xor_constraints.R` (6),
`R/eval_replacement_importance.R` (5).

What this means: with 98.6% of lines executed, most suspected bugs found in areas 1
to 4 must sit on lines the suite already runs (T3 checks this for the area 2
correctness findings). Coverage is not the main gap; weak oracles are (T3,
T5). Line coverage alone would not have flagged the apparent wrong-result
findings.

## Coverage

What was run:

- Line coverage with covr (above).

- The full test suite (earlier session, same commit, results reused from
  the saved ListReporter output; not rerun).
- `R CMD build` of a clean `git archive` of `e128ed9f` (fails on the scip
  vignette chunk, T10), then `R CMD build --no-build-vignettes` and
  `R CMD check --as-cran --no-tests --no-manual --ignore-vignettes` with
  `_R_CHECK_CRAN_INCOMING_REMOTE_=false` (no network) and
  `_R_CHECK_FORCE_SUGGESTS_=false` (scip missing).
- Four test files twice, with and without the pre-solve `gc()` (T4).
- The first Cohon test body, printing the compared values (T5).
- The deprecated stubs (T1) and a per-solver timing of a tiny problem
  (T4).

What was read:

- `tests/testthat.R`, every `helper_*.R` and `setup.R`.
- Static censuses over all 162 test files (skips, expectations, random
  draws, tolerances, duplicate names, export mentions).
- In full: the test files for cuts portfolio, cost constraints, knapsack
  boundary penalties, neighbor and contiguity constraints, max n targets
  met, Cohon calibration, `OptimizationProblem`, and the slow blocks listed
  above; skimmed the rest via the censuses.
- `R/deprecated.R`, the solver wrappers' `run()` methods, and
  `vignettes/package_overview.Rmd` around the solver chunks.

Not done:

- A full suite rerun without the pre-solve `gc()`; the T4 estimate comes
  from four files.
- Vignette rebuild and the examples step under `NOT_CRAN=true`.
