# Bench run: e128ed9f against e128ed9f, level 3

Verdict: **PASS**

- Baseline: `e128ed9f0019abfac9187a65116a06870fd11f89` (e128ed9f)
- Candidate: `e128ed9f0019abfac9187a65116a06870fd11f89` (e128ed9f)
- Date: 2026-12-05 05:10:43 MST; machine: AMD Ryzen 7 PRO 5850U with Radeon Graphics, 16 cores, 15 GiB RAM; R version 4.6.1 (2026-06-24)
- Timing repeats per version: 5 (alternating baseline and candidate)
- Environment and package versions: `env.json`

## Checks

Compiled problem: identical (hash match), equivalent (same up to row and
column order or within 1e-12) or different. Objective: optimal in both and
within 1e-6 relative. Oracle: brute-force optimum. Solution: each candidate
solution is also checked against the baseline's compiled problem (bounds,
constraints on planning unit variables, objective value); a different
solution with the same objective is not a failure.

| scenario | solver | problem | objective | oracle | solution | values | result |
| --- | --- | --- | --- | --- | --- | --- | --- |
| nplcc_500_min_set | cbc | identical | match | - | same; candidate on baseline problem: ok (72 rows, objective) | - | pass |
| nplcc_500_min_set_boundary | cbc | identical | match | - | same; candidate on baseline problem: ok (72 rows) | - | pass |

## Timing

Seconds (peak_mib: MiB), median (min to max). A stage is faster or slower
only when the two sets of runs do not overlap; with 5 runs each that
happens by chance under 1% of the time when nothing changed. Fewer than
5 finished runs on either side are marked indicative. `runs` is
baseline / candidate runs finished. `load` is reported, not compared.
`solve` is the wall time of `solve()`, which compiles again;
`solver_runtime` is the `runtime` attribute.

| scenario | stage | baseline | candidate | ratio | runs | verdict |
| --- | --- | --- | --- | --- | --- | --- |
| nplcc_500_min_set | load | 1.18 (1.17 to 1.21) | 1.19 (1.17 to 1.24) | 1.007 | 5 / 5 | reported only |
| nplcc_500_min_set | build | 2.59 (2.35 to 2.63) | 2.34 (2.32 to 2.59) | 0.906 | 5 / 5 | within noise |
| nplcc_500_min_set | compile | 0.56 (0.51 to 0.58) | 0.52 (0.50 to 0.53) | 0.925 | 5 / 5 | within noise |
| nplcc_500_min_set | solve | 16.84 (16.66 to 17.08) | 16.99 (16.45 to 17.28) | 1.009 | 5 / 5 | within noise |
| nplcc_500_min_set | solver_runtime | 13.03 (12.74 to 13.09) | 13.03 (12.55 to 13.13) | 0.999 | 5 / 5 | within noise |
| nplcc_500_min_set | peak_mib | 5273 (5273 to 5273) | 5273 (5273 to 5273) | 1.000 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | load | 1.19 (1.16 to 1.34) | 1.24 (1.17 to 1.33) | 1.038 | 5 / 5 | reported only |
| nplcc_500_min_set_boundary | build | 2.50 (2.36 to 2.67) | 2.46 (2.36 to 2.64) | 0.983 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | compile | 0.75 (0.73 to 0.85) | 0.76 (0.76 to 0.84) | 1.020 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | solve | 41.39 (41.18 to 41.59) | 41.28 (40.79 to 41.71) | 0.997 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | solver_runtime | 36.34 (36.09 to 36.42) | 36.18 (35.74 to 36.52) | 0.996 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | peak_mib | 6943 (6942 to 6943) | 6943 (6943 to 6943) | 1.000 | 5 / 5 | within noise |
