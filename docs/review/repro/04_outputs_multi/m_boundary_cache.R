# add_boundary_penalties() and eval_boundary_summary() cache different
# matrices under the same key ("boundary"): the penalty stores the
# rescaled matrix, eval_boundary_summary() stores the raw one. Whichever runs
# first decides what the other uses.
source("env.R")
pu <- get_sim_pu_raster()          # 0.1 x 0.1 cells, so max perimeter 0.4
f <- get_sim_features()
mk <- function() {
  problem(pu, f) %>% add_min_set_objective() %>%
    add_relative_targets(0.15) %>% add_binary_decisions() %>%
    add_boundary_penalties(penalty = 10) %>%
    add_highs_solver(gap = 0, verbose = FALSE)
}
ref <- problem(pu, f) %>% add_min_set_objective() %>%
  add_relative_targets(0.15) %>% add_binary_decisions()  # no penalty
# a) solve first, then evaluate the boundary
p_a <- mk()
s_a <- solve(p_a)
cat("a) eval_boundary_summary(p_a, s_a):", eval_boundary_summary(p_a, s_a)$boundary,
  "\n   same solution, problem without penalties:",
  eval_boundary_summary(ref, s_a)$boundary, "\n")
# b) evaluate a boundary first (any solution), then solve the same object
p_b <- mk()
invisible(eval_boundary_summary(p_b, s_a))
s_b <- solve(p_b)
cat("b) solve after eval_boundary_summary(): objective", attr(s_b, "objective"),
  " units", eval_n_summary(p_b, s_b)$n,
  " boundary", eval_boundary_summary(ref, s_b)$boundary, "\n")
cat("   solve of a fresh object:              objective", attr(s_a, "objective"),
  " units", eval_n_summary(p_a, s_a)$n,
  " boundary", eval_boundary_summary(ref, s_a)$boundary, "\n")
