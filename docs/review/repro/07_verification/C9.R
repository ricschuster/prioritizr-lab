suppressPackageStartupMessages({library(prioritizr); library(Matrix); library(igraph)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(9)
solve_it <- function(cost, feat, target, adj, locked = NULL, fc = FALSE) {
  pu <- data.frame(id = seq_along(cost), cost = cost, f1 = feat)
  p <- problem(pu, features = "f1", cost_column = "cost") |>
    add_min_set_objective() |> add_absolute_targets(target) |>
    add_binary_decisions() |> add_default_solver(gap = 0, verbose = FALSE)
  p <- if (fc) add_feature_contiguity_constraints(p, data = adj) else add_contiguity_constraints(p, data = adj)
  if (!is.null(locked)) p <- add_locked_in_constraints(p, locked)
  s <- tryCatch(suppressMessages(suppressWarnings(solve(p, force = TRUE, run_checks = FALSE))), error = function(e) {message("ERR: ", conditionMessage(e)); NULL})
  if (is.null(s)) return(NA)
  sum(cost[s$solution_1 > 0.5])
}
brute <- function(cost, feat, target, adj, locked = NULL) {
  n <- length(cost); g <- graph_from_adjacency_matrix(as.matrix(adj), mode = "undirected")
  best <- Inf
  for (m in 1:(2^n - 1)) {
    sel <- which(bitwAnd(m, 2^(0:(n-1))) > 0)
    if (!all(locked %in% sel) || sum(feat[sel]) < target) next
    if (components(induced_subgraph(g, sel))$no != 1) next
    best <- min(best, sum(cost[sel]))
  }
  best
}
# 1. Line in the order 2 - 1 - 3, units 2 and 3 locked in
adj <- sparseMatrix(i = c(1,2,1,3), j = c(2,1,3,1), x = 1, dims = c(3,3))
cat("line 2-1-3 locked {2,3}: brute =", brute(c(1,1,1), c(1,1,1), 1, adj, c(2,3)),
    " solve =", solve_it(c(1,1,1), c(1,1,1), 1, adj, c(2,3)), "\n")
cat("  feature contiguity variant: solve =", solve_it(c(1,1,1), c(1,1,1), 1, adj, c(2,3), fc = TRUE), "\n")
# 2. 3x3 grid row-major, U shape: feature only in 7 and 9, center/bottom middle expensive
g <- make_lattice(c(3,3)); adjg <- as_adjacency_matrix(g, sparse = TRUE) * 1
cost <- c(1,1,1, 1,100,1, 1,100,1); feat <- c(0,0,0,0,0,0,1,0,1)
cat("3x3 U case: brute =", brute(cost, feat, 2, adjg), " solve =", solve_it(cost, feat, 2, adjg),
    " fc solve =", solve_it(cost, feat, 2, adjg, fc = TRUE), "\n")
# 3. random trials on random graphs with random unit orderings
res <- t(replicate(60, {
  n <- 8; gg <- sample_gnp(n, 0.3); while (!is_connected(gg)) gg <- sample_gnp(n, 0.3)
  a <- as_adjacency_matrix(gg, sparse = TRUE) * 1
  cost <- round(runif(n, 1, 10)); feat <- rpois(n, 1); tg <- max(1, floor(sum(feat) / 2))
  c(brute(cost, feat, tg, a), solve_it(cost, feat, tg, a))
}))
cat("random n=8 graphs: trials =", nrow(res), " solve worse than brute =", sum(res[,2] > res[,1] + 1e-6, na.rm = TRUE),
    " solve infeasible but brute feasible =", sum(is.na(res[,2]) & is.finite(res[,1])),
    " solve better than brute (would mean disconnected) =", sum(res[,2] < res[,1] - 1e-6, na.rm = TRUE), "\n")
print(head(res[res[,2] > res[,1] | is.na(res[,2]), , drop = FALSE]))
