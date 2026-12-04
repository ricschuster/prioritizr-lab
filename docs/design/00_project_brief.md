# 00 Project Brief

## What this is

prioritizr-lab is a private workspace for reviewing, speeding up and possibly
porting the prioritizr R package (systematic conservation prioritization with
mixed integer linear programming).

It is a working area for the maintainer, not part of the package and not a
fork. The goal is a healthier, faster prioritizr, and a clear answer on
whether a Python version is worth building.

## Who it is for

- Richard Schuster, prioritizr maintainer.
- prioritizr co-authors (Jeffrey Hanson and others), who will review any
  upstream PR and may read the review and port write-ups.

## The core idea (one screen)

prioritizr users build a problem from planning units, features, an objective,
targets, constraints, penalties, decisions, a portfolio and a solver. Each
`add_*()` function attaches an R6 object to a `ConservationProblem`.
`compile()` turns the problem into an `OptimizationProblem` (a sparse MILP
held in C++ by the `OPTIMIZATIONPROBLEM` class in `src/`), and `solve()` hands
it to a solver and maps the result back onto the user's spatial data.

This project reviews that pipeline end to end, measures where time and memory
go, improves the slow parts without changing results, and then judges how much
of the design would carry over to Python.

## Workstreams

1. **Code review.** Correctness, maintainability, and performance hotspots,
   with findings in `docs/review/`. Plan: `01_code_review_plan.md`.
2. **Performance refactor.** A benchmark and regression harness in `bench/`
   (realistic problem sizes; raster and sf inputs; zones; connectivity
   penalties). Baseline timings first, then targeted changes, each one an
   upstream PR that leaves compiled problems and objective values unchanged.
3. **Python port exploration.** What maps across (the C++ core, perhaps via
   pybind11; solver APIs such as gurobipy and highspy; geopandas and rasterio
   for spatial data), what must be rewritten, and an estimate of effort. A
   write-up in `docs/design/`, plus at most a throwaway prototype.

## Explicit non-goals (for now)

- No public API changes to prioritizr.
- No changes to prioritizr's CI, conventions or repo settings from here.
- No Python package release. A real port gets its own repo and its own
  decision with the co-authors.

## Design principles

1. **Results must not change.** Users rely on prioritizr for real planning
   decisions; a faster package that changes solutions is a regression.
2. **Measure before changing.** Every performance PR cites a benchmark.
3. **Small upstream PRs.** Easy for co-authors to review, easy to revert.

## Open questions

- Should the Python exploration be discussed with the co-authors before
  much time goes into it?
- Which real-world datasets should the benchmark use (sizes, formats), and
  can any of them be shared?
