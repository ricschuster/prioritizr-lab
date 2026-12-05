# Bench run: 80dd82a3 against e128ed9f, level 2

Verdict: **PASS**

- Baseline: `e128ed9f0019abfac9187a65116a06870fd11f89` (e128ed9f)
- Candidate: `80dd82a32434b98077329f8e44a4d55d2c2f4787` (80dd82a3)
- Date: 2026-12-05 03:12:41 MST; machine: AMD Ryzen 7 PRO 5850U with Radeon Graphics, 16 cores, 15 GiB RAM; R version 4.6.1 (2026-06-24)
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
| wa_min_set | load | 0.26 (0.26 to 0.36) | 0.26 (0.26 to 0.27) | 0.992 | 5 / 5 | reported only |
| wa_min_set | build | 2.81 (2.78 to 2.94) | 2.80 (2.76 to 3.11) | 0.996 | 5 / 5 | within noise |
| wa_min_set | compile | 0.38 (0.37 to 0.41) | 0.38 (0.38 to 0.40) | 0.997 | 5 / 5 | within noise |
| wa_min_set | solve | 44.43 (44.04 to 47.61) | 43.94 (43.75 to 44.52) | 0.989 | 5 / 5 | within noise |
| wa_min_set | solver_runtime | 42.95 (42.63 to 46.19) | 42.90 (42.74 to 43.44) | 0.999 | 5 / 5 | within noise |
| wa_min_set | peak_mib | 1726 (1726 to 1727) | 1785 (1784 to 1785) | 1.034 | 5 / 5 | more |
| wa_min_set_locked | load | 0.27 (0.26 to 0.37) | 0.26 (0.26 to 0.28) | 0.981 | 5 / 5 | reported only |
| wa_min_set_locked | build | 3.58 (3.48 to 3.66) | 3.58 (3.49 to 3.74) | 0.999 | 5 / 5 | within noise |
| wa_min_set_locked | compile | 0.35 (0.35 to 0.36) | 0.35 (0.35 to 0.38) | 1.003 | 5 / 5 | within noise |
| wa_min_set_locked | solve | 21.88 (21.80 to 22.40) | 21.64 (21.32 to 23.64) | 0.989 | 5 / 5 | within noise |
| wa_min_set_locked | solver_runtime | 20.49 (20.35 to 20.98) | 20.61 (20.30 to 22.53) | 1.006 | 5 / 5 | within noise |
| wa_min_set_locked | peak_mib | 1856 (1851 to 1860) | 1913 (1909 to 1914) | 1.031 | 5 / 5 | more |
| wa_min_set_boundary | load | 0.27 (0.26 to 0.35) | 0.26 (0.25 to 0.28) | 0.967 | 5 / 5 | reported only |
| wa_min_set_boundary | build | 2.85 (2.81 to 3.10) | 2.83 (2.80 to 2.87) | 0.994 | 5 / 5 | within noise |
| wa_min_set_boundary | compile | 0.45 (0.45 to 0.52) | 0.46 (0.45 to 0.48) | 1.015 | 5 / 5 | within noise |
| wa_min_set_boundary | solve | 74.93 (74.68 to 76.30) | 74.96 (74.21 to 76.21) | 1.000 | 5 / 5 | within noise |
| wa_min_set_boundary | solver_runtime | 73.03 (72.77 to 74.13) | 73.35 (72.69 to 74.53) | 1.004 | 5 / 5 | within noise |
| wa_min_set_boundary | peak_mib | 2398 (2396 to 2399) | 2466 (2466 to 2468) | 1.029 | 5 / 5 | more |
| wa_min_shortfall | load | 0.27 (0.26 to 0.29) | 0.27 (0.26 to 0.28) | 0.996 | 5 / 5 | reported only |
| wa_min_shortfall | build | 2.84 (2.82 to 3.06) | 2.83 (2.81 to 2.85) | 0.997 | 5 / 5 | within noise |
| wa_min_shortfall | compile | 0.38 (0.38 to 0.46) | 0.38 (0.37 to 0.40) | 1.000 | 5 / 5 | within noise |
| wa_min_shortfall | solve | 35.38 (35.34 to 36.23) | 35.23 (34.99 to 37.93) | 0.996 | 5 / 5 | within noise |
| wa_min_shortfall | solver_runtime | 33.95 (33.83 to 34.70) | 34.15 (33.92 to 36.85) | 1.006 | 5 / 5 | within noise |
| wa_min_shortfall | peak_mib | 1709 (1709 to 1709) | 1791 (1791 to 1792) | 1.048 | 5 / 5 | more |
| wa_max_utility | load | 0.27 (0.26 to 0.30) | 0.27 (0.26 to 0.27) | 1.000 | 5 / 5 | reported only |
| wa_max_utility | build | 2.86 (2.80 to 2.90) | 2.81 (2.80 to 2.83) | 0.982 | 5 / 5 | within noise |
| wa_max_utility | compile | 0.17 (0.17 to 0.17) | 0.17 (0.17 to 0.17) | 0.994 | 5 / 5 | within noise |
| wa_max_utility | solve | 2.70 (2.65 to 2.79) | 2.22 (2.20 to 2.32) | 0.822 | 5 / 5 | faster |
| wa_max_utility | solver_runtime | 1.12 (1.06 to 1.15) | 1.00 (0.99 to 1.09) | 0.900 | 5 / 5 | within noise |
| wa_max_utility | peak_mib | 968 (968 to 968) | 1015 (1014 to 1015) | 1.048 | 5 / 5 | more |
| wa_rij_memory_true | load | 0.27 (0.26 to 0.32) | 0.27 (0.26 to 0.31) | 0.989 | 5 / 5 | reported only |
| wa_rij_memory_true | build | 2.32 (2.30 to 2.35) | 2.32 (2.29 to 2.56) | 1.003 | 5 / 5 | within noise |
| wa_rij_memory_true | compile | 0.38 (0.37 to 0.41) | 0.38 (0.36 to 0.39) | 1.005 | 5 / 5 | within noise |
| wa_rij_memory_true | solve | 45.52 (45.23 to 45.93) | 44.62 (44.26 to 46.46) | 0.980 | 5 / 5 | within noise |
| wa_rij_memory_true | solver_runtime | 44.21 (43.89 to 44.63) | 43.66 (43.30 to 45.49) | 0.988 | 5 / 5 | within noise |
| wa_rij_memory_true | peak_mib | 1729 (1729 to 1729) | 1787 (1787 to 1788) | 1.034 | 5 / 5 | more |
| wa_rij_memory_false | load | 0.27 (0.26 to 0.30) | 0.26 (0.26 to 0.28) | 0.974 | 5 / 5 | reported only |
| wa_rij_memory_false | build | 2.35 (2.34 to 2.58) | 2.37 (2.34 to 2.49) | 1.009 | 5 / 5 | within noise |
| wa_rij_memory_false | compile | 0.38 (0.37 to 0.40) | 0.37 (0.36 to 0.38) | 0.969 | 5 / 5 | within noise |
| wa_rij_memory_false | solve | 45.66 (45.13 to 47.22) | 44.59 (44.32 to 45.47) | 0.977 | 5 / 5 | within noise |
| wa_rij_memory_false | solver_runtime | 44.33 (43.79 to 45.81) | 43.62 (43.38 to 44.53) | 0.984 | 5 / 5 | within noise |
| wa_rij_memory_false | peak_mib | 1737 (1737 to 1737) | 1795 (1795 to 1795) | 1.033 | 5 / 5 | more |
| tas_min_set_sf_raster | load | 0.75 (0.73 to 0.81) | 0.76 (0.73 to 0.79) | 1.012 | 5 / 5 | reported only |
| tas_min_set_sf_raster | build | 2.77 (2.76 to 2.79) | 2.84 (2.78 to 3.29) | 1.025 | 5 / 5 | within noise |
| tas_min_set_sf_raster | compile | 0.03 (0.03 to 0.03) | 0.03 (0.03 to 0.03) | 1.033 | 5 / 5 | within noise |
| tas_min_set_sf_raster | solve | 0.96 (0.96 to 0.97) | 0.35 (0.34 to 0.36) | 0.362 | 5 / 5 | faster |
| tas_min_set_sf_raster | solver_runtime | 0.29 (0.29 to 0.30) | 0.29 (0.29 to 0.30) | 1.003 | 5 / 5 | within noise |
| tas_min_set_sf_raster | peak_mib | 780 (780 to 780) | 781 (780 to 950) | 1.000 | 5 / 5 | more |
| tas_min_set_sf_columns | load | 0.73 (0.73 to 0.77) | 0.74 (0.73 to 0.75) | 1.005 | 5 / 5 | reported only |
| tas_min_set_sf_columns | build | 0.28 (0.27 to 0.28) | 0.27 (0.27 to 0.28) | 0.993 | 5 / 5 | within noise |
| tas_min_set_sf_columns | compile | 0.03 (0.03 to 0.03) | 0.03 (0.03 to 0.03) | 1.000 | 5 / 5 | within noise |
| tas_min_set_sf_columns | solve | 0.73 (0.72 to 0.74) | 0.35 (0.34 to 0.36) | 0.480 | 5 / 5 | faster |
| tas_min_set_sf_columns | solver_runtime | 0.29 (0.29 to 0.31) | 0.29 (0.29 to 0.30) | 0.990 | 5 / 5 | within noise |
| tas_min_set_sf_columns | peak_mib | 545 (545 to 546) | 549 (549 to 549) | 1.007 | 5 / 5 | more |
| tas_min_set_df_columns | load | 0.74 (0.73 to 0.75) | 0.74 (0.73 to 0.75) | 0.996 | 5 / 5 | reported only |
| tas_min_set_df_columns | build | 0.27 (0.26 to 0.27) | 0.27 (0.26 to 0.29) | 1.000 | 5 / 5 | within noise |
| tas_min_set_df_columns | compile | 0.03 (0.03 to 0.03) | 0.03 (0.03 to 0.04) | 1.000 | 5 / 5 | within noise |
| tas_min_set_df_columns | solve | 0.72 (0.72 to 0.73) | 0.34 (0.34 to 0.36) | 0.478 | 5 / 5 | faster |
| tas_min_set_df_columns | solver_runtime | 0.29 (0.29 to 0.30) | 0.29 (0.29 to 0.30) | 0.997 | 5 / 5 | within noise |
| tas_min_set_df_columns | peak_mib | 545 (545 to 546) | 549 (549 to 549) | 1.007 | 5 / 5 | more |
| tas_min_set_locked | load | 0.73 (0.73 to 0.74) | 0.74 (0.73 to 0.74) | 1.005 | 5 / 5 | reported only |
| tas_min_set_locked | build | 0.29 (0.29 to 0.29) | 0.29 (0.29 to 0.29) | 1.000 | 5 / 5 | within noise |
| tas_min_set_locked | compile | 0.03 (0.03 to 0.04) | 0.03 (0.03 to 0.03) | 1.032 | 5 / 5 | within noise |
| tas_min_set_locked | solve | 0.46 (0.45 to 0.46) | 0.08 (0.08 to 0.08) | 0.175 | 5 / 5 | faster |
| tas_min_set_locked | solver_runtime | 0.01 (0.01 to 0.02) | 0.01 (0.01 to 0.02) | 0.933 | 5 / 5 | within noise |
| tas_min_set_locked | peak_mib | 540 (540 to 541) | 541 (541 to 541) | 1.001 | 5 / 5 | more |
| tas_min_set_boundary | load | 0.74 (0.73 to 0.77) | 0.74 (0.73 to 0.77) | 1.008 | 5 / 5 | reported only |
| tas_min_set_boundary | build | 0.28 (0.28 to 0.32) | 0.29 (0.28 to 0.30) | 1.014 | 5 / 5 | within noise |
| tas_min_set_boundary | compile | 0.17 (0.17 to 0.19) | 0.18 (0.17 to 0.19) | 1.017 | 5 / 5 | within noise |
| tas_min_set_boundary | solve | 1.89 (1.88 to 1.93) | 1.53 (1.52 to 1.58) | 0.805 | 5 / 5 | faster |
| tas_min_set_boundary | solver_runtime | 1.31 (1.30 to 1.33) | 1.32 (1.30 to 1.38) | 1.009 | 5 / 5 | within noise |
| tas_min_set_boundary | peak_mib | 587 (586 to 587) | 632 (632 to 633) | 1.078 | 5 / 5 | more |
| tas_connectivity | load | 0.75 (0.74 to 0.76) | 0.76 (0.73 to 1.26) | 1.009 | 5 / 5 | reported only |
| tas_connectivity | build | 0.43 (0.43 to 0.44) | 0.43 (0.42 to 0.64) | 1.012 | 5 / 5 | within noise |
| tas_connectivity | compile | 0.04 (0.04 to 0.04) | 0.04 (0.04 to 0.07) | 0.976 | 5 / 5 | within noise |
| tas_connectivity | solve | 2.11 (2.10 to 2.17) | 1.80 (1.78 to 2.03) | 0.855 | 5 / 5 | faster |
| tas_connectivity | solver_runtime | 1.66 (1.65 to 1.71) | 1.73 (1.71 to 1.94) | 1.047 | 5 / 5 | within noise |
| tas_connectivity | peak_mib | 587 (587 to 588) | 612 (612 to 613) | 1.043 | 5 / 5 | more |
| tas_portfolio_cuts | load | 0.74 (0.73 to 0.87) | 0.75 (0.73 to 0.87) | 1.015 | 5 / 5 | reported only |
| tas_portfolio_cuts | build | 0.28 (0.27 to 0.33) | 0.28 (0.27 to 0.30) | 0.996 | 5 / 5 | within noise |
| tas_portfolio_cuts | compile | 0.03 (0.03 to 0.04) | 0.03 (0.03 to 0.03) | 0.968 | 5 / 5 | within noise |
| tas_portfolio_cuts | solve | 72.86 (71.37 to 74.69) | 70.66 (69.11 to 72.59) | 0.970 | 5 / 5 | within noise |
| tas_portfolio_cuts | solver_runtime | 70.92 (69.44 to 72.66) | 70.56 (69.00 to 72.49) | 0.995 | 5 / 5 | within noise |
| tas_portfolio_cuts | peak_mib | 681 (681 to 681) | 689 (689 to 689) | 1.012 | 5 / 5 | more |
