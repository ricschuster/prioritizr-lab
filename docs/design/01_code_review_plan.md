# 01 Code Review Plan

Review target: prioritizr `main` at commit `e128ed9f` (2026-12-01, "Add
add_separation_constraints(), add_xor_constraints()"). About 45,000 lines of
R in `R/` (much of it roxygen), 5,200 lines of C++ in `src/`, and 175 test
files.

## What to look for

- **Correctness**: wrong results, wrong indices (0- vs 1-based, zones x
  planning units ordering), integer overflow, NA and edge-case handling, R
  and C++ disagreeing about sizes, solver status codes misread.
- **Performance hotspots**: dense copies of sparse matrices, R-level loops
  over planning units or features, repeated work in `compile()` or
  `solve()`, copies across the R/C++ boundary. Note them for workstream 2;
  do not fix them during the review.
- **Maintainability**: duplicated logic across objectives, constraints and
  solvers; dead code; the many near-identical `rcpp_apply_*` files.
- **Tests**: which behaviours have no test; which tests are skipped without a
  solver; how long the suite takes.

## Areas (one reviewer pass each)

1. **Core pipeline**: `ConservationProblem-class.R`, `problem.R`,
   `compile.R`, `solve.R`, `OptimizationProblem-class.R`,
   `optimization_problem.R`, `src/optimization_problem.{h,cpp}`, portfolios,
   solver wrappers (`add_*_solver.R`, `solvers.R`).
2. **C++ core**: every `src/rcpp_*.cpp`, `functions.{h,cpp}`. Indexing,
   overflow, memory, `reserve` sizes, agreement with the R callers.
3. **Problem components in R**: objectives, targets and `spec_*` target
   methods, constraints, penalties, decisions, and the data prep they use
   (`rij_matrix.R`, `fast_extract.R`, `boundary_matrix.R`,
   `adjacency_matrix.R`, `connectivity_matrix.R`, `proximity_matrix.R`).
4. **Outputs and multi-objective**: `eval_*`, importance, summaries,
   `MultiConservationProblem-class.R`, approaches, `multi_compile.R`,
   Marxan import.
5. **Tests and package health**: run the test suite with timings, note
   failures, slow files and gaps.

## Output

One file per area in `docs/review/` (`01_core_pipeline.md` and so on), each
finding with: title, severity (suspected bug / risk / perf /
maintainability), `file:line` at the commit above, the failure scenario,
and whether it was reproduced by running code. No finding is called a bug
until a maintainer agrees (`docs/decisions/0002-no-bug-label-without-maintainer.md`). Then `docs/review/00_summary.md` ranks the
findings and proposes what becomes an upstream issue.

## Early note

`src/optimization_problem.h`: the sized constructor reserves `_rhs` with
`ncol` and `_lb`/`_ub` with `nrow`, which looks swapped (rows hold rhs and
sense; columns hold bounds). That only affects pre-allocation, not results,
but should be checked in area 2.
