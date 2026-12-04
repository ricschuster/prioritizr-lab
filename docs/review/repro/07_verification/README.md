# Verification reproduction scripts

Scripts behind `../../07_verification.md`, one per checked finding. Each
was written from scratch by an agent that did not see the original review
files or scripts. They need prioritizr installed from commit `e128ed9f`
(version 9.0.1.2) and do not change prioritizr.

Run from this folder with `R_LIBS=<lib> Rscript <file>`, where `<lib>`
holds prioritizr installed from a `git archive` of `e128ed9f`. `C12.R`,
`T2.R`, `T7.R` and `T8.R` read the sibling clone `../prioritizr` (five
levels up from here). `M12.R` writes Marxan files to `tempdir()`.
Most scripts use the default solver (gurobi when installed).

| script | finding | solver | run time |
| --- | --- | --- | --- |
| `M2.R` | M2 boundary cache key | gurobi | about 75 s |
| `P2.R` | P2 time limit without incumbent | argument: `highs`, `cbc`, `rsym`, `lpsym`, `gurobi`; env `NPU`, `NF` | 15 to 30 s; cbc at 1,000,000 units about 5 min |
| `P7.R` | P7 highs 1e-6 rounding | highs, gurobi, cbc | seconds |
| `K5.R`, `K5_test.R` | K5 raster edge lengths; how the test hides it | none | seconds |
| `K4.R` | K4 multi-layer adjacency | default | seconds |
| `C9.R` | C9 contiguity against brute force | gurobi | about 40 s |
| `C11.R` | C11 asymmetric connectivity diagonal | highs | seconds |
| `M7.R` | M7 Marxan `target` column | highs | seconds |
| `C3.R` | C3 cuts portfolio cut | highs, gurobi, cbc | about 12 s |
| `M1.R` | M1 reference point minimax | gurobi, highs, cbc | about 15 s |
| `C12.R` | C12 Ferrier standard deviation | highs | seconds |
| `P1.R` | P1 global `x_list` | highs | about 30 s |
| `M8.R`, `M8_lead.R` | M8 triplet data frames; `eval_boundary_summary()` with a `data.frame` | none | seconds (M8.R ends with a deliberate error) |
| `M12.R` | M12 Marxan import gaps | none | seconds |
| `K3.R` | K3 locked and bounded values | several | about 15 s |
| `C10.R` | C10 non-`>=` targets in budget-limited objectives | highs | seconds |
| `M3.R` | M3 `=` targets in the coverage summary | none | seconds |
| `M13.R` | M13 documentation items | default | seconds |
| `K9.R`, `K10.R`, `K11.R`, `K12.R` | target method checks | none | seconds |
| `K16.R` | K16 target error paths (starts a subprocess) | highs, gurobi | about 10 s |
| `K18.R`, `K18_lead.R` | K18 maintainability items; K8 rediscovered | none | seconds |
| `K7.R` | K7 contiguity in every zone | gurobi | about 16 s |
| `C8.R` | C8 `clamp` with locked-in units | highs | seconds |
| `T2.R`, `T7.R`, `T8.R` | test suite parsing | none | seconds |
| `T6.R` | T6 parallel skip under `devtools::test()`; argument: path to a scratch copy of the source (not the clone), run with an older installed prioritizr in the default library | default | about 1 min |
| `T10.R`, `T10_build.log` | T10 `add_scip_solver()` without scip; log of the `R CMD build` run on a `git archive` copy | none | seconds; the build 5 min |
