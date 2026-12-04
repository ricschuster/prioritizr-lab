suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
budget <- 0.15 * sum(values(pu), na.rm = TRUE)
# problem 1: min shortfall on features 1-3; problem 2: min shortfall on features 4-5
p1 <- problem(pu, f[[1:3]]) %>% add_min_shortfall_objective(budget) %>%
  add_relative_targets(0.3) %>% add_binary_decisions()
p2 <- problem(pu, f[[4:5]]) %>% add_min_shortfall_objective(budget) %>%
  add_relative_targets(0.3) %>% add_binary_decisions()
# optimum of each problem alone
opt <- sapply(list(p1, p2), function(p) attr(solve(p %>% add_highs_solver(gap = 0, verbose = FALSE)), "objective"))
cat("single-objective optima: obj1", round(opt[1], 4), " obj2", round(opt[2], 4), "\n")
run <- function(solver, priority) {
  m <- multi_problem(obj1 = p1, obj2 = p2) %>%
    add_hier_approach(rel_tol = 0.5, priority = priority, verbose = FALSE)
  m <- switch(solver,
    highs = add_highs_solver(m, gap = 0, verbose = FALSE),
    gurobi = add_gurobi_solver(m, gap = 0, verbose = FALSE))
  s <- solve(m)
  o <- attr(s, "objective")
  cat(sprintf("%-6s priority = c(%s): obj1 %.4f  obj2 %.4f\n", solver,
      paste(priority, collapse = ", "), o[1, 1], o[1, 2]))
}
for (sv in c("highs", "gurobi")) {
  run(sv, c(2, 1))
  run(sv, c(1, 2))
}
