# P5 spot check: add_hier_approach() relative tolerance when the higher
# priority objective value is negative.
#
# Solver-class.R (e128ed9f) builds the hierarchical constraint as
#   rhs = obj_value * (1 + rel_tol)   (min)   with sense "<="
#   rhs = obj_value * (1 - rel_tol)   (max)   with sense ">="
# If obj_value < 0, then for "min" rhs < obj_value, so the constraint is
# stricter than the optimum instead of looser. This script builds a tiny
# two-objective problem whose first (min set) objective has a negative
# optimum, solves it with rel_tol = 0 and 0.1, and also a positive-cost
# control (costs shifted by +10) for comparison.
#
# Run: R_LIBS=<lib with prioritizr e128ed9f> Rscript P5.R

suppressPackageStartupMessages(library(prioritizr))
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")

build <- function(cost1, cost2) {
  pu <- data.frame(id = 1:4, cost1 = cost1, cost2 = cost2)
  spp <- data.frame(id = 1:2, name = c("a", "b"))
  rij <- data.frame(
    pu = c(1, 2, 3, 4, 1, 3),
    species = c(1, 1, 1, 1, 2, 2),
    amount = 1
  )
  mk <- function(col) {
    problem(pu, spp, rij, cost_column = col) %>%
      add_min_set_objective() %>%
      add_absolute_targets(c(1, 1)) %>%
      add_binary_decisions()
  }
  list(p1 = mk("cost1"), p2 = mk("cost2"))
}

run <- function(cost1, cost2, rel_tol, label) {
  ps <- build(cost1, cost2)
  # single-objective optimum for objective 1
  s1 <- solve(ps$p1 %>% add_highs_solver(gap = 0, verbose = FALSE))
  v1 <- attr(s1, "objective")
  mp <- multi_problem(obj1 = ps$p1, obj2 = ps$p2) %>%
    add_hier_approach(rel_tol = rel_tol, verbose = FALSE) %>%
    add_highs_solver(gap = 0, verbose = FALSE)
  cat("\n==", label, ": rel_tol =", rel_tol, "\n")
  cat("  obj1 optimum alone:", v1,
      " -> hierarchical rhs (obj1 <=):", v1 * (1 + rel_tol), "\n")
  res <- tryCatch(solve(mp), error = function(e) e)
  if (inherits(res, "error")) {
    cat("  RESULT: error:", conditionMessage(res), "\n")
  } else {
    cat("  RESULT: selected", res$solution_1, "\n")
    print(attr(res, "objective"))
  }
}

neg1 <- c(-5, -3, 2, 4)   # obj1 optimum is negative (-8: pick pu 1 and 2)
c2   <- c(4, 1, 1, 3)

run(neg1, c2, 0, "negative obj1")
run(neg1, c2, 0.1, "negative obj1")
run(neg1 + 10, c2, 0.1, "positive control (costs + 10)")
