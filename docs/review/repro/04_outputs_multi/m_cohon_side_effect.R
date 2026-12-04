# calibrate_cohon_penalty() sets the penalty of the user's problem to 1,
# because the deep clone at R/calibrate_cohon_penalty.R:209 does not copy
# the penalty objects held in the penalties list
source("env.R")
p <- problem(get_sim_pu_raster(), get_sim_features()) %>%
  add_min_set_objective() %>%
  add_boundary_penalties(penalty = 0.005) %>%
  add_relative_targets(0.2) %>%
  add_binary_decisions() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
s_before <- solve(p)
cat("penalty before:", p$penalties[[1]]$get_data("penalty"), "\n")
cat("objective before:", attr(s_before, "objective"), "\n")
cp <- calibrate_cohon_penalty(p, verbose = FALSE)
cat("calibrated penalty:", cp, "\n")
cat("penalty after:", p$penalties[[1]]$get_data("penalty"), "\n")
s_after <- solve(p)
cat("objective after:", attr(s_after, "objective"), "\n")
cat("print(p) shows:\n")
print(p$penalties[[1]]$repr())
