# bench/: regression and timing harness for prioritizr

Checks that a prioritizr change leaves compiled problems and objective values
unchanged, and measures how much faster or leaner it is. The design, with
the reasoning behind every threshold, is in
[`docs/design/02_bench_harness.md`](../docs/design/02_bench_harness.md); the
datasets are fixed by
[ADR 0004](../docs/decisions/0004-benchmark-datasets.md).

Levels 1 and 2 are built. Levels 3 and 4 (NPLCC) come next.

## Run it

From `prioritizr-lab`, with prioritizr cloned at `../prioritizr`:

```sh
# once: copy Washington and Tasmania out of prioritizrdata, record hashes
Rscript bench/R/prepare_data.R

# compare a candidate commit or branch with a baseline
Rscript bench/run.R --level 1 --baseline e128ed9f --candidate perf/t4-gcfirst
Rscript bench/run.R --level 2 --baseline e128ed9f --candidate perf/t4-gcfirst
```

Each run prints progress, writes `bench/results/<date>_<baseline>_<candidate>_L<level>/`
and exits with status 0 on PASS, 1 on FAIL. Other options (`--scenarios`,
`--solvers`, `--repeats`, `--jobs`, `--no-cache`, `--time-limit`, `--timeout`,
`--out`)
are listed at the top of `run.R`.

A change passes when levels 1 and 2 both pass.

## What it does

1. **Builds.** Each commit is installed with `R CMD INSTALL` into
   `bench/lib/<sha>/` (git-ignored) from a `git archive` of `../prioritizr`,
   so the clone is only read. Builds are kept and reused.
2. **Checks**, per scenario and solver. Each version's checks run in its own
   worker processes (`--jobs` per version, 4 at level 1 and 2 at level 2,
   all in parallel: checks are not timed). Level 1 takes about 2 minutes.
   At level 2 each worker peaks at 2 to 3 GiB, so on a 15 GiB machine do
   not raise `--jobs` above 2.
   For each check:
   - the compiled problem (`compile()` or `multi_compile()`) is fingerprinted:
     `A` (slots as stored, explicit zeros count), `obj`, `rhs`, `sense`,
     `lb`, `ub`, `vtype`, `row_ids`, `col_ids`, dimensions and
     `compressed_formulation()`, plus the planning unit, zone and feature
     counts and `obj_id`, hashed with SHA-256. Verdict: **identical**,
     **equivalent** (same up to row and column order, values within 1e-12;
     planning unit columns may not move) or **different** (fails);
   - the problem is solved on one thread with `gap = 0` (Washington 1%,
     Tasmania 5%, as no solver proves them at 0 in reasonable time); both must be optimal
     and agree within 1e-6 relative, or, with a gap and a reordered
     problem, within the gap;
   - brute-force scenarios (`bf_*`, 16 planning units) also compare with the
     optimum found by enumerating all 65,536 selections;
   - derived results (importance scores, summaries) are compared where a
     scenario defines them;
   - each candidate solution is checked against the baseline's compiled
     problem: variable bounds, constraint rows on planning unit variables
     only, and the objective value where all variables are planning unit
     variables;
   - a different solution with the same objective is reported, not failed.
3. **Timing** (level 2 by default: 5 runs per version, alternating), each run
   in a fresh process: data load, `problem()` and `add_*()` ("build"),
   `compile()`, `solve()` wall time, the solver's `runtime` attribute, and
   peak memory (`VmHWM`). The solver copy of the problem is made before
   `compile()`, so the timed `solve()` does all the work a user's does. A
   stage is faster or slower only when the two sets of runs do not overlap;
   with fewer than 5 finished runs in either version the verdict is
   indicative. Data load is reported, not compared. A failed timing run
   fails the whole run.

## Files

```text
run.R                 entry point
R/common.R            paths, hashing, timing helpers
R/build.R             install a commit into bench/lib/
R/data.R              dataset loaders, tiny brute-force data, manifest check
R/fingerprint.R       compiled problem canonical form and comparison
R/worker.R            what each child process runs
R/report.R            verdicts and summary.md
R/prepare_data.R      one-time data preparation
scenarios/level_1.R   brute-force and simulated data (cbc, highs, gurobi)
scenarios/level_2.R   Washington and Tasmania (cbc)
data-manifest.csv     SHA-256 of every prepared data file (committed)
data/                 prepared data (git-ignored)
lib/                  installed builds (git-ignored)
cache/                cached baseline check results (git-ignored)
results/              summaries and fingerprints (committed)
```

## Results and caching

`summary.md`, `checks.csv`, `timing.csv`, `env.json` and `runs.csv` are
committed in a PR in this repo for each upstream change.
`results/fingerprints/<sha>/` holds the per-component hashes of every
compiled problem, which is enough to see whether two versions match; the
full canonical problems, needed to test for reordering, are cached in
`cache/` only, as Washington's are tens of MB.

Baseline check results without errors are cached per commit and per
environment (R version, dependency versions, data manifest, the bench code
and the solver time limit), so later runs against the same
baseline recheck only the candidate. A run whose baseline and candidate are
the same commit never uses the cache: that is the noise floor run, and it
also shows that fingerprints are reproducible across processes.

## Scenarios

Scenario names are stable: a changed recipe gets a new name, so old results
stay comparable. Each scenario is a list with `data`, `build` (returns the
problem without a solver), `solvers`, and optionally `oracle`, `evaluate`
and `timing = FALSE`; see the header of `scenarios/level_1.R`.

## Known limits

- CBC has no seed argument in `add_cbc_solver()`, so its runs are not
  seeded; `set.seed()` is called before building and solving for the
  R-side randomness (shuffle portfolios).
- Peak memory is the process high water mark after each stage, so it is
  cumulative: the peak for `solve` includes everything before it.
- Gurobi checks are skipped, not failed, when both versions give the same
  error (for example no licence); the same holds for HiGHS.
