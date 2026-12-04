# Reproductions for 01_core_pipeline.md

Run each with `Rscript <file>` against prioritizr installed at commit
`e128ed9f` (for example `R CMD INSTALL -l <lib> ../prioritizr` from a clean
`git archive` of that commit, then `R_LIBS=<lib> Rscript <file>`). Unless a
script says otherwise it uses the highs solver. Scripts that compare
solvers need the solver packages they name (gurobi, rcbc, cplexAPI,
Rsymphony, lpsymphony, scip). Gurobi prints license lines to the console;
do not paste them into committed files.

| script | finding |
| --- | --- |
| `f_shuffle_xlist.R` | P1 (shuffle portfolio picks up a global `x_list`) |
| `f_time_limit.R` | P2 (time limit without a solution; `minset` or `maxn` as first argument, then solvers; cbc runs for minutes) |
| `f_infeasible.R` | P2 control: infeasible problems are reported consistently |
| `f_objbound.R` | P3 (`objbound` attribute equals `gap`; needs gurobi) |
| `f_hier_gurobi_reltol.R` | P4 (gurobi hierarchical tolerance with a non-default priority) |
| `f_hier_negative.R` | P5 (hierarchical tolerance with a negative objective) |
| `f_pool_gap.R` | P6 (gurobi pool gaps and statuses; needs gurobi) |
| `f_highs_small.R` | P7 (highs drops coefficients below 1e-6; solvers as arguments) |
| `f_scip_max.R` | P8 (scip objective sign for maximization; needs scip) |
| `f_format.R` | P9 (existing `solution_1` column) and P10 (numeric planning units with `NA` cost in importance scores) |
| `f_no_approach.R` | P11 (multi-objective problem without an approach) |
| `f_shuffle_parallel.R` | P12 (parallel shuffle portfolio and an empty last row) |
| `f_feature_units.R` | P13 (`feature_units` with `zones()`) |
| `f_symphony_clamp.R` | P14 (mechanism of the SYMPHONY binary clamp, plain R) |
| `f_perf_problem_df.R` | P15 (timing of `problem()` with feature columns) |
| `f_perf_solve_stages.R` | P16 (time spent in each R stage of `solve()`, no solver run; needs gurobi, rcbc, cplexAPI) |
| `f_status_strings.R` | P17 (status strings and gaps across solvers) |
| `f_zones.R` | checked: zone ordering, `NA` costs and output formats |
| `f_compressed.R` | checked: forcing the compressed formulation |
| `f_start.R` | checked: start solutions with auxiliary variables |
| `f_cuts_proportion.R` | checked: cuts portfolio with proportion decisions |
