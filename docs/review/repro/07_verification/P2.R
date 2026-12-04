suppressPackageStartupMessages({library(prioritizr); library(Matrix)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
args <- commandArgs(TRUE)
which_solver <- if (length(args)) args[1] else "all"
n <- as.integer(Sys.getenv("NPU", "100000")); nf <- as.integer(Sys.getenv("NF", "300"))
set.seed(1)
pu <- data.frame(id = seq_len(n), cost = runif(n, 1, 100))
spp <- data.frame(id = seq_len(nf), name = paste0("f", seq_len(nf)))
rij <- rsparsematrix(nf, n, density = 0.02, rand.x = function(k) runif(k))
rij@x <- abs(rij@x)
p0 <- problem(pu$cost, spp, rij_matrix = rij) |>
  add_min_set_objective() |>
  add_relative_targets(0.3) |>
  add_binary_decisions()
run1 <- function(lbl, p) {
  t0 <- Sys.time()
  r <- tryCatch({
    s <- solve(p, force = TRUE, run_checks = FALSE)
    list(ok = TRUE, status = attr(s, "status"), obj = attr(s, "objective"),
         nsel = sum(s, na.rm = TRUE), nna = sum(is.na(s)),
         feas = {fr <- eval_target_coverage_summary(p, s); sum(!fr$met)})
  }, error = function(e) list(ok = FALSE, msg = conditionMessage(e)))
  cat(sprintf("== %s (%.1fs)\n", lbl, as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  str(r)
}
if (which_solver %in% c("all","highs"))
  run1("highs t=1 presolve=F", p0 |> add_highs_solver(gap = 0, time_limit = 1, presolve = FALSE, verbose = FALSE))
if (which_solver %in% c("all","cbc"))
  run1("cbc t=1 presolve=0", p0 |> add_cbc_solver(gap = 0, time_limit = 1, presolve = 0, verbose = FALSE))
if (which_solver %in% c("all","rsym"))
  run1("Rsymphony t=1", p0 |> add_rsymphony_solver(gap = 0, time_limit = 1, verbose = FALSE))
if (which_solver %in% c("all","lpsym"))
  run1("lpsymphony t=1", p0 |> add_lpsymphony_solver(gap = 0, time_limit = 1, verbose = FALSE))
if (which_solver %in% c("all","gurobi"))
  run1("gurobi t=1 (control)", p0 |> add_gurobi_solver(gap = 0, time_limit = 1, presolve = -1, verbose = FALSE))
