suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
b <- 0.1 * global(pu, "sum", na.rm = TRUE)[[1]]
for (obj in c("min set", "max utility")) {
  p <- problem(pu, f) %>% add_binary_decisions()
  p <- if (obj == "min set") add_relative_targets(add_min_set_objective(p), 0.1) else add_max_utility_objective(p, b)
  for (sv in c("highs", "scip")) {
    q <- switch(sv, highs = add_highs_solver(p, gap = 0, verbose = FALSE),
      scip = add_scip_solver(p, gap = 0, verbose = FALSE))
    s <- suppressWarnings(solve(q))
    cat(sprintf("%-12s %-6s objective attr %10.3f  status %s\n", obj, sv, attr(s, "objective"), attr(s, "status")))
  }
}
