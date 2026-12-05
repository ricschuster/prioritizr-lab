# 02 Benchmark and regression harness

Status: agreed 2026-12-04 (Richard's answers are in "Decisions from
review"). Levels 1 and 2 are built in `bench/`; "As built" at the end lists
where the code departs from this note.

Workstream 2 (`00_project_brief.md`) changes prioritizr for speed without
changing results. This note designs the harness in `bench/` that checks
both: that a change leaves compiled problems and objective values unchanged
(the CLAUDE.md rule), and how much faster or leaner it is. The dataset
choice is recorded in
`docs/decisions/0004-benchmark-datasets.md`.

## Goals

1. **Regression gate.** For a candidate prioritizr commit and a baseline
   commit, say on a fixed scenario set whether every compiled problem is
   identical and every objective value matches. One command, one verdict.
2. **Timing and memory.** Measure where time and memory go (`problem()`,
   `compile()`, solver call, total `solve()`) at realistic sizes, before
   and after a change, with enough repeats to tell a real change from
   noise.
3. **Evidence for upstream PRs.** Produce a short Markdown table that can
   be pasted into a prioritizr PR description, with machine, versions and
   commits.

## Non-goals

- No solver benchmark. `prioritizr/benchmark` already compares solvers; we
  hold the solver fixed and measure prioritizr.
- No CI. The harness needs solvers, licences and gigabytes of data; it
  runs on the local machine. A small level 1 job could move to CI later.
- Nothing goes into `../prioritizr`. The harness installs and calls the
  package; it never edits it. Oracle tests that belong in prioritizr's
  own test suite (T3) are proposed upstream separately.

## Levels

Each level adds bigger or slower scenarios. Lower levels run on every
change; higher levels only when the change can affect them.

| level | data | checks | when | target run time |
| --- | --- | --- | --- | --- |
| 1 | brute-force problems (T3), prioritizr's simulated data (`sim_*`) | compiled problem identical; objective equals brute-force optimum or baseline | every change, and while developing | under 2 min |
| 2 | Tasmania (1,130 polygons, 33 features), Washington (10,757 cells, 396 features) | compiled problem identical; objective matches baseline; stage timings | every change | under 15 min |
| 3 | NPLCC 500 m (102,242 units, 72 features) | timing and peak memory, repeated; compiled problem identical | every performance change | under 1 h |
| 4 | NPLCC 200 m (606,180 units), plus 5000 m and 1500 m for scaling curves | timing and peak memory; compiled problem identical | on demand, for scaling claims | hours |

A change "passes" when levels 1 and 2 are clean. Levels 3 and 4 supply the
numbers for the PR description; they also check compiled problems, so a
change that only misbehaves at large sizes is still caught.

## Scenarios

A scenario is a named recipe: dataset, objective, targets, penalties,
constraints, decisions, solver settings. Scenarios are defined in one R
file per level (`bench/scenarios/level_1.R` and so on), each returning a
list of functions that build a `ConservationProblem` from loaded data. Code
rather than TOML, because some recipes (zones, connectivity data) are
awkward to write as parameters.

The set is chosen to cover the code each workstream 2 candidate touches
(`docs/review/00_summary.md`, "Workstream 2 candidates"), not every
combination.

| scenario group | levels | covers |
| --- | --- | --- |
| min set, relative targets, binary decisions | 1 to 4 | the core path; T4 (every solve) |
| min shortfall, max utility with budget | 1, 2 | budget objectives |
| boundary penalties (raster and `sf`) | 1 to 3 | `boundary_matrix()` on cells and polygons |
| locked in and locked out (Washington and Tasmania data) | 2 | constraint rows |
| connectivity penalties, `eval_connectivity_summary()` | 1, 2 | C14, the 4-D array path |
| zones (`sim_zones_*`) with zone targets | 1 | multi-zone indexing |
| proportion and semicontinuous decisions | 1 | column bounds |
| phylogenetic objective (`sim_phylogeny`, plus a caterpillar tree) | 1 | C15 |
| `data.frame` and `sf` feature columns | 1, 2 | P15 |
| raster `rij_matrix()` with both `memory` settings | 2 | K14 |
| portfolios (cuts, shuffle, gap) | 1, 2 | P16 (repeated solves) |
| rare richness, replacement and rank importance | 1, 2 | M11, P16 |
| multi-objective weighted sum, hierarchical | 1 | M10, P16 |

The NPLCC scenarios at levels 3 and 4 repeat the published benchmark's
min set problem (10% relative target, no boundary penalty) so that our
numbers can be put next to the 2022 ones, plus one boundary penalty
scenario (penalty 0.001) for the boundary path.

Scenario names are stable once added. A scenario is never changed in
place; a changed recipe gets a new name, so old results stay comparable.

## Comparing two prioritizr versions

### Builds

Baseline and candidate are git commits of `../prioritizr`. For each, the
harness runs `R CMD INSTALL` from a `git worktree` of that commit into its
own library, `bench/lib/<short sha>/` (git-ignored), and keeps it for
reuse. Installed builds, not `devtools::load_all()`: `load_all()` compiles
the C++ with `-O0 -g`, so timings would not reflect what users run.

Every measured run happens in a fresh R process (`callr::r()`) with only
that library prepended to `.libPaths()`, so the two versions never share a
session, garbage collector state or a cached object.

### Compiled problem identity

After `compile(p)` the harness extracts from the `OptimizationProblem`:
`A()` (as a `dgCMatrix`), `obj()`, `rhs()`, `sense()`, `lb()`, `ub()`,
`vtype()`, `modelsense()`, `row_ids()` and `col_ids()`, plus the
dimensions and `compressed_formulation()`. It stores them in a canonical
form (the sparse matrix as its `i`, `p` and `x` slots, without
`Matrix::drop0()`, so explicit zeros count) and records a SHA-256 hash of
the serialised list (`digest`, serialisation version 3).

Each scenario gets one of three verdicts:

- **Identical** (pass): the hashes match.
- **Equivalent** (pass, flagged): the hashes differ, but the two problems
  are the same up to a reordering of rows and columns, with every numeric
  value within 1e-12 relative. The check matches rows and columns by their
  content (a column by its `obj`, `lb`, `ub`, `vtype` and nonzeros; a row
  by its `rhs`, `sense`, `row_ids` label and nonzeros, after mapping the
  columns), not by position. The run summary lists every equivalent
  scenario and what moved, and the PR says why. A column reorder also
  needs the solution to map back to the same planning units, which the
  objective check below covers.
- **Different** (fail): anything else, including added or removed rows or
  columns, changed bounds or types, or a numeric change beyond 1e-12. The
  harness reports which components differ, how many entries, and the
  largest absolute difference. A change meant to reformulate the problem
  can only land with Richard's explicit sign-off, as CLAUDE.md requires.

Baseline fingerprints are cached per commit and scenario
(`bench/results/fingerprints/<sha>/`), so the baseline does not have to be
recompiled for every candidate.

### Objective values

Each scenario solves with the same solver and settings in both versions:
CBC by default, one thread, a fixed seed where the solver accepts one,
`gap = 0` and a time limit generous enough for the scenario to reach
optimality. CBC is what prioritizr ranks first among the open source
solvers (`add_default_solver()`, after Gurobi and CPLEX) and recommends in
its vignettes, it was faster than HiGHS and Gurobi at NPLCC 500 m and
200 m in the 2022
benchmark, and anyone can rerun it without a licence. Level 1 also runs
HiGHS and, when a licence is present, Gurobi, so a wrapper change is
checked against more than one solver.

- Pass: both runs report an optimal status and the objective values agree
  within 1e-6 relative (or 1e-9 absolute near zero). Solvers are not
  bitwise reproducible across runs, so exact equality is not required.
- The solutions themselves are compared and reported, but a different
  solution with the same objective is not a failure: problems with ties
  have several optima, and a change in column order may legitimately pick
  another one.
- Brute-force scenarios (level 1, at most about 20 planning units) also
  check the objective against the optimum found by enumeration, which
  tests the formulation itself, not only agreement between versions.

### Timing

Measured per stage in each run: data load (reported, not compared),
`problem()` and `add_*()`, `compile()`, the solver call (the `runtime`
attribute) and total `solve()` wall time. Peak memory per stage comes from
the process's high water mark (`VmHWM` in `/proc/self/status`), with a
separate process per stage where the stage dominates memory.

- Repeats: five per version at levels 2 and 3; three at level 4, where
  one NPLCC 200 m run can take many minutes. Runs alternate baseline and
  candidate (ABAB...) so drift in machine load hits both.
- Report: median and range per stage, and the ratio of medians. A change
  counts as faster (or slower) only if the two sets of runs do not
  overlap: every candidate run beats every baseline run. With five runs
  each, that happens by chance less than 1% of the time when nothing
  changed (2 of the 252 equally likely orderings), so it is a safe bar for
  a public claim, and it needs no assumption about how run times are
  distributed. With three runs each the chance is 10%, so level 4 results
  are labelled "indicative". Overlapping runs are reported as "within
  noise", with both medians.
- Noise floor: before the first real change, baseline `e128ed9f` is run
  against itself at levels 2 and 3. It must come out "within noise"
  everywhere, and its spread tells us how small a speed-up this machine can
  show.
- Caveat for T4: removing the pre-solve `gc()` changes what the `runtime`
  attribute and `solve()` wall time include. Both are reported, so the
  gain is shown as it lands for users, not as an artefact of where the
  timer starts.
- Each results file records the machine (cores, RAM), R version, package
  versions of prioritizr's dependencies and the solver, both commit SHAs
  and the date.

## Data

All datasets are prepared once into `bench/data/` (git-ignored) by
`bench/R/prepare_data.R`. Downloads are pinned to a tag or commit and
checked against a recorded SHA-256.

- **Simulated** data ships with each prioritizr build (`get_sim_*()`), so
  scenarios load it from the version under test.
- **Washington** and **Tasmania** come from `prioritizrdata` (0.3.3 here).
  To keep the data fixed across prioritizr versions, they are loaded once
  and saved as files in `bench/data/` with their hashes recorded.
- **NPLCC** follows `prioritizr/benchmark` at commit `5390240d` (tags
  v0.0.4 and v0.0.5), the code that produced the published 2022 results
  (release v0.0.5, `results.rda`). An earlier draft of this note named
  `586e2a74` (December 2023), but that commit's data preparation came after
  those results and differs from it: it rescales costs to a maximum of
  10,000 and rescales boundary data, while the published objectives (about
  1e9 to 1e10) need unscaled costs. `bench/R/prepare_nplcc.R` ports
  `5390240d`'s `01-import-data.R` and `02-prepare-data.R`. It reads the
  100 m cost and occupancy CSV (3.3 GB uncompressed, release v0.0.1) and
  the planning unit raster, aggregates to 5000, 1500, 500 and 200 m with
  max() (`na.rm = TRUE`, as `raster::aggregate()` did), uses the coarse
  cell number as the planning unit id, and sums cost and occupancy per
  coarse cell. Costs and boundary data are not rescaled. One departure: boundary
  matrices are made with the installed prioritizr's `boundary_matrix()`
  (9.0.1), because prioritizr 8.0.0 changed its output format. The port
  reproduces the published planning unit counts (1,478; 12,902; 102,242;
  606,180) and total cost (2,139,323,313,981). It takes about 5 minutes and
  peaks at 4.7 GiB. Prepared files go into `bench/data-manifest-nplcc.csv`,
  which only levels 3 and 4 check, and only for the sizes they load.

`bench/R/check_nplcc_reference.R` solves the published min set problems
(10% relative targets, CBC on one thread, 5% gap, boundary penalties 0,
1e-5 and 1e-3) with the current prioritizr. It checks each objective against
the v0.0.5 `results.rda`. That answers the open risk that the current version
may build those problems differently: on `e128ed9f` every objective at 5000
and 1500 m equals the published CBC value to the unit, except the 1e-3
penalty runs, which differ by 6 to 10 in about 5e9 (a different solution
within the gap). At 500 m the min set objective also matches. In 2022 CBC
errored on the 500 and 200 m penalty runs; on `e128ed9f` it solves the 500 m
ones in about 35 s.

The NPLCC 200 m data fits in memory on the local machine (15 GB) for one
process at a time; levels 3 and 4 never run scenarios in parallel.

## Layout

```text
bench/
  README.md            how to run, what each level checks
  run.R                entry point (Rscript bench/run.R ...)
  R/                   harness functions: build, fingerprint, solve, time, report
  R/prepare_data.R     one-time data preparation, with hashes
  scenarios/           level_1.R ... level_4.R
  data/                prepared datasets (git-ignored)
  lib/                 installed prioritizr builds per commit (git-ignored)
  results/             run output; fingerprints and summaries committed
```

Command line, run from `prioritizr-lab`:

```sh
Rscript bench/run.R --level 2 --baseline e128ed9f --candidate perf/t4-gcfirst
```

The run writes `bench/results/<date>_<baseline>_<candidate>/` with a CSV of
every measured run, a JSON of the environment, and `summary.md` (verdict
per scenario, timing table). The summary and the fingerprints are
always committed, in a PR in this repo for each upstream change, and the
upstream PR links to them; raw per-run CSVs are committed too when small
(under about 1 MB), otherwise kept local.

## Dependencies

Harness only, none added to prioritizr: `callr`, `digest`, `jsonlite`,
`readr` (NPLCC CSV), plus what prioritizr and `prioritizrdata` already
need. All are installed locally. No `bench` package, since we time whole
stages in separate processes rather than micro-benchmarking expressions.

## Build order

1. `prepare_data.R` for simulated, Washington and Tasmania; levels 1 and 2
   with fingerprints and objective checks; run baseline `e128ed9f` against
   itself, which must pass and shows the noise floor.
2. NPLCC preparation, checked against the published planning unit counts
   and objective values; levels 3 and 4.
3. First change, T4 (`gcFirst = FALSE` in every solver wrapper), on its
   own branch in `../prioritizr`, measured at levels 1 to 3.

## Decisions from review

Richard's answers, 2026-12-04:

1. **Solver**: CBC, not HiGHS, as the default regression solver; HiGHS and
   Gurobi as cross-checks at level 1 (see "Objective values").
2. **Compiled problem identity**: exact hash identity was too strict. A
   reordering of rows and columns with values within 1e-12 now passes as
   "equivalent", flagged in the summary (see "Compiled problem identity").
3. **Timing results**: committed in this repo for every change.
4. **Speed-up bar**: left to Claude's judgement. Kept as non-overlapping
   runs with five repeats per version, with the reasoning and a
   baseline-against-itself noise floor (see "Timing").

## As built (levels 1 and 2, 2026-12-04)

Where `bench/` departs from the sections above, and why:

- **Builds use `git archive`, not `git worktree`.** A worktree writes
  metadata into `../prioritizr/.git`; an archive only reads the clone,
  which stays read-only as CLAUDE.md asks. The archive skips the pkgdown
  `docs/` folder.
- **Checks run in a few worker processes per version, not one process per
  scenario.** Loading prioritizr and its spatial dependencies costs about
  7.5 s per process, which would have put level 1 near 20 minutes against
  its 2 minute target. Each version gets `--jobs` workers (4 at level 1, 2 at
  level 2), all running in parallel since checks are not timed; each worker
  loads one build and saves each result as soon as it is done. Level 1 takes
  about 2 minutes. Timing runs keep one fresh process per run, one at a
  time, as above.
- **Committed fingerprints are hashes only.** `bench/results/fingerprints/`
  holds per-component SHA-256 hashes, enough to tell whether two versions
  match. The full canonical problems, needed for the reordering test, are
  cached in `bench/cache/` (git-ignored): Washington's are tens of MB.
- **Prepared data is the prioritizrdata files themselves**, copied with
  their SHA-256 recorded in `bench/data-manifest.csv`, plus the Tasmania
  feature amounts per planning unit as a CSV for the `sf` and `data.frame`
  column scenarios.
- **The simulated zones scenarios use a cropped grid** (lower-left 70%,
  46 planning units). On the full 10 x 10 grid with 3 zones, CBC did not
  prove optimality at `gap = 0` within 10 minutes; cropped, it does in about
  a second. Richard chose to keep CBC and shrink the problem.
- **Washington is solved with a 1% gap**, Tasmania with 5% (below), level
  1 at gap 0.
  Neither CBC nor single-threaded Gurobi proved even plain min set on
  Washington optimal at gap 0 within 10 minutes (both stopped at the time
  limit, with or without locks); CBC at 1% reports optimal in 21 to 64 s,
  within 0.5% of Gurobi's best bound-limited answer. Richard chose this over
  shrinking Washington or switching it to Gurobi. CBC on one thread is
  deterministic, so when the compiled problems are identical the objectives
  must still agree within 1e-6; when they are only equivalent (reordered),
  CBC may take another path, so the objectives need only agree within the
  gap, and each solution is still checked against the baseline problem.
- **Tasmania is solved with a 5% gap.** Gurobi and HiGHS stopped at the 10
  minute limit at gap 0 on the unlocked min set (best 3057.0 and 3059.8),
  and CBC stopped at the limit at 1%. At 5% CBC solves min set,
  connectivity and boundary in under 3 s and min shortfall in about 250 s
  (so `tas_min_shortfall` is checked but not timed); at 2%, boundary took
  255 s and shortfall did not finish. Richard chose 5%. The comparison
  rule is the one for Washington.
- **Two check workers per version at most on this machine.** At level 2
  each worker holds Washington and peaks at 2 to 3 GiB; with 4 workers per
  version the session ran out of memory, and with 2 it bottomed out near
  2.3 GiB free of 15.
- **The Washington locks scenario caps its targets.** With urban cells
  locked out, 20% targets are infeasible (4 features have less than 20% of
  their amount outside them), so `wa_min_set_locked` caps each target at
  90% of the amount outside the locked out cells.
- **CBC is not seeded**: `add_cbc_solver()` has no seed argument. R's RNG
  is seeded before building and solving.
- **Peak memory is cumulative**: the high water mark after each stage, so
  the `solve` peak includes the stages before it. Separate processes per
  stage were not needed at levels 1 and 2.
- **An independent review of the harness** (one agent, before the first
  noise floor run) found ways a wrong change could pass. Fixed:
  - the reordering test could pair up planning unit columns in a different
    order and call the problems equivalent, though solutions would then be
    read against the wrong units. Planning unit columns (the first
    planning units x zones columns) may not move; if they would, the
    verdict is different. The fingerprint also records the planning unit,
    zone and feature counts and `obj_id`;
  - solutions were not checked. Each candidate solution is now checked
    against the baseline's compiled problem: variable bounds, every
    constraint row that involves only planning unit variables, and the
    objective value where all variables are planning unit variables;
  - some brute-force oracles could not tell a right formulation from a
    wrong one (the locks and the shortfall budget did not change the
    optimum). The tiny data now locks in unit 3 and locks out unit 2, which
    moves the min set optimum from 16.30 to 20.74, and min shortfall has its
    own budget (10) that leaves targets unmet (optimum 0.539);
  - in timing runs the solver was added after `compile()`, so the solver
    copy reused the data `compile()` had cached on the problem with
    `set_data()` and the timed `solve()` skipped that work. The solver copy
    is now made first;
  - failed timing runs were dropped silently; they now make the run FAIL
    and are listed in the summary. A timing verdict is indicative when
    either version has fewer than 5 finished runs. The data load stage is
    reported but not compared, as it mostly measures disk cache;
  - the check cache key now includes a hash of the bench code and the
    solver time limit, and results with an error are not cached;
  - a skipped solver (same error in both versions) no longer hides a
    compiled problem that differs, and missing values no longer crash the
    comparison.
- **Infinite values compare exactly.** The first level 2 check run failed
  `tas_importance_replacement` against itself: replacement importance is
  `Inf` for a unit whose removal makes the problem infeasible, and
  `Inf - Inf` is `NaN`. Infinities must now match exactly; the same fix
  stops `Inf` passing against a finite value under the relative tolerance.
- **Noise floor (`e128ed9f` against itself, 2026-12-04).** Level 1: 73 of
  73 checks pass, about 2 minutes. Level 2: 18 of 18 checks pass and all
  140 timing runs finish (about 2.5 hours in all). Of 70 compared timing
  stages, 69 are within noise; `wa_min_set_locked` build came out
  "slower" by 1.9% with no overlap, the false positive the non-overlap
  rule allows (under 1% per comparison, so about one in 70). Run-to-run
  spread is about 1 to 3% for solve and build, and peak memory varies by
  a few MiB. A minimum effect size (for example 5%) alongside the
  non-overlap rule would remove such flags; not added yet.

## As built (levels 3 and 4, 2026-12-05)

- **Data and reference check**: see "Data" above. The port follows
  benchmark commit `5390240d`, not `586e2a74`, and matches the published
  counts, total cost and CBC objectives.
- **Separate manifest.** NPLCC files are recorded in
  `bench/data-manifest-nplcc.csv`, and a run hashes only the files of the
  sizes it loads (level 3: 500 m; level 4: all four). Levels 1 and 2 never
  see NPLCC files, so preparing them does not invalidate their cache.
- **`id` column.** Current `problem()` wants an `id` column in a data.frame
  of planning units; the 2021 data calls it `pu`, so the loader renames it
  and leaves the prepared files as they were.
- **Scenarios.** Level 3: `nplcc_500_min_set` and
  `nplcc_500_min_set_boundary` (penalty 1e-3), CBC, 5% gap as published.
  Level 4: the same two recipes at 5000, 1500, 500 and 200 m.
- **Checks one version at a time.** At levels 3 and 4 the baseline's check
  workers finish before the candidate's start (`--jobs` defaults to 1), so
  two large problems are never in memory together.
- **Memory, and the 200 m limit.** At 500 m one solve peaks at 5.3 GiB
  (min set) and 6.9 GiB (boundary), of which 1.1 GiB is reached by
  `compile()`: the solve step itself adds about 4 GiB, almost all inside
  CBC (see `03_solve_memory.md`). The 200 m min set solve was killed for lack of
  memory at 14.4 GiB on this machine (15 GiB for WSL2); scaled from 500 m
  it needs about 30 GiB, the boundary scenario more. Level 4's 200 m
  scenarios therefore need a machine with 64 GiB or more (128 GiB to run
  both versions' checks side by side), and its own noise floor run first.
  Everything else in levels 3 and 4 runs here.
- **Noise floor (`e128ed9f` against itself, level 3, 2026-12-05).** Both
  checks pass (problems identical, objectives match), all 20 timing runs
  finish, and all 10 compared stages are within noise, in about 16
  minutes. Min set solves in 17 s (solver 13 s), the boundary scenario in
  41 s (solver 36 s); spread is about 1 to 3% for solve, and peak memory
  is identical to the MiB.
