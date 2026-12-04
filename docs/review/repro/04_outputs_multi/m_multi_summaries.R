# summaries on a multi_problem(): which ones accept it
source("env.R")
pu <- get_sim_pu_raster(); f <- get_sim_features()
p1 <- problem(pu, f[[1:3]]) %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions()
p2 <- problem(pu, f[[4:5]]) %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions()
mp <- multi_problem(a = p1, b = p2) %>% add_wtd_sum_approach(c(1, 1)) %>%
  add_highs_solver(gap = 0, verbose = FALSE)
s <- solve(mp)
for (fn in c("eval_cost_summary", "eval_n_summary",
  "eval_feature_representation_summary", "eval_target_coverage_summary",
  "eval_objective_summary", "eval_boundary_summary")) {
  r <- tryCatch({o <- do.call(fn, list(mp, s)); paste("ok, columns:",
    paste(names(o), collapse = ", "))},
    error = function(e) paste("ERROR:", gsub("\n", " ", conditionMessage(e))))
  cat(fn, ":", r, "\n")
}
