# P4 spot check: does the gurobi hierarchical solve attach rel_tol to the
# wrong objective when priority is not the input order?
#
# Docs (R/add_hier_approach.R, @param rel_tol and Details) say rel_tol[k]
# is the tolerance on the k-th objective in solve (priority) order.
# Solver$default_solve_multiobj() uses rel_tol[[i]] for the i-th solved
# objective. add_gurobi_solver's solve_multiobj() sets reltol = rel_tol[i]
# for the i-th objective in INPUT order (last input objective gets 0).
#
# Setup: two problems, priority = c(1, 2) so obj2 is solved first,
# rel_tol = 0.99 (obj2 may degrade by up to 99%). Per the docs the result
# should be close to the obj1 optimum. We compare highs (generic method)
# against gurobi, and also gurobi with priority in input order.
# Run: R_LIBS=<lib with prioritizr e128ed9f> Rscript P4.R
suppressPackageStartupMessages({library(prioritizr); library(terra)})
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")
pu <- get_sim_pu_raster()
f <- get_sim_features()
b <- 0.2 * terra::global(pu, "sum", na.rm = TRUE)[[1]]
mk <- function(feat) problem(pu, feat) %>%
  add_max_wtd_sum_objective(budget = b) %>% add_binary_decisions()
single <- function(feat) {
  s <- mk(feat) %>% add_highs_solver(gap = 0, verbose = FALSE) %>% solve(run_checks = FALSE)
  attr(s, "objective")[[1]]
}
cat("single-objective optima: obj1 =", single(f[[1]]),
    " obj2 =", single(f[[2]]), "\n\n")
run <- function(priority, solver) {
  mp <- multi_problem(obj1 = mk(f[[1]]), obj2 = mk(f[[2]])) %>%
    add_hier_approach(rel_tol = 0.99, priority = priority, verbose = FALSE)
  mp <- if (solver == "gurobi") add_gurobi_solver(mp, gap = 0, verbose = FALSE)
        else add_highs_solver(mp, gap = 0, verbose = FALSE)
  s <- solve(mp, run_checks = FALSE)
  o <- attr(s, "objective")
  cat(sprintf("priority = c(%s), rel_tol = 0.99, %-6s: obj1 = %.4f obj2 = %.4f\n",
              paste(priority, collapse = ", "), solver, o[1, "obj1"], o[1, "obj2"]))
}
cat("obj1 first (priority in input order): both should agree\n")
run(c(2, 1), "highs"); run(c(2, 1), "gurobi")
cat("\nobj2 first (priority reversed): docs say obj2 may degrade 99%,\n",
    "so obj1 should be near its optimum\n")
run(c(1, 2), "highs"); run(c(1, 2), "gurobi")
