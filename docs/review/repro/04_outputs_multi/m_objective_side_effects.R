# eval_objective_summary() changes the solver settings of the problem it is
# given (include_penalties = FALSE) and, for multi_problem(), the solver of
# the constituent problems the user still holds
source("env.R")
pu <- get_sim_pu_raster()
f <- get_sim_features()
p <- problem(pu, f) %>%
  add_min_set_objective() %>%
  add_relative_targets(0.1) %>%
  add_boundary_penalties(1e-4) %>%
  add_binary_decisions() %>%
  add_highs_solver(gap = 0.2, verbose = FALSE)
s <- solve(p)
cat("a) gap before:", p$solver$get_data("gap"), "\n")
invisible(eval_objective_summary(p, s, include_penalties = TRUE))
cat("   gap after include_penalties = TRUE:", p$solver$get_data("gap"), "\n")
invisible(eval_objective_summary(p, s, include_penalties = FALSE))
cat("   gap after include_penalties = FALSE:", p$solver$get_data("gap"), "\n")

# multi problem
p1 <- problem(pu, f) %>%
  add_min_set_objective() %>%
  add_relative_targets(0.1) %>%
  add_binary_decisions()
p2 <- problem(pu, f) %>%
  add_max_utility_objective(budget = 5000) %>%
  add_binary_decisions()
cat("b) p1 solver before:", class(p1$solver)[1], " defaults$solver:",
  p1$defaults$solver, "\n")
mp <- multi_problem(obj1 = p1, obj2 = p2) %>%
  add_wtd_sum_approach(c(1, 1)) %>%
  add_cbc_solver(verbose = FALSE)
ms <- solve(mp)
invisible(eval_objective_summary(mp, ms))
cat("   p1 solver after eval_objective_summary(mp):", class(p1$solver)[1],
  p1$solver$name, "\n")
s1 <- solve(p1)
cat("   solve(p1) run time attribute present:", !is.null(attr(s1, "runtime")),
  "\n")
