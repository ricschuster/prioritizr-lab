# P15 spot check: problem() with features given as columns of a data.frame
# (R/problem.R:700-706 at e128ed9f) builds each zone's rij matrix by
# t(as.matrix(...)) and then coerces the dense matrix to sparse.
# This script times that step and its peak memory at increasing sizes,
# compares it to a direct sparse construction (checked identical), and
# compares both to the memory of the input data.frame itself and to the
# whole problem() call. The sf method (:1246-1251) uses the same code.
# Run: R_LIBS=<lib with prioritizr e128ed9f> Rscript P15.R
suppressPackageStartupMessages({library(prioritizr); library(Matrix)})
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")

mb <- function(bytes) round(bytes / 2^20)
# peak R heap (MB) used while evaluating expr, above the baseline
peak <- function(expr) {
  gc(reset = TRUE); base <- sum(gc()[, 2])
  t <- system.time(val <- force(expr))[["elapsed"]]
  list(val = val, t = t, mb = sum(gc()[, 6]) - base)
}

# copy of the package code for one zone (R/problem.R:701-705)
dense_way <- function(x, idx, z) {
  r <- t(as.matrix(x[idx, z, drop = FALSE]))
  r[is.na(r)] <- 0
  rownames(r) <- z
  colnames(r) <- NULL
  methods::as(r, "sparseMatrix")
}
# sparse construction of the same matrix, one column at a time
sparse_way <- function(x, idx, z) {
  ii <- list(); jj <- list(); xx <- list()
  for (k in seq_along(z)) {
    v <- x[[z[k]]][idx]
    j <- which(!is.na(v) & v != 0)
    ii[[k]] <- rep.int(k, length(j)); jj[[k]] <- j; xx[[k]] <- v[j]
  }
  Matrix::sparseMatrix(
    i = unlist(ii), j = unlist(jj), x = as.numeric(unlist(xx)),
    dims = c(length(z), length(idx)), dimnames = list(z, NULL)
  )
}

set.seed(1)
nf <- 50; density <- 0.1
for (n in c(1e4, 1e5, 5e5, 1e6)) {
  x <- data.frame(id = seq_len(n), cost = runif(n))
  for (k in seq_len(nf)) {
    v <- numeric(n); s <- sample.int(n, n * density); v[s] <- runif(length(s))
    x[[paste0("f", k)]] <- v
  }
  z <- paste0("f", seq_len(nf)); idx <- seq_len(n)
  d <- peak(dense_way(x, idx, z))
  s <- peak(sparse_way(x, idx, z))
  p <- peak(problem(x, z, cost_column = "cost"))
  same <- identical(d$val, s$val) &&
    identical(p$val$data$rij_matrix[[1]], d$val)
  cat(sprintf(paste(
    "n=%7d f=%d input=%4.0f MB | dense: %5.2fs peak %5.0f MB | sparse: %5.2fs",
    "peak %4.0f MB | whole problem(): %5.2fs peak %5.0f MB | identical=%s\n"),
    n, nf, mb(object.size(x)), d$t, d$mb, s$t, s$mb, p$t, p$mb, same))
  rm(x, d, s, p); invisible(gc())
}
