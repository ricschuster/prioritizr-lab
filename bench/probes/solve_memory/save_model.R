# Saves the CBC inputs prioritizr builds (add_cbc_solver() calculate()) for the
# NPLCC 500 m min set and boundary scenarios. Run from the repo root.
# Usage: PROBE_OUT=<dir> Rscript bench/probes/solve_memory/save_model.R
.libPaths(c("bench/lib/e128ed9f", .libPaths()))
suppressPackageStartupMessages(library(prioritizr))
pu <- readRDS("bench/data/nplcc/pu_500.rds"); names(pu)[names(pu) == "pu"] <- "id"
bd <- readRDS("bench/data/nplcc/bd_500.rds")
p <- problem(pu, setdiff(names(pu), c("id", "cost")), cost_column = "cost") %>%
  add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions() %>% add_cbc_solver(gap = 0.05, verbose = FALSE)
for (s in c("min_set", "boundary")) {
  if (s == "boundary") p <- add_boundary_penalties(p, 1e-3, data = bd)
  p$solver$calculate(compile(p))
  m <- p$solver$get_internal("model"); m$p <- p$solver$get_internal("parameters")
  saveRDS(m, file.path(Sys.getenv("PROBE_OUT", tempdir()), sprintf("model_%s.rds", s)), compress = FALSE)
  str(m$p)
}
