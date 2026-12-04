# Reproductions for 04_outputs_multi.md

Run each with `R_LIBS=<lib> Rscript <file>` from this folder, where `<lib>`
holds prioritizr installed from a clean `git archive` of commit `e128ed9f`
(for example `R CMD INSTALL -l <lib> ../prioritizr`). Every script sources
`env.R`, which only loads prioritizr, terra and sf. Scripts that solve use
the highs solver with `gap = 0` unless they say otherwise
(`m_objective_side_effects.R` also uses cbc). `m_marxan_import.R` needs
vroom; `m_eval_checks.R` needs exactextractr.

| script | finding |
| --- | --- |
| `m_ref_point_minimax.R` | M1 (reference point minimax stage has no effect) |
| `m_boundary_cache.R` | M2 (boundary penalty and boundary summary share a cache key; takes a few minutes) |
| `m_target_coverage.R` | M3 (unmet `=` targets reported as met), M9 (`call = call`) |
| `m_cohon_side_effect.R` | M4 (Cohon calibration sets the user's penalty to 1) |
| `m_objective_side_effects.R` | M5 (`eval_objective_summary()` changes solver settings of the user's objects) |
| `m_ref_point_args.R` | M6 (reference point argument combinations that fail) |
| `m_marxan_import.R` | M7 (`target` column), M12 (duplicated `puvspr` rows); checked: `puvspr` order |
| `m_marxan_bound.R` | M8 (one shared edge; column order); checked: Marxan boundary semantics |
| `m_error_call.R` | M9 (Ferrier error path) |
| `m_weights_matrix.R` | M10 (duplicate weight rows; all-zero weights) |
| `m_perf_rwr.R` | M11 (rarity weighted richness timing and memory) |
| `m_multi_summaries.R` | M15 (`eval_boundary_summary()` on a multi problem); checked: other summaries |
| `m_eval_checks.R` | checked: summaries against independent calculations; shows M2 and the M13 asymmetric connectivity wording |
| `m_importance_checks.R` | checked: replacement cost and rarity weighted richness by brute force; the 0.505 hand-over |
