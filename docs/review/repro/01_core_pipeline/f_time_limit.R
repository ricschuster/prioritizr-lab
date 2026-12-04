suppressMessages({library(prioritizr); library(terra)})
# A problem that no solver finishes in 1 second: 40,000 cells, 60 features,
# boundary penalties. Usage:
#   Rscript f_time_limit.R minset [solver ...]   (min set objective)
#   Rscript f_time_limit.R maxn [solver ...]     (max n targets met, 5% budget)
# Solvers: highs gurobi cbc rsymphony lpsymphony cplex (default: all).
# Note: cbc ignores the 1 s limit here and runs for many minutes.
args <- commandArgs(TRUE)
obj <- if (length(args)) args[1] else "minset"
args <- args[-1]
set.seed(500)
n <- 200
pu <- rast(nrows = n, ncols = n, xmin = 0, xmax = n, ymin = 0, ymax = n, vals = runif(n * n, 1, 10), crs = "local")
f <- rast(lapply(1:60, function(i) rast(pu, vals = rpois(n * n, 0.5) * runif(n * n))))
names(f) <- paste0("f", 1:60)
p <- problem(pu, f)
p <- if (identical(obj, "maxn")) {
  add_max_n_targets_met_objective(p, budget = 0.05 * global(pu, "sum")[[1]])
} else add_min_set_objective(p)
p <- p %>%
  add_relative_targets(0.08) %>% add_binary_decisions() %>% add_boundary_penalties(0.5)
solvers <- list(
  highs = function(x, ...) add_highs_solver(x, verbose = FALSE, ...),
  gurobi = function(x, ...) add_gurobi_solver(x, verbose = FALSE, ...),
  cbc = function(x, ...) add_cbc_solver(x, verbose = FALSE, ...),
  rsymphony = function(x, ...) add_rsymphony_solver(x, verbose = FALSE, ...),
  lpsymphony = function(x, ...) add_lpsymphony_solver(x, verbose = FALSE, ...),
  cplex = function(x, ...) add_cplex_solver(x, verbose = FALSE, ...),
  scip = function(x, ...) add_scip_solver(x, verbose = FALSE, ...))
for (sv in if (length(args)) args else names(solvers)) {
  t0 <- Sys.time()
  r <- try(solve(solvers[[sv]](p, gap = 0, time_limit = 1), force = TRUE, run_checks = FALSE), silent = TRUE)
  el <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
  if (inherits(r, "try-error")) {
    cat(sprintf("%-10s wall %5.1f s  ERROR: %s\n", sv, el, strsplit(conditionMessage(attr(r, "condition")), "\n")[[1]][1]))
  } else {
    rs <- eval_target_coverage_summary(p, r)
    cat(sprintf("%-10s wall %5.1f s  runtime %.1f  status %s  objective %s  units %d  targets met %d  cost %.0f\n",
      sv, el, attr(r, "runtime"), attr(r, "status"), format(attr(r, "objective")),
      sum(values(r), na.rm = TRUE), sum(rs$met), eval_cost_summary(p, r)$cost[1]))
  }
}
