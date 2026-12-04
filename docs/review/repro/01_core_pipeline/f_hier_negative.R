suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
cat("cost range:", round(range(values(pu), na.rm = TRUE), 1), "\n")
# net cost: cost minus a per-unit payment of 200, so some units have negative net cost
pu2 <- pu - 200
p1 <- suppressWarnings(problem(pu2, f) %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions())
p2 <- suppressWarnings(problem(pu, f) %>% add_min_set_objective() %>%
  add_relative_targets(0.2) %>% add_binary_decisions())
o1 <- attr(solve(p1 %>% add_highs_solver(gap = 0, verbose = FALSE)), "objective")
cat("obj1 optimum alone:", round(o1, 2), "; allowed with rel_tol 0.1:", round(o1 + 0.1 * abs(o1), 2), "\n")
for (sv in c("highs", "gurobi", "cbc")) {
  m <- suppressWarnings(multi_problem(obj1 = p1, obj2 = p2)) %>%
    add_hier_approach(rel_tol = 0.1, verbose = FALSE)
  m <- switch(sv, highs = add_highs_solver(m, gap = 0, verbose = FALSE),
    gurobi = add_gurobi_solver(m, gap = 0, verbose = FALSE),
    cbc = add_cbc_solver(m, gap = 0, verbose = FALSE))
  r <- try(suppressWarnings(solve(m)), silent = TRUE)
  if (inherits(r, "try-error")) cat(sv, ": ERROR", gsub("\n", " ", conditionMessage(attr(r, "condition"))), "\n")
  else cat(sv, ": obj1", round(attr(r, "objective")[1, 1], 2), " obj2", round(attr(r, "objective")[1, 2], 2), "\n")
}
