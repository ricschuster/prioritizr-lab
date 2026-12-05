# Bench run: e128ed9f against e128ed9f, level 2

Verdict: **PASS**

- Baseline: `e128ed9f0019abfac9187a65116a06870fd11f89` (e128ed9f)
- Candidate: `e128ed9f0019abfac9187a65116a06870fd11f89` (e128ed9f)
- Date: 2026-12-04 20:42:05 MST; machine: AMD Ryzen 7 PRO 5850U with Radeon Graphics, 16 cores, 15 GiB RAM; R version 4.6.1 (2026-06-24)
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
| wa_min_set | cbc | identical | match | - | same; candidate on baseline problem: ok (396 rows, objective) | - | pass |
| wa_min_set_locked | cbc | identical | match | - | same; candidate on baseline problem: ok (396 rows, objective) | - | pass |
| wa_min_set_boundary | cbc | identical | match | - | same; candidate on baseline problem: ok (396 rows) | - | pass |
| wa_min_shortfall | cbc | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| wa_max_utility | cbc | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| wa_rij_memory_true | cbc | identical | match | - | same; candidate on baseline problem: ok (396 rows, objective) | - | pass |
| wa_rij_memory_false | cbc | identical | match | - | same; candidate on baseline problem: ok (396 rows, objective) | - | pass |
| wa_importance_rare_richness | cbc | identical | match | - | same; candidate on baseline problem: ok (396 rows, objective) | match | pass |
| tas_min_set_sf_raster | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows, objective) | - | pass |
| tas_min_set_sf_columns | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows, objective) | - | pass |
| tas_min_set_df_columns | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows, objective) | - | pass |
| tas_min_set_locked | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows, objective) | - | pass |
| tas_min_set_boundary | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows) | - | pass |
| tas_connectivity | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows) | - | pass |
| tas_min_shortfall | cbc | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| tas_portfolio_cuts | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows, objective) | - | pass |
| tas_importance_replacement | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows, objective) | match | pass |
| tas_importance_rank | cbc | identical | match | - | same; candidate on baseline problem: ok (33 rows, objective) | match | pass |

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
| wa_min_set | load | 0.26 (0.26 to 0.29) | 0.27 (0.26 to 0.35) | 1.019 | 5 / 5 | reported only |
| wa_min_set | build | 2.98 (2.76 to 3.04) | 2.86 (2.78 to 3.16) | 0.959 | 5 / 5 | within noise |
| wa_min_set | compile | 0.41 (0.40 to 0.46) | 0.41 (0.39 to 0.43) | 0.995 | 5 / 5 | within noise |
| wa_min_set | solve | 45.52 (45.12 to 46.66) | 45.83 (44.95 to 46.14) | 1.007 | 5 / 5 | within noise |
| wa_min_set | solver_runtime | 44.05 (43.72 to 45.25) | 44.42 (43.51 to 44.75) | 1.008 | 5 / 5 | within noise |
| wa_min_set | peak_mib | 1726 (1726 to 1730) | 1726 (1726 to 1727) | 1.000 | 5 / 5 | within noise |
| wa_min_set_locked | load | 0.27 (0.27 to 0.29) | 0.26 (0.26 to 0.43) | 0.974 | 5 / 5 | reported only |
| wa_min_set_locked | build | 3.60 (3.51 to 3.61) | 3.67 (3.62 to 3.73) | 1.019 | 5 / 5 | slower |
| wa_min_set_locked | compile | 0.36 (0.35 to 0.36) | 0.36 (0.35 to 0.39) | 1.017 | 5 / 5 | within noise |
| wa_min_set_locked | solve | 22.27 (22.15 to 22.56) | 22.56 (21.99 to 22.76) | 1.013 | 5 / 5 | within noise |
| wa_min_set_locked | solver_runtime | 20.88 (20.72 to 21.05) | 21.15 (20.57 to 21.30) | 1.013 | 5 / 5 | within noise |
| wa_min_set_locked | peak_mib | 1855 (1850 to 1856) | 1851 (1850 to 1856) | 0.998 | 5 / 5 | within noise |
| wa_min_set_boundary | load | 0.27 (0.26 to 0.32) | 0.27 (0.26 to 0.28) | 1.011 | 5 / 5 | reported only |
| wa_min_set_boundary | build | 2.86 (2.83 to 2.99) | 2.80 (2.78 to 3.00) | 0.978 | 5 / 5 | within noise |
| wa_min_set_boundary | compile | 0.46 (0.45 to 0.51) | 0.50 (0.46 to 0.50) | 1.085 | 5 / 5 | within noise |
| wa_min_set_boundary | solve | 74.63 (74.48 to 82.73) | 75.68 (74.53 to 76.72) | 1.014 | 5 / 5 | within noise |
| wa_min_set_boundary | solver_runtime | 72.71 (72.62 to 80.75) | 73.69 (72.59 to 74.84) | 1.014 | 5 / 5 | within noise |
| wa_min_set_boundary | peak_mib | 2397 (2397 to 2400) | 2398 (2397 to 2398) | 1.000 | 5 / 5 | within noise |
| wa_min_shortfall | load | 0.27 (0.26 to 0.27) | 0.27 (0.26 to 0.34) | 1.008 | 5 / 5 | reported only |
| wa_min_shortfall | build | 2.82 (2.81 to 2.83) | 2.85 (2.79 to 3.09) | 1.011 | 5 / 5 | within noise |
| wa_min_shortfall | compile | 0.38 (0.38 to 0.40) | 0.38 (0.38 to 0.44) | 0.997 | 5 / 5 | within noise |
| wa_min_shortfall | solve | 35.60 (35.27 to 36.40) | 35.93 (35.64 to 36.69) | 1.009 | 5 / 5 | within noise |
| wa_min_shortfall | solver_runtime | 34.15 (33.82 to 34.97) | 34.48 (34.20 to 35.16) | 1.010 | 5 / 5 | within noise |
| wa_min_shortfall | peak_mib | 1709 (1709 to 1709) | 1709 (1709 to 1709) | 1.000 | 5 / 5 | within noise |
| wa_max_utility | load | 0.27 (0.26 to 0.30) | 0.28 (0.26 to 0.30) | 1.030 | 5 / 5 | reported only |
| wa_max_utility | build | 3.00 (2.82 to 3.25) | 2.91 (2.83 to 3.03) | 0.968 | 5 / 5 | within noise |
| wa_max_utility | compile | 0.18 (0.17 to 0.18) | 0.17 (0.17 to 0.19) | 0.955 | 5 / 5 | within noise |
| wa_max_utility | solve | 2.82 (2.65 to 3.15) | 2.74 (2.65 to 3.15) | 0.970 | 5 / 5 | within noise |
| wa_max_utility | solver_runtime | 1.18 (1.07 to 1.36) | 1.16 (1.06 to 1.31) | 0.981 | 5 / 5 | within noise |
| wa_max_utility | peak_mib | 968 (968 to 970) | 968 (968 to 968) | 1.000 | 5 / 5 | within noise |
| wa_rij_memory_true | load | 0.27 (0.26 to 0.29) | 0.27 (0.26 to 0.28) | 0.993 | 5 / 5 | reported only |
| wa_rij_memory_true | build | 2.34 (2.32 to 2.39) | 2.32 (2.31 to 2.40) | 0.991 | 5 / 5 | within noise |
| wa_rij_memory_true | compile | 0.36 (0.36 to 0.41) | 0.36 (0.36 to 0.37) | 0.994 | 5 / 5 | within noise |
| wa_rij_memory_true | solve | 44.53 (43.79 to 45.04) | 44.44 (44.24 to 44.64) | 0.998 | 5 / 5 | within noise |
| wa_rij_memory_true | solver_runtime | 43.19 (42.49 to 43.72) | 43.14 (42.94 to 43.28) | 0.999 | 5 / 5 | within noise |
| wa_rij_memory_true | peak_mib | 1729 (1729 to 1729) | 1729 (1729 to 1729) | 1.000 | 5 / 5 | within noise |
| wa_rij_memory_false | load | 0.27 (0.26 to 0.32) | 0.27 (0.26 to 0.29) | 0.978 | 5 / 5 | reported only |
| wa_rij_memory_false | build | 2.33 (2.32 to 3.11) | 2.34 (2.33 to 2.49) | 1.004 | 5 / 5 | within noise |
| wa_rij_memory_false | compile | 0.36 (0.35 to 0.46) | 0.36 (0.36 to 0.37) | 1.011 | 5 / 5 | within noise |
| wa_rij_memory_false | solve | 44.64 (44.54 to 45.20) | 44.59 (44.13 to 45.32) | 0.999 | 5 / 5 | within noise |
| wa_rij_memory_false | solver_runtime | 43.34 (43.24 to 43.84) | 43.20 (42.84 to 43.79) | 0.997 | 5 / 5 | within noise |
| wa_rij_memory_false | peak_mib | 1737 (1736 to 1737) | 1737 (1737 to 1737) | 1.000 | 5 / 5 | within noise |
| tas_min_set_sf_raster | load | 0.74 (0.73 to 0.80) | 0.74 (0.73 to 0.75) | 0.999 | 5 / 5 | reported only |
| tas_min_set_sf_raster | build | 2.81 (2.76 to 2.84) | 2.75 (2.74 to 2.82) | 0.979 | 5 / 5 | within noise |
| tas_min_set_sf_raster | compile | 0.03 (0.03 to 0.03) | 0.03 (0.03 to 0.03) | 0.968 | 5 / 5 | within noise |
| tas_min_set_sf_raster | solve | 0.97 (0.96 to 0.99) | 0.97 (0.96 to 0.98) | 0.998 | 5 / 5 | within noise |
| tas_min_set_sf_raster | solver_runtime | 0.29 (0.28 to 0.31) | 0.29 (0.29 to 0.30) | 0.990 | 5 / 5 | within noise |
| tas_min_set_sf_raster | peak_mib | 780 (780 to 780) | 780 (780 to 781) | 1.000 | 5 / 5 | within noise |
| tas_min_set_sf_columns | load | 0.74 (0.74 to 0.74) | 0.74 (0.73 to 0.76) | 1.000 | 5 / 5 | reported only |
| tas_min_set_sf_columns | build | 0.28 (0.27 to 0.29) | 0.28 (0.27 to 0.29) | 1.000 | 5 / 5 | within noise |
| tas_min_set_sf_columns | compile | 0.03 (0.03 to 0.03) | 0.03 (0.03 to 0.03) | 1.000 | 5 / 5 | within noise |
| tas_min_set_sf_columns | solve | 0.72 (0.72 to 0.74) | 0.72 (0.71 to 0.74) | 1.000 | 5 / 5 | within noise |
| tas_min_set_sf_columns | solver_runtime | 0.29 (0.29 to 0.30) | 0.29 (0.29 to 0.29) | 0.986 | 5 / 5 | within noise |
| tas_min_set_sf_columns | peak_mib | 545 (545 to 546) | 545 (545 to 545) | 1.000 | 5 / 5 | within noise |
| tas_min_set_df_columns | load | 0.76 (0.73 to 0.81) | 0.74 (0.74 to 0.75) | 0.980 | 5 / 5 | reported only |
| tas_min_set_df_columns | build | 0.27 (0.26 to 0.29) | 0.27 (0.26 to 0.27) | 0.985 | 5 / 5 | within noise |
| tas_min_set_df_columns | compile | 0.03 (0.03 to 0.03) | 0.03 (0.03 to 0.03) | 1.000 | 5 / 5 | within noise |
| tas_min_set_df_columns | solve | 0.73 (0.72 to 0.76) | 0.72 (0.71 to 0.73) | 0.989 | 5 / 5 | within noise |
| tas_min_set_df_columns | solver_runtime | 0.30 (0.29 to 0.32) | 0.29 (0.29 to 0.29) | 0.980 | 5 / 5 | within noise |
| tas_min_set_df_columns | peak_mib | 545 (545 to 546) | 545 (545 to 546) | 1.000 | 5 / 5 | within noise |
| tas_min_set_locked | load | 0.75 (0.73 to 0.78) | 0.75 (0.74 to 0.76) | 0.996 | 5 / 5 | reported only |
| tas_min_set_locked | build | 0.30 (0.29 to 0.31) | 0.29 (0.29 to 0.30) | 0.970 | 5 / 5 | within noise |
| tas_min_set_locked | compile | 0.03 (0.03 to 0.04) | 0.03 (0.03 to 0.04) | 1.030 | 5 / 5 | within noise |
| tas_min_set_locked | solve | 0.46 (0.46 to 0.48) | 0.46 (0.46 to 0.47) | 0.998 | 5 / 5 | within noise |
| tas_min_set_locked | solver_runtime | 0.01 (0.01 to 0.02) | 0.01 (0.01 to 0.01) | 1.071 | 5 / 5 | within noise |
| tas_min_set_locked | peak_mib | 540 (540 to 540) | 540 (540 to 540) | 1.000 | 5 / 5 | within noise |
| tas_min_set_boundary | load | 0.74 (0.73 to 0.75) | 0.76 (0.74 to 0.79) | 1.034 | 5 / 5 | reported only |
| tas_min_set_boundary | build | 0.28 (0.28 to 0.31) | 0.29 (0.28 to 0.32) | 1.029 | 5 / 5 | within noise |
| tas_min_set_boundary | compile | 0.18 (0.17 to 0.19) | 0.19 (0.17 to 0.19) | 1.051 | 5 / 5 | within noise |
| tas_min_set_boundary | solve | 1.90 (1.88 to 1.98) | 1.91 (1.88 to 1.95) | 1.003 | 5 / 5 | within noise |
| tas_min_set_boundary | solver_runtime | 1.31 (1.30 to 1.37) | 1.31 (1.30 to 1.35) | 0.993 | 5 / 5 | within noise |
| tas_min_set_boundary | peak_mib | 587 (586 to 587) | 586 (586 to 587) | 1.000 | 5 / 5 | within noise |
| tas_connectivity | load | 0.74 (0.73 to 0.77) | 0.76 (0.75 to 0.78) | 1.022 | 5 / 5 | reported only |
| tas_connectivity | build | 0.43 (0.42 to 0.46) | 0.43 (0.42 to 0.52) | 0.993 | 5 / 5 | within noise |
| tas_connectivity | compile | 0.04 (0.04 to 0.04) | 0.04 (0.04 to 0.05) | 1.000 | 5 / 5 | within noise |
| tas_connectivity | solve | 2.12 (2.11 to 2.17) | 2.11 (2.10 to 2.21) | 0.997 | 5 / 5 | within noise |
| tas_connectivity | solver_runtime | 1.66 (1.65 to 1.71) | 1.65 (1.65 to 1.73) | 0.994 | 5 / 5 | within noise |
| tas_connectivity | peak_mib | 587 (587 to 588) | 587 (587 to 588) | 1.000 | 5 / 5 | within noise |
| tas_portfolio_cuts | load | 0.74 (0.74 to 0.82) | 0.74 (0.73 to 0.79) | 0.999 | 5 / 5 | reported only |
| tas_portfolio_cuts | build | 0.29 (0.27 to 0.81) | 0.28 (0.28 to 0.29) | 0.969 | 5 / 5 | within noise |
| tas_portfolio_cuts | compile | 0.03 (0.03 to 0.03) | 0.03 (0.03 to 0.03) | 0.968 | 5 / 5 | within noise |
| tas_portfolio_cuts | solve | 71.66 (70.99 to 74.70) | 71.89 (71.32 to 72.24) | 1.003 | 5 / 5 | within noise |
| tas_portfolio_cuts | solver_runtime | 69.69 (69.05 to 72.72) | 69.84 (69.39 to 70.30) | 1.002 | 5 / 5 | within noise |
| tas_portfolio_cuts | peak_mib | 681 (680 to 681) | 681 (681 to 681) | 1.000 | 5 / 5 | within noise |
