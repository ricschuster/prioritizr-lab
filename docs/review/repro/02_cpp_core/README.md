# Reproductions for 02_cpp_core.md

Run each with `Rscript <file>` against prioritizr installed at commit
`e128ed9f` (for example `R CMD INSTALL -l <lib> ../prioritizr` from a clean
`git archive` of that commit, then `.libPaths(<lib>)`). All use the highs
solver.

| script | finding |
| --- | --- |
| `f_append.R` | C1 mechanism (direct append and remove calls) |
| `f_hier.R`, `f_hier_control.R` | C1 at user level (hierarchical approach) |
| `f_expanded.R` | C2 (expanded formulation, min shortfall) |
| `f_cuts.R` | C3 (cuts portfolio vs canonical no-good cut) |
| `f_cost.R` | C6 (cost constraints with negative costs) |
| `f_knap.R` | C7 (knapsack boundary with a negative penalty) |
| `f_nbr.R` | C8 (neighbor constraints, clamp and locked-in units) |
| `f_contig.R` | C9 control: a disconnected cycle is rejected |
| `f_contig2.R` | C9 (L-shaped optimum excluded) |
| `f_ferrier.R` | Ferrier score check (no bug found) |
| `f_ntargets_sense.R` | C10 (max n targets met with `=` and `<=` targets) |
| `f_asym_diag.R` | C11 (asymmetric connectivity diagonal vs documented formula) |
| `f_ferrier_sd.R` | C12 (Ferrier score standard deviation) |
| `f_minpen_dummy.R` | C13 (min penalties dummy constraint on a target row) |
| `f_conn_perf.R` | C14 (timing of `rcpp_connectivity()`) |
| `f_branch_perf.R` | C15 (timing of `rcpp_branch_matrix()`, needs ape) |
