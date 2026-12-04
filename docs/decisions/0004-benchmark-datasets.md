# Benchmark datasets for the bench/ harness

## Status

Accepted

## Context

Workstream 2 needs real datasets to check that changes leave compiled
problems and objective values unchanged, and to time changes at sizes
users run. This repo is public, so every dataset must be public too. The
datasets were agreed with Richard on 2026-12-04; the harness design is in
`docs/design/02_bench_harness.md`.

## Decision

The `bench/` harness uses these datasets:

- **Washington** (`prioritizrdata` `get_wa_pu()` and `get_wa_features()`:
  10,757 raster planning units, 396 features), the main benchmark for
  regression checks and stage timings.
- **Tasmania** (`prioritizrdata` `get_tas_pu()` and `get_tas_features()`:
  1,130 polygon planning units, 33 features), for the `sf` and polygon
  code paths.
- **NPLCC** (Schuster et al. 2020, 72 bird species, cost from land
  values; `prioritizr/benchmark` release `v0.0.1` and code at commit
  `586e2a74`), aggregated as in that repo to 5000 m (1,478 units),
  1500 m (12,902), 500 m (102,242) and 200 m (606,180), for large-size
  timing and memory.
- Small brute-force problems (review finding T3) and prioritizr's own
  simulated data (`get_sim_*()`), for fast exact checks.

Rejected:

- Aggregating or disaggregating Washington to other grids: it would add
  sizes but not realism, and NPLCC already covers large sizes with real
  data.
- An internal Canada-wide dataset (9.9 million planning units at 1 km):
  not public, so it must not be used, named as a source of results or
  stored anywhere in this repo.

## Consequences

- Anyone with the public data and a solver can rerun the regression set.
- Downloaded and prepared data live in `bench/data/`, which is
  git-ignored; downloads are pinned and checked by SHA-256.
- The NPLCC 200 m problem (606,180 units) is the largest size measured;
  claims about scaling beyond it are extrapolations and say so.
- The 2022 NPLCC timings came from an older prioritizr on another
  machine. The harness rechecks their objective values with the current
  version before any comparison.
- Adding or replacing a dataset needs a new ADR that supersedes this one.
