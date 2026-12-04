suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
run <- function(label, cost) {
  p <- suppressWarnings(problem(cost, f)) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
    add_binary_decisions() %>% add_gurobi_solver(gap = 0, verbose = FALSE) %>%
    add_gap_portfolio(number_solutions = 5, pool_gap = 0.5)
  s <- suppressWarnings(solve(p))
  obj <- attr(s, "objective"); best <- obj[1]
  true_gap <- abs(obj - best) / abs(obj)  # gurobi's definition, relative to the solution
  cat(label, "\n")
  print(data.frame(objective = round(obj, 2), status = attr(s, "status"),
    gap_attr = round(attr(s, "gap"), 4), gap_vs_best = round(true_gap, 4)), row.names = FALSE)
}
run("costs as given (all positive):", pu)
run("net costs (cost - 200), optimum negative:", pu - 200)
