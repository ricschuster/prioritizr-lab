# Spot check reproduction scripts

Scripts behind `../../06_spot_check.md`, one per checked finding. Each was
written from scratch by an agent that did not see the original review
files or scripts. They need prioritizr installed from commit `e128ed9f`
(version 9.0.1.2) and do not change prioritizr.

Run from this folder with `R_LIBS=<lib> Rscript <file>`, where `<lib>`
holds prioritizr installed from a `git archive` of `e128ed9f`. `T3.R`
reads the sibling clone `../prioritizr` and needs no solver.

| script | finding | solver | run time |
| --- | --- | --- | --- |
| `K1.R` | K1 phylogenetic tip order | highs | seconds |
| `M4.R` | M4 Cohon calibration changes the penalty | highs | a few minutes |
| `K2.R` | K2 zero penalty in one zone | highs | seconds |
| `P4.R` | P4 Gurobi hierarchical `rel_tol` order | highs, gurobi | about 1 min |
| `K8.R` | K8 `NA` cap in `spec_interp_absolute_targets()` | none | seconds |
| `K13.R` | K13 line planning units and `NA` cells | none | seconds |
| `P5.R` | P5 hierarchical tolerance with negative objectives | highs | seconds |
| `P13.R` | P13 `feature_units` recycling with zones | none | seconds |
| `P11.R` | P11 multi-objective solve without an approach | default (any) | seconds |
| `T3.R` | T3 test oracles | none | seconds |
| `T5.R` | T5 Cohon test tolerances | default, cbc | about 1 min |
| `P15.R` | P15 dense per-zone matrix in `problem()` | none | a few minutes, about 1.5 GB RAM |
