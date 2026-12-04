# Area 5 helper scripts

Scripts behind the tables and findings in `../../05_tests_health.md`. They
read prioritizr at commit `e128ed9f` (read-only) and, where noted, a saved
test run. None of them change prioritizr.

The saved test run is `as.data.frame()` of a `testthat::ListReporter`
result from `devtools::test(reporter = testthat::ListReporter$new())` with
`NOT_CRAN=true`. It is not committed (it holds local paths, and the run log
holds solver license lines).

| script | what it produces | finding |
| --- | --- | --- |
| `t_timings.R <rds> [n_top] [out.csv]` | per-file and per-test timing tables, share of total time | timing tables, T4 |
| `t_skip_census.R <tests/testthat> [out.csv]` | which `skip_*()` helpers each `test_that()` block calls; what a CRAN or no-solver run would cover | skip tables, T2, T6 |
| `t_expectation_census.R <tests/testthat> [out.csv]` | blocks whose expectations are only shape checks, unseeded random draws, explicit tolerances, duplicated test names | T5, T7, T8 |
| `t_export_map.R <prioritizr> [out.csv]` | exported names against the test blocks that mention them | T9 |
| `t_gc_overhead.R <tests/testthat> <filter> <TRUE/FALSE>` | times selected test files with and without the `gc()` that `system.time()` runs before every solver call | T4 |
| `t_tiny_solve.R` | per-solve time of a 3-unit problem for each solver, and a profile of where it goes | T4 |
| `t_deprecated.R` | calls the defunct stubs that clash in `R/deprecated.R` | T1 |
| `t_cohon_tolerance.R <tests/testthat>` | reruns the first `calibrate_cohon_penalty()` test and prints the two values its `tolerance = 300` compares | T5 |
| `t_coverage.R <clean source> <out.rds>` | line coverage of the suite with covr, by file and by language | Line coverage, T3 |

Run the scripts with an installed copy of `e128ed9f` on the library path
(`R_LIBS=<lib> Rscript <script> ...`), and with the solvers named in the
report installed for the solve-based ones.

`t_gc_overhead.R` was run with the filter
`'add_locked_in_constraints|add_cbc_solver|eval_rank_importance|add_min_shortfall_objective'`.
