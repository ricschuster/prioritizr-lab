suppressPackageStartupMessages({library(prioritizr); library(terra)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
pu <- get_sim_pu_raster(); ft <- get_sim_features()
p <- problem(pu, ft) |> add_min_set_objective() |> add_relative_targets(0.1) |>
  add_binary_decisions() |> add_highs_solver(verbose = FALSE)
# a different problem: higher targets
p_other <- problem(pu, ft) |> add_min_set_objective() |> add_relative_targets(0.4) |>
  add_binary_decisions()
run <- function(pp) {
  s <- solve(pp, run_checks = FALSE)
  sapply(s, function(r) { v <- terra::values(r)[,1]; sum(v * terra::values(pu)[,1], na.rm = TRUE) })
}
pp <- p |> add_shuffle_portfolio(number_solutions = 3, threads = 1)
cat("A: no global x_list, serial costs:", run(pp), "\n")
x_list <- as.list(compile(p_other))
cat("B: global x_list = other problem, serial costs:", run(pp), "\n")
cat("   eval_feature_representation of B solution 1 vs targets in p:\n")
sB <- solve(pp, run_checks = FALSE)
print(eval_target_coverage_summary(p, sB[[1]])[, c("feature","relative_target","relative_held")])
pp2 <- p |> add_shuffle_portfolio(number_solutions = 3, threads = 2)
cat("C: global x_list = other problem, parallel costs:", run(pp2), "\n")
x_list <- list(a = 1:3)
cat("D: global x_list = unrelated list, serial:\n")
print(tryCatch(run(pp), error = function(e) conditionMessage(e)))
rm(x_list)
cat("E: after rm, serial costs:", run(pp), "\n")
# environment chain
e <- environment(pp$portfolio$run)
ch <- character(); while (!identical(e, emptyenv())) { ch <- c(ch, environmentName(e)); e <- parent.env(e) }
cat("run() enclosing chain:", paste(ch, collapse = " -> "), "\n")
