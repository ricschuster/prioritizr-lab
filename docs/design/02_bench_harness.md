# 02 Benchmark and regression harness

Status: draft for Richard's review. No harness code is written until this
note is agreed.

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

- **Identical** (pass): the hashes match.
- **Different**: the harness then reports which components differ, the
  number of differing entries and the largest absolute difference. Two
  diagnostic checks help judge a difference: whether it is only a row or
  column permutation, and whether every numeric difference is within
  1e-12 relative. Neither turns a difference into a pass. A change that
  intends to reorder or reformulate the problem says so in its PR and gets
  Richard's sign-off, as CLAUDE.md requires.

Baseline fingerprints are cached per commit and scenario
(`bench/results/fingerprints/<sha>/`), so the baseline does not have to be
recompiled for every candidate.

### Objective values

Each scenario solves with the same solver and settings in both versions:
HiGHS by default (open source, so anyone can rerun it), one thread, a fixed
seed where the solver accepts one, `gap = 0` and a time limit generous
enough for the scenario to reach optimality. Level 1 also runs Gurobi when
a licence is present.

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

- Repeats: level 2 three per version; levels 3 and 4 five per version
  (three for NPLCC 200 m). Runs alternate baseline and candidate (ABAB...)
  so drift in machine load hits both.
- Report: median and range per stage, and the ratio of medians. A change
  counts as faster only if the candidate's slowest run beats the
  baseline's fastest; otherwise the table says "within noise".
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
- **NPLCC** follows `prioritizr/benchmark` at commit `586e2a74`:
  `code/R/analysis/01-import-data.R` and `02-prepare-data.R` read the
  100 m cost and occupancy CSV (3.3 GB uncompressed, in the downloaded
  zip) and the planning unit raster (`data/raw/planning-units/nplcc_planning_units.tif`,
  2 MB, to be downloaded at that commit), aggregate to 5000, 1500, 500 and
  200 m with `terra::aggregate(fun = "max")`, sum occupancy per new unit,
  rescale cost to a maximum of 10,000 and build rescaled boundary
  matrices. Our port of those steps must reproduce the published planning
  unit counts (1,478; 12,902; 102,242; 606,180) before it is used.

Before comparing with the 2022 numbers, the harness solves the published
min set scenarios with the current prioritizr and checks the objective
values against the v0.0.5 `results.rda`. That answers the open risk that
the current version may build those problems differently.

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
committed with the PR in this repo that documents the change; raw per-run
CSVs are committed too when small (under about 1 MB), otherwise kept local.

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

## Open questions for Richard

1. Is HiGHS right as the default regression solver, with Gurobi as a
   second check at level 1 only? Gurobi is faster at level 3 and 4 but
   needs a licence to rerun.
2. Exact hash identity for compiled problems, with permutation and 1e-12
   checks as diagnostics only: strict enough, or too strict for changes
   that reorder rows on purpose?
3. Should timing summaries be committed here per change, or only quoted in
   the upstream PR?
4. Is "five repeats, ABAB order, slowest candidate beats fastest baseline"
   the right bar for claiming a speed-up?
