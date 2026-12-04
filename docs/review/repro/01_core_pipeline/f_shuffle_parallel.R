suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
# last feature has no amount anywhere (problem() only warns), so the last
# target row of the compiled problem has no coefficients
f[[5]] <- f[[5]] * 0
p <- suppressWarnings(problem(pu, f)) %>% add_min_set_objective() %>%
  add_absolute_targets(c(5, 5, 5, 5, 0)) %>% add_binary_decisions() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
o <- compile(p)
cat("rows:", o$nrow(), " max(A_i) + 1:", max(as.list(o)$A_i) + 1, "\n")
r <- try(optimization_problem(as.list(o)), silent = TRUE)
cat("optimization_problem(as.list(compile(p))):", if (inherits(r, "try-error")) gsub("\n", " ", conditionMessage(attr(r, "condition"))) else "ok", "\n")
for (th in c(1, 2)) {
  r <- try(solve(p %>% add_shuffle_portfolio(2, threads = th, verbose = FALSE), force = TRUE), silent = TRUE)
  cat("shuffle portfolio, threads =", th, ":",
      if (inherits(r, "try-error")) gsub("\n", " ", conditionMessage(attr(r, "condition"))) else paste("ok, objectives", paste(round(attr(r, "objective"), 1), collapse = ", ")), "\n")
}
