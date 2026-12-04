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
