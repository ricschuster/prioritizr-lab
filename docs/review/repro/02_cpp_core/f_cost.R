suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
neg <- -pu  # all-negative costs (e.g. costs expressed as net benefit)
p <- suppressWarnings(problem(neg, f)) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions() %>% add_highs_solver(verbose = FALSE)
pc <- p %>% add_cost_constraints(budget = -1000, sense = ">=")  # spend no more than 1000 in absolute cost
o <- compile(pc); cat("budget rows in compiled problem:", sum(o$row_ids() == "budget"), "\n")
s <- suppressWarnings(solve(pc, force = TRUE))
cat("total (negative) cost of solution:", global(s * neg, "sum", na.rm = TRUE)[[1]], " constraint: >= -1000\n")
