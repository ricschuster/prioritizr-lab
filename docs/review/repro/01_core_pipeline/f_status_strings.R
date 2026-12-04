suppressMessages({library(prioritizr); library(terra)})
p <- problem(get_sim_pu_raster(), get_sim_features()) %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions()
for (sv in c("rsymphony", "lpsymphony", "cbc", "highs", "cplex", "gurobi")) {
  q <- switch(sv, rsymphony = add_rsymphony_solver(p, gap = 0.1, verbose = FALSE),
    lpsymphony = add_lpsymphony_solver(p, gap = 0.1, verbose = FALSE),
    cbc = add_cbc_solver(p, gap = 0.1, verbose = FALSE),
    highs = add_highs_solver(p, gap = 0.1, verbose = FALSE),
    cplex = add_cplex_solver(p, gap = 0.1, verbose = FALSE),
    gurobi = add_gurobi_solver(p, gap = 0.1, verbose = FALSE))
  s <- solve(q)
  cat(sprintf("%-10s status \"%s\"  objective %.2f  gap %s\n", sv, attr(s, "status"), attr(s, "objective"), format(attr(s, "gap"))))
}
