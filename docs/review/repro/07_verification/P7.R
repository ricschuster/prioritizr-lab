suppressPackageStartupMessages({library(prioritizr); library(Matrix)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
cat("highs pkg", as.character(packageVersion("highs")), "\n")
set.seed(1)
n <- 100
pu <- data.frame(id = 1:n, cost = runif(n, 1, 2))
# f1 normal; f2 tiny (coarse units, e.g. km2 of ~0.1-1 ha): all values in [1e-7, 9e-7]
# f3 mixed: half values tiny (5e-7), half normal (1)
f2 <- runif(n, 1e-7, 9e-7)
f3 <- ifelse(seq_len(n) <= 50, 5e-7, 0); f3[51:55] <- 1
spec <- data.frame(id = 1:3, name = c("f1","f2","f3"))
rij <- rbind(
  data.frame(pu = 1:n, species = 1, amount = runif(n)),
  data.frame(pu = 1:n, species = 2, amount = f2),
  data.frame(pu = 1:n, species = 3, amount = f3)
)
mk <- function(tg) problem(pu, spec, cost_column = "cost", rij = rij) %>%
  add_min_set_objective() %>% add_relative_targets(tg) %>% add_binary_decisions()
run <- function(p, lab) {
  for (s in c("gurobi", "highs", "cbc")) {
    q <- switch(s, gurobi = add_gurobi_solver(p, gap = 0, verbose = FALSE),
                   highs = add_highs_solver(p, gap = 0, verbose = FALSE),
                   cbc = add_cbc_solver(p, gap = 0, verbose = FALSE))
    r <- tryCatch({
      msgs <- character()
      sol <- withCallingHandlers(solve(q, run_checks = TRUE),
        warning = function(w) {msgs <<- c(msgs, conditionMessage(w)); invokeRestart("muffleWarning")},
        message = function(m) {msgs <<- c(msgs, conditionMessage(m)); invokeRestart("muffleMessage")})
      tr <- eval_target_coverage_summary(q, sol[, "solution_1", drop = FALSE])
      sprintf("obj=%.4f nsel=%d met=%s msgs=%d", attr(sol, "objective"), sum(sol$solution_1),
              paste(tr$met, collapse = ","), length(msgs))
    }, error = function(e) paste("ERROR:", gsub("\n", " ", conditionMessage(e))))
    cat(sprintf("%-28s %-7s %s\n", lab, s, substr(r, 1, 160)))
  }
}
t0 <- Sys.time()
p <- mk(c(0.1, 0.3, 0.3))
cat("presolve_check pass:", suppressWarnings(presolve_check(p)), "\n")
rhs <- compile(p)$rhs(); cat("rhs:", signif(rhs, 3), "\n")
run(p, "tiny f2 + mixed f3")
# only the mixed feature (no all-tiny): shows over-selection rather than infeasibility
p2 <- problem(pu, spec[c(1,3),], cost_column = "cost", rij = rij[rij$species != 2, ]) %>%
  add_min_set_objective() %>% add_relative_targets(c(0.1, 0.6)) %>% add_binary_decisions()
run(p2, "mixed f3 only, target .6")
# objective coefficients: costs scaled tiny
pu3 <- pu; pu3$cost <- pu$cost * 1e-6  # costs in [1e-6, 2e-6]; some < 1e-6? no -> use 5e-7 scale
pu3$cost <- pu$cost * 6e-7
p3 <- problem(pu3, spec[1,], cost_column = "cost", rij = rij[rij$species == 1, ]) %>%
  add_min_set_objective() %>% add_relative_targets(0.3) %>% add_binary_decisions()
run(p3, "tiny costs [6e-7,1.2e-6]")
# raw highs with tiny coefs (what HiGHS itself does without the wrapper)
A <- Matrix(c(5e-7, 5e-7, 1), nrow = 1, sparse = TRUE)
r <- highs::highs_solve(L = c(1, 1, 100), A = A, lhs = 9e-7, rhs = Inf, types = rep("I", 3),
   lower = rep(0, 3), upper = rep(1, 3), control = highs::highs_control(log_to_console = FALSE))
cat("raw highs: status", r$status_message, "x =", r$primal_solution, "obj", r$objective_value, "\n")
cat("runtime", format(Sys.time() - t0), "\n")
cat("---- diagnostics\n")
sg <- solve(add_gurobi_solver(p, gap = 0, verbose = FALSE))
print(eval_target_coverage_summary(p, sg[, "solution_1", drop = FALSE])[, c("feature","absolute_target","absolute_held","met")])
sh <- tryCatch(solve(add_highs_solver(p, gap = 0, verbose = TRUE), force = TRUE), error = function(e) NULL)
print(tryCatch(presolve_check(p3), warning = function(w) conditionMessage(w)))
for (s in c("gurobi","highs")) {
  q <- if (s == "gurobi") add_gurobi_solver(p3, gap = 0, verbose = FALSE) else add_highs_solver(p3, gap = 0, verbose = FALSE)
  sol <- solve(q, run_checks = FALSE)
  cat(s, "tiny costs: nsel", sum(sol$solution_1), "true cost", sum(sol$solution_1 * pu3$cost), "\n")
}
