suppressMessages({library(prioritizr); library(Matrix)})
# data.frame planning units with features as columns: problem() builds each
# zone's rij matrix through a dense n_features x n_pu matrix
set.seed(1)
tm <- function(expr) { g <- gc(reset = TRUE); t <- system.time(expr, gcFirst = FALSE)[[3]]
  c(sec = t, peak_mb = sum(gc()[, 6]) ) }
for (n_pu in c(1e5, 4e5)) {
  n_f <- 100
  d <- data.frame(id = seq_len(n_pu), cost = runif(n_pu))
  for (j in seq_len(n_f)) d[[paste0("f", j)]] <- rbinom(n_pu, 1, 0.02) * runif(n_pu)
  fn <- paste0("f", seq_len(n_f))
  a <- tm(p <- problem(d, fn, cost_column = "cost"))
  # same rij built sparse, column by column
  b <- tm({
    m <- as.matrix(d[, fn])
    nz <- which(m != 0, arr.ind = TRUE)
    r2 <- sparseMatrix(i = nz[, 2], j = nz[, 1], x = m[nz], dims = c(n_f, n_pu))
  })
  cat(sprintf("n_pu %g, %d features (2%% nonzero): problem() %.1f s, peak %.0f MB | sparse build %.1f s, peak %.0f MB | identical rij: %s\n",
    n_pu, n_f, a[1], a[2], b[1], b[2],
    isTRUE(all.equal(unname(p$data$rij_matrix[[1]]), r2, check.attributes = FALSE))))
}
