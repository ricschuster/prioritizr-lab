# CLAUDE.md

Working rules and durable context for this project. This file is loaded into
context automatically, so keep it to direction and rules, not a task list.

## Project name

prioritizr-lab

## Project purpose

A public workspace for improving the prioritizr R package
(<https://github.com/prioritizr/prioritizr>), which Richard maintains (`cre`)
with Jeffrey Hanson and other co-authors. prioritizr builds and solves
systematic conservation planning problems as mixed integer linear programs
(MILP). This repo holds everything that is not package code: review findings,
benchmarks, design notes, ADRs and handoffs. See
`docs/design/00_project_brief.md` for the full brief.

## Project status

Set up on 2026-12-04. Workstream 1 (code review) is next; the plan is in
`docs/design/01_code_review_plan.md`. Open GitHub issues in this repo are the
live task tracker; the latest file in `docs/handoffs/` gives the current state.

## Scope

Three workstreams, in this order:

1. **Code review** of prioritizr: suspected correctness bugs, maintainability, and
   performance hotspots. Findings go in `docs/review/`.
2. **Performance refactor**: benchmark and regression harness first (in
   `bench/`), then targeted changes, each landing in prioritizr as its own PR.
3. **Python port exploration**: feasibility study only, written up in
   `docs/design/`. A real port, if it happens, gets its own new repo.

Not in scope: changing prioritizr's public API, its conventions or its CI from
here; publishing anything to the upstream repo without Richard's say-so.

## Stack

- prioritizr itself: R (R6 classes, roxygen2, testthat 3) with a C++ core via
  Rcpp/RcppArmadillo in `src/`. Spatial inputs via sf, terra, exactextractr.
  Solvers: gurobi, highs, rcbc, cplexAPI, lpsymphony, Rsymphony.
- This repo: Markdown docs, plus R scripts for benchmarks under `bench/`.
- Local machine (WSL2, 16 cores, 15 GB RAM) has R 4.6.1 with gurobi, highs,
  rcbc, scip, sf, terra, exactextractr, testthat and devtools installed
  (scip is needed for `R CMD build`, which runs the vignettes).

## Where prioritizr lives

The upstream package is cloned as a sibling: `../prioritizr` (from
`/mnt/c/Claude_Code/prioritizr-lab`). Rules for that clone:

- It uses sparse checkout to exclude the generated pkgdown `docs/` folder,
  whose case-colliding file names break on `/mnt/c`. Do not undo that.
- Follow prioritizr's own conventions there: its code style, `NEWS.md`
  entries, roxygen docs, testthat tests, `.Rbuildignore`, and its
  `CONTRIBUTING.md`. None of this repo's process files go into it.
- Read-only during the review. Changes happen on branches, one change per
  branch, and nothing is pushed upstream or opened as a PR without asking
  Richard first. Co-authors review upstream PRs.

## Commands

Run from `../prioritizr`:

- Load for interactive work: `Rscript -e 'devtools::load_all()'`
- Full tests: `Rscript -e 'devtools::test()'` (slow; many tests need a solver)
- One file: `Rscript -e 'devtools::test(filter = "add_min_set_objective")'`
- Package check (gate upstream): `R CMD build . && NOT_CRAN=true R CMD check --as-cran prioritizr_*.tar.gz`
  (`tests/testthat.R` runs no tests unless `NOT_CRAN=true`)

## Working rules

- Branch from `main`; one short-lived branch per change. Open a pull request
  into `main`.
- `main` is protected: the `checks` CI job must pass. Merge with
  `gh pr merge <n> --squash --auto`; first list all open pull requests
  (handoffs included) and merge in dependency order
  (`docs/decisions/0003-protect-main-and-auto-merge.md`).
- Conventional Commits (for example `feat: ...`, `fix: ...`, `docs: ...`).
- No em dashes in code, comments, docs, commit messages, or user-facing text.
- Review findings cite `file:line` in prioritizr at a named commit, say how
  the behaviour shows up (inputs and the result), and are marked
  reproduced, read (in the code only) or not reproduced.
- Never call a finding a bug until a prioritizr maintainer agrees: use
  "suspected bug" or "suspected bug or intended", here and upstream
  (`docs/decisions/0002-no-bug-label-without-maintainer.md`).
- Any change that could alter a solution must be shown not to change compiled
  problems or objective values on the regression set in `bench/`.
- Significant technical or design decisions get an ADR in `docs/decisions/`.
- Design notes live in `docs/design/`; session handoffs in `docs/handoffs/`.
