suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
q3 <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_proportion_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE) %>% add_cuts_portfolio(3, verbose = FALSE)
r <- try(solve(q3), silent = TRUE)
if (!inherits(r, "try-error")) {
  v <- sapply(names(r), function(n) values(r[[n]], mat = FALSE)); v <- v[!is.na(v[, 1]), ]
  cat("cuts + proportion decisions: objectives", round(attr(r, "objective"), 2),
      "\n max abs difference sol1 vs sol2", signif(max(abs(v[, 1] - v[, 2])), 3),
      "; sol2 vs sol3", signif(max(abs(v[, 2] - v[, 3])), 3),
      "; fractional values in sol1:", sum(v[, 1] > 1e-6 & v[, 1] < 1 - 1e-6), "\n")
} else cat(conditionMessage(attr(r, "condition")), "\n")
