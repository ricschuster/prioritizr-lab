suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
base <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
for (m in c("simple", "knapsack")) {
  r <- tryCatch({
    p <- base %>% add_boundary_penalties(penalty = -20, method = m)
    s <- solve(p, force = TRUE)
    ev <- eval_cost_summary(p, s)$cost + (-20) * eval_boundary_summary(p, s)$boundary
    sprintf("%s: solver objective %.2f, true cost + penalty*boundary %.2f, units %d",
      m, attr(s, "objective"), ev, sum(values(s, mat = FALSE), na.rm = TRUE))
  }, error = function(e) paste(m, "ERROR:", conditionMessage(e)))
  cat(r, "\n")
}
