suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
p <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE) %>%
  add_shuffle_portfolio(2, threads = 1, verbose = FALSE)
s1 <- solve(p)
cat("without x_list in global env: cost", round(eval_cost_summary(p, s1[[1]])$cost[1], 1), "\n")
# an unrelated object called x_list in the user's workspace
x_list <- list(a = 1)
r <- try(solve(p), silent = TRUE)
cat("with x_list <- list(a = 1):", if (inherits(r, "try-error")) conditionMessage(attr(r, "condition")) else "ok", "\n")
# a compiled problem from a different (smaller) problem saved as x_list
p2 <- problem(pu, f[[1:2]]) %>% add_min_set_objective() %>% add_relative_targets(0.5) %>%
  add_binary_decisions()
x_list <- as.list(compile(p2))
s3 <- solve(p)
v <- values(s3[[1]], mat = FALSE)
cat("with x_list from another problem: solution_1 cost", round(sum(v * values(pu, mat = FALSE), na.rm = TRUE), 1),
    " held f1..f5 (should be >= 10% each):",
    round(eval_feature_representation_summary(p, s3[[1]])$relative_held, 3), "\n")
