# Bench run: 80dd82a3 against e128ed9f, level 3

Verdict: **PASS**

- Baseline: `e128ed9f0019abfac9187a65116a06870fd11f89` (e128ed9f)
- Candidate: `80dd82a32434b98077329f8e44a4d55d2c2f4787` (80dd82a3)
- Date: 2026-12-05 05:27:14 MST; machine: AMD Ryzen 7 PRO 5850U with Radeon Graphics, 16 cores, 15 GiB RAM; R version 4.6.1 (2026-06-24)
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
| nplcc_500_min_set | load | 2.30 (2.04 to 5.82) | 2.12 (1.73 to 2.55) | 0.922 | 5 / 5 | reported only |
| nplcc_500_min_set | build | 3.95 (3.19 to 9.19) | 3.20 (3.03 to 7.30) | 0.809 | 5 / 5 | within noise |
| nplcc_500_min_set | compile | 0.87 (0.79 to 1.66) | 0.82 (0.64 to 2.12) | 0.948 | 5 / 5 | within noise |
| nplcc_500_min_set | solve | 27.68 (23.40 to 31.22) | 26.46 (22.66 to 33.58) | 0.956 | 5 / 5 | within noise |
| nplcc_500_min_set | solver_runtime | 21.01 (18.28 to 23.58) | 20.68 (18.21 to 28.60) | 0.984 | 5 / 5 | within noise |
| nplcc_500_min_set | peak_mib | 5273 (5272 to 5273) | 5358 (5358 to 5359) | 1.016 | 5 / 5 | more |
| nplcc_500_min_set_boundary | load | 1.43 (1.26 to 1.81) | 1.35 (1.22 to 1.60) | 0.944 | 5 / 5 | reported only |
| nplcc_500_min_set_boundary | build | 2.71 (2.64 to 3.19) | 2.62 (2.52 to 2.82) | 0.966 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | compile | 0.94 (0.79 to 1.07) | 0.86 (0.79 to 0.97) | 0.909 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | solve | 49.21 (43.57 to 52.32) | 44.58 (43.13 to 48.59) | 0.906 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | solver_runtime | 43.71 (38.17 to 47.00) | 39.66 (38.31 to 42.32) | 0.907 | 5 / 5 | within noise |
| nplcc_500_min_set_boundary | peak_mib | 6943 (6943 to 6943) | 6906 (6906 to 6907) | 0.995 | 5 / 5 | less |
