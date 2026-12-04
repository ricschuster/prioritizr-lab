suppressMessages({library(prioritizr); library(Matrix)})
# time rcpp_connectivity() (used by eval_connectivity_summary()) on a rook
# adjacency matrix against a plain O(nnz) sum over the nonzero entries
set.seed(1)
for (side in c(50, 100, 141)) {
  n <- side^2
  r <- terra::rast(nrows = side, ncols = side, vals = 1, crs = "local",
                   extent = terra::ext(0, side, 0, side))
  m <- as(adjacency_matrix(r), "generalMatrix")
  sol <- matrix(rbinom(n, 1, 0.5), ncol = 1)
  t1 <- system.time(v1 <- prioritizr:::rcpp_connectivity(list(list(m)), sol))[["elapsed"]]
  t2 <- system.time(v2 <- sum(m@x * sol[m@i + 1] * sol[rep(seq_len(ncol(m)), diff(m@p))]))[["elapsed"]]
  cat(sprintf("n_pu %6d nnz %6d: rcpp_connectivity %.2fs, nonzero sum %.3fs, values %g vs %g\n",
    n, length(m@x), t1, t2, v1, v2))
}
