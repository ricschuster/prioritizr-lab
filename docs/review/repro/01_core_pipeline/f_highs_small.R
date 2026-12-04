suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
# feature 5 expressed in coarse units: every amount below 1e-6 (e.g. km^2 for small cells)
f2 <- f; f2[[5]] <- f[[5]] * 1e-6
cat("feature 5 amounts: max", signif(global(f2[[5]], "max", na.rm = TRUE)[[1]], 3),
    " total", signif(global(f2[[5]], "sum", na.rm = TRUE)[[1]], 3), "\n")
p <- problem(pu, f2) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions()
cat("presolve_check passes:", suppressMessages(suppressWarnings(presolve_check(p))), "\n")
args <- commandArgs(TRUE)
# rsymphony and lpsymphony are left out of the default list: with gap = 0 they
# did not finish within 100 s even on the unmodified data.
for (sv in if (length(args)) args else c("highs", "gurobi", "cbc", "cplex")) {
  q <- switch(sv,
    highs = add_highs_solver(p, gap = 0, verbose = FALSE),
    gurobi = add_gurobi_solver(p, gap = 0, verbose = FALSE),
    cbc = add_cbc_solver(p, gap = 0, verbose = FALSE),
    rsymphony = add_rsymphony_solver(p, gap = 0, verbose = FALSE),
    lpsymphony = add_lpsymphony_solver(p, gap = 0, verbose = FALSE),
    cplex = add_cplex_solver(p, gap = 0, verbose = FALSE))
  r <- try(solve(q), silent = TRUE)
  if (inherits(r, "try-error")) {
    cat(sprintf("%-10s ERROR: %s\n", sv, strsplit(conditionMessage(attr(r, "condition")), "\n")[[1]][1]))
  } else {
    cat(sprintf("%-10s objective %.2f, status %s, feature 5 held %.3f\n", sv, attr(r, "objective"),
      attr(r, "status"), eval_feature_representation_summary(p, r)$relative_held[5]))
  }
}
