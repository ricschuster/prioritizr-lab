# Reproductions for 03_components.md

Run each with `R_LIBS=<lib> Rscript <file>` from this folder, where `<lib>`
holds prioritizr installed from a clean `git archive` of commit `e128ed9f`
(for example `R CMD INSTALL -l <lib> ../prioritizr`). Every script sources
`env.R`, which only loads prioritizr, terra and sf. Scripts that solve use
the highs solver with `gap = 0`. `k_phylo_order.R` also needs ape.

| script | finding |
| --- | --- |
| `k_phylo_order.R` | K1 (phylogenetic objectives use the inverse tip permutation) |
| `k_penalty_zero_zone.R` | K2 (a zero penalty in one zone switches off linear and cost penalties in every zone; compile only) |
| `k_locked.R` | K3 (manual locked status values outside the decision bounds; also the presolve message for semicontinuous plus locked in) |
| `k_adjacency_zones.R` | K4 (multi-layer `adjacency_matrix()` drops planning units), K6 (`boundary_matrix()` on a one-row raster), K7 part (contiguity with an empty zone) |
| `k_boundary.R` | K5 (raster `boundary_matrix()` swaps edge lengths for non-square cells); checked: polygon corners, partial edges, holes, multipolygons, overlaps |
| `k_contiguity_empty.R` | K7 (contiguity constraints force at least one selected unit) |
| `k_targets.R` | K8, K9, K10, K11, K12, K16 (`spec_*` target methods) |
| `k_rij.R` | K13 (line planning units and `NA` cells), K14 (`memory` argument of `rij_matrix()`) |
| `k_linear_constraints.R` | K15 (linear constraint pre-check rejects a feasible problem) |
| `k_any_nonzero.R` | K17 (handed over from area 1: zero-value checks in `problem()`) |
| `k_target_misc.R` | K16 (method name error without the package attached; relative target above 1) |
| `k_connectivity.R` | checked: `connectivity_matrix()` methods against an independent calculation |
