# M4 spot check: does calibrate_cohon_penalty() change the penalty value
# stored in the user's problem object (prioritizr e128ed9f)?
# Builds a min set problem with boundary penalty 5, records the stored
# penalty and the compiled objective, calls calibrate_cohon_penalty(), then
# reads them again and solves the same object.
suppressPackageStartupMessages(library(prioritizr))
cat("prioritizr version:", as.character(packageVersion("prioritizr")), "\n")
pu <- get_sim_pu_raster()
ft <- get_sim_features()
p <- problem(pu, ft) |>
  add_min_set_objective() |>
  add_boundary_penalties(penalty = 5) |>
  add_relative_targets(0.2) |>
  add_binary_decisions() |>
  add_highs_solver(gap = 0, verbose = FALSE)
pen_before <- p$penalties[[1]]$data$penalty
obj_before <- compile(p)$obj()
s_before <- solve(p)
v_before <- eval_cost_summary(p, s_before)$cost + 5 *
  eval_boundary_summary(p, s_before)$boundary
cat("penalty stored before:", pen_before, "\n")
cp <- calibrate_cohon_penalty(p, verbose = FALSE)
cat("calibrated penalty:", cp, "\n")
pen_after <- p$penalties[[1]]$data$penalty
obj_after <- compile(p)$obj()
cat("penalty stored after: ", pen_after, "\n")
cat("compiled objective identical:", identical(obj_before, obj_after), "\n")
cat("max abs diff in compiled obj:", max(abs(obj_before - obj_after)), "\n")
s_after <- solve(p)
cat("selected PUs before/after:",
  sum(s_before[], na.rm = TRUE), sum(s_after[], na.rm = TRUE), "\n")
cat("same solution:", isTRUE(all.equal(s_before[], s_after[])), "\n")
cat("print(p) after shows penalty:\n")
print(p$penalties[[1]]$data$penalty)
