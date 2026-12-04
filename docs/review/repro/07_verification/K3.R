suppressPackageStartupMessages(library(prioritizr))
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
pu <- data.frame(id = 1:5, cost = c(10, 10, 10, 10, 10))
feat <- data.frame(id = 1:2, name = c("a", "b"))
rij <- data.frame(pu = c(1:5, 1:5), species = rep(1:2, each = 5),
                  amount = c(1, 1, 1, 1, 1, 1, 1, 1, 1, 1))
base <- problem(pu, feat, rij, cost_column = "cost") %>%
  add_min_set_objective() %>% add_absolute_targets(2) %>%
  add_binary_decisions() %>% add_default_solver(verbose = FALSE)
show <- function(lbl, p, solve_it = TRUE) {
  cat("\n==", lbl, "==\n")
  o <- tryCatch(compile(p), error = function(e) {cat("compile error:", conditionMessage(e), "\n"); NULL})
  if (is.null(o)) return(invisible())
  np <- 5
  cat("lb:", o$lb()[1:np], " ub:", o$ub()[1:np], " vtype:", o$vtype()[1:np], "\n")
  if (solve_it) {
    s <- tryCatch(solve(p, force = TRUE, run_checks = TRUE),
      error = function(e) {cat("solve error:", conditionMessage(e), "\n"); NULL},
      warning = function(w) {cat("solve warning (presolve):", substr(conditionMessage(w),1,60), "\n"); tryCatch(suppressWarnings(solve(p, force = TRUE, run_checks = FALSE)), error = function(e) {cat("solve error:", conditionMessage(e), "\n"); NULL})})
    if (!is.null(s)) {
      cat("solution_1:", s$solution_1, " obj:", attr(s, "objective"), " cost:", sum(s$solution_1 * pu$cost), "\n")
      tryCatch(print(as.data.frame(eval_target_coverage_summary(p, s[, "solution_1", drop = FALSE]))[, c("feature","absolute_target","absolute_held","met")]),
        error = function(e) cat("eval_target_coverage_summary error:", conditionMessage(e), "\n"))
    }
  }
}
# 1. status outside bounds
show("baseline", base)
show("locked status=2 on pu1 (binary)", base %>% add_manual_locked_constraints(data.frame(pu = 1, status = 2)))
show("locked status=-1 on pu1 (binary)", base %>% add_manual_locked_constraints(data.frame(pu = 1, status = -1)))
show("locked status=0.5 on pu1 (binary)", base %>% add_manual_locked_constraints(data.frame(pu = 1, status = 0.5)))
# 2. bounded outside bounds
show("bounded lower=2 upper=3 on pu1", base %>% add_manual_bounded_constraints(data.frame(pu = 1, lower = 2, upper = 3)))
show("bounded lower=-5 upper=-1 on pu1", base %>% add_manual_bounded_constraints(data.frame(pu = 1, lower = -5, upper = -1)))
# 3. duplicate rows
show("dup rows pu1 status 1 then 0", base %>% add_manual_locked_constraints(data.frame(pu = c(1, 1), status = c(1, 0))))
show("dup rows pu1 status 0 then 1", base %>% add_manual_locked_constraints(data.frame(pu = c(1, 1), status = c(0, 1))), FALSE)
show("dup bounded pu1 [1,1] then [0,0]", base %>% add_manual_bounded_constraints(data.frame(pu = c(1, 1), lower = c(1, 0), upper = c(1, 0))), FALSE)
show("two calls: locked_in pu1 then manual status 0", base %>% add_locked_in_constraints(1) %>% add_manual_locked_constraints(data.frame(pu = 1, status = 0)), FALSE)
show("two calls: manual status 1 then manual status 0", base %>% add_manual_locked_constraints(data.frame(pu = 1, status = 1)) %>% add_manual_locked_constraints(data.frame(pu = 1, status = 0)), FALSE)
# 4. semicontinuous
sc <- base %>% add_semicontinuous_decisions(0.5)
show("semicontinuous 0.5 baseline", sc)
show("semicontinuous 0.5 + manual status 1", sc %>% add_manual_locked_constraints(data.frame(pu = 1, status = 1)))
show("semicontinuous 0.5 + manual status 0.5", sc %>% add_manual_locked_constraints(data.frame(pu = 1, status = 0.5)), FALSE)
show("semicontinuous 0.5 + add_locked_in_constraints(1)", sc %>% add_locked_in_constraints(1))
# print class name for duplicate rows
p <- base %>% add_manual_locked_constraints(data.frame(pu = c(1, 1), status = c(1, 1)))
print(p$constraints[[1]]$repr())

# 1b. proportion decisions with status 2 / -1 and bounded lower 2
pr <- base %>% add_proportion_decisions()
show("proportion + status 2 on pu1", pr %>% add_manual_locked_constraints(data.frame(pu = 1, status = 2)))
show("proportion + status -1 on pu1", pr %>% add_manual_locked_constraints(data.frame(pu = 1, status = -1)))
show("proportion + bounded [2,2] on pu1", pr %>% add_manual_bounded_constraints(data.frame(pu = 1, lower = 2, upper = 2)))
# 1c. binary status 2 across solvers
for (sv in c("gurobi", "highs", "cbc", "cplex", "rsymphony", "lpsymphony")) {
  pp <- base %>% add_manual_locked_constraints(data.frame(pu = 1, status = 2))
  pp <- switch(sv, gurobi = add_gurobi_solver(pp, verbose = FALSE), highs = add_highs_solver(pp, verbose = FALSE),
    cbc = add_cbc_solver(pp, verbose = FALSE), cplex = add_cplex_solver(pp, verbose = FALSE),
    rsymphony = add_rsymphony_solver(pp, verbose = FALSE), lpsymphony = add_lpsymphony_solver(pp, verbose = FALSE))
  show(paste("binary status 2, solver", sv), pp)
}
