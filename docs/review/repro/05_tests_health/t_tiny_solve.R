# T4: fixed per-solve overhead on a 3-unit problem, and where it goes.
#
# Usage: Rscript t_tiny_solve.R
suppressPackageStartupMessages(library(prioritizr))
cost <- terra::rast(matrix(c(1, 1, 0.5, NA), ncol = 4))
features <- c(
  terra::rast(matrix(c(2, 2, 1, 0), ncol = 4)),
  terra::rast(matrix(c(10, 10, 10, 10), ncol = 4))
)
names(features) <- make.unique(names(features))
p <-
  problem(cost, features) %>%
  add_min_set_objective() %>%
  add_absolute_targets(c(2, 10)) %>%
  add_binary_decisions()
per <- function(f, n = 5) system.time(for (i in seq_len(n)) f())[["elapsed"]] / n

solvers <- c("add_gurobi_solver", "add_highs_solver", "add_cbc_solver",
  "add_cplex_solver", "add_rsymphony_solver", "add_lpsymphony_solver")
for (sv in solvers) {
  q <- tryCatch(do.call(sv, list(p, verbose = FALSE)), error = function(e) NULL)
  if (is.null(q)) { cat(sv, ": not available\n"); next }
  invisible(solve(q))
  cat(sprintf("%-24s %.3f s per solve()\n", sv, per(function() solve(q))))
}

q <- add_highs_solver(p, verbose = FALSE)
o <- compile(q)
cat(sprintf("\nhighs, compile():        %.3f s\n", per(function() compile(q))))
cat(sprintf("highs, run_checks=FALSE: %.3f s\n",
  per(function() solve(q, run_checks = FALSE))))
cat(sprintf("gc() alone:              %.3f s\n", per(function() gc(FALSE))))

tf <- tempfile()
Rprof(tf, interval = 0.01)
for (i in 1:20) solve(q)
Rprof(NULL)
sp <- summaryRprof(tf)$by.total
cat("\nprofile of 20 solve() calls (top entries by total time):\n")
print(head(sp[, c("total.time", "total.pct", "self.pct")], 10))
