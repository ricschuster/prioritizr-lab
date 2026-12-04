suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
# infeasible: budget too small to meet targets (min shortfall cannot be infeasible, so use cost constraint)
p <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.5) %>%
  add_binary_decisions() %>% add_cost_constraints(budget = 100, sense = "<=")
solvers <- list(
  highs = function(x, ...) add_highs_solver(x, verbose = FALSE, ...),
  gurobi = function(x, ...) add_gurobi_solver(x, verbose = FALSE, ...),
  cbc = function(x, ...) add_cbc_solver(x, verbose = FALSE, ...),
  rsymphony = function(x, ...) add_rsymphony_solver(x, verbose = FALSE, ...),
  lpsymphony = function(x, ...) add_lpsymphony_solver(x, verbose = FALSE, ...),
  cplex = function(x, ...) add_cplex_solver(x, verbose = FALSE, ...))
show <- function(label, r) {
  if (inherits(r, "try-error")) cat(sprintf("%-28s ERROR: %s\n", label, strsplit(conditionMessage(attr(r, "condition")), "\n")[[1]][1]))
  else cat(sprintf("%-28s objective %s, status %s, units %s\n", label, format(attr(r, "objective")),
                   attr(r, "status"), sum(values(r), na.rm = TRUE)))
}
for (sv in names(solvers)) {
  show(paste(sv, "infeasible"), try(solve(solvers[[sv]](p), force = TRUE), silent = TRUE))
}
