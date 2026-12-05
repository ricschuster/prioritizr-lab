# Bench run: 80dd82a3 against e128ed9f, level 1

Verdict: **PASS**

- Baseline: `e128ed9f0019abfac9187a65116a06870fd11f89` (e128ed9f)
- Candidate: `80dd82a32434b98077329f8e44a4d55d2c2f4787` (80dd82a3)
- Date: 2026-12-05 03:10:33 MST; machine: AMD Ryzen 7 PRO 5850U with Radeon Graphics, 16 cores, 15 GiB RAM; R version 4.6.1 (2026-06-24)
- Timing repeats per version: 0 (alternating baseline and candidate)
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
| bf_min_set | cbc | identical | match | match | same; candidate on baseline problem: ok (4 rows, objective) | - | pass |
| bf_min_set | highs | identical | match | match | same; candidate on baseline problem: ok (4 rows, objective) | - | pass |
| bf_min_set | gurobi | identical | match | match | same; candidate on baseline problem: ok (4 rows, objective) | - | pass |
| bf_min_set_locked | cbc | identical | match | match | same; candidate on baseline problem: ok (4 rows, objective) | - | pass |
| bf_min_set_locked | highs | identical | match | match | same; candidate on baseline problem: ok (4 rows, objective) | - | pass |
| bf_min_set_locked | gurobi | identical | match | match | same; candidate on baseline problem: ok (4 rows, objective) | - | pass |
| bf_min_set_boundary | cbc | identical | match | match | same; candidate on baseline problem: ok (4 rows) | - | pass |
| bf_min_set_boundary | highs | identical | match | match | same; candidate on baseline problem: ok (4 rows) | - | pass |
| bf_min_set_boundary | gurobi | identical | match | match | same; candidate on baseline problem: ok (4 rows) | - | pass |
| bf_max_utility | cbc | identical | match | match | same; candidate on baseline problem: ok (1 rows) | - | pass |
| bf_max_utility | highs | identical | match | match | same; candidate on baseline problem: ok (1 rows) | - | pass |
| bf_max_utility | gurobi | identical | match | match | same; candidate on baseline problem: ok (1 rows) | - | pass |
| bf_min_shortfall | cbc | identical | match | match | same; candidate on baseline problem: ok (1 rows) | - | pass |
| bf_min_shortfall | highs | identical | match | match | same; candidate on baseline problem: ok (1 rows) | - | pass |
| bf_min_shortfall | gurobi | identical | match | match | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_min_set_raster | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_min_set_raster | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_min_set_raster | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_min_set_locked | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_min_set_locked | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_min_set_locked | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_min_set_boundary_raster | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows) | match | pass |
| sim_min_set_boundary_raster | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows) | match | pass |
| sim_min_set_boundary_raster | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows) | match | pass |
| sim_min_set_boundary_sf | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows) | - | pass |
| sim_min_set_boundary_sf | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows) | - | pass |
| sim_min_set_boundary_sf | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows) | - | pass |
| sim_min_shortfall | cbc | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_min_shortfall | highs | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_min_shortfall | gurobi | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_max_utility | cbc | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_max_utility | highs | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_max_utility | gurobi | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_proportion | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_proportion | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_proportion | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_semicontinuous | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_semicontinuous | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_semicontinuous | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_connectivity | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows) | match | pass |
| sim_connectivity | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows) | match | pass |
| sim_connectivity | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows) | match | pass |
| sim_zones_small | cbc | identical | match | - | same; candidate on baseline problem: ok (61 rows, objective) | - | pass |
| sim_zones_small | highs | identical | match | - | same; candidate on baseline problem: ok (61 rows, objective) | - | pass |
| sim_zones_small | gurobi | identical | match | - | same; candidate on baseline problem: ok (61 rows, objective) | - | pass |
| sim_zones_small_connectivity_array | cbc | identical | match | - | same; candidate on baseline problem: ok (61 rows) | - | pass |
| sim_zones_small_connectivity_array | highs | identical | match | - | same; candidate on baseline problem: ok (61 rows) | - | pass |
| sim_zones_small_connectivity_array | gurobi | identical | match | - | same; candidate on baseline problem: ok (61 rows) | - | pass |
| sim_phylo_div | cbc | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_phylo_div | highs | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_phylo_div | gurobi | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_phylo_caterpillar | cbc | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_phylo_caterpillar | highs | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_phylo_caterpillar | gurobi | identical | match | - | same; candidate on baseline problem: ok (1 rows) | - | pass |
| sim_portfolio_cuts | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_portfolio_cuts | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_portfolio_cuts | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_portfolio_shuffle | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_portfolio_shuffle | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_portfolio_shuffle | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_portfolio_gap | gurobi | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | - | pass |
| sim_importance_replacement | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | match | pass |
| sim_importance_replacement | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | match | pass |
| sim_importance_rare_richness | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | match | pass |
| sim_importance_rare_richness | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | match | pass |
| sim_importance_rank | cbc | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | match | pass |
| sim_importance_rank | highs | identical | match | - | same; candidate on baseline problem: ok (5 rows, objective) | match | pass |
| sim_multi_wtd_sum | cbc | identical | match | - | same; candidate on baseline problem: ok (2 rows) | - | pass |
| sim_multi_wtd_sum | highs | identical | match | - | same; candidate on baseline problem: ok (2 rows) | - | pass |
| sim_multi_wtd_sum | gurobi | identical | match | - | same; candidate on baseline problem: ok (2 rows) | - | pass |
| sim_multi_hier | cbc | identical | match | - | same; candidate on baseline problem: ok (2 rows) | - | pass |
| sim_multi_hier | highs | identical | match | - | same; candidate on baseline problem: ok (2 rows) | - | pass |
| sim_multi_hier | gurobi | identical | match | - | same; candidate on baseline problem: ok (2 rows) | - | pass |
