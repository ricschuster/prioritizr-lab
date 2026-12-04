suppressMessages({library(prioritizr); library(Matrix)})
# pure-R port of src/rcpp_ferrier_score.cpp with a switchable standard deviation
adj_ps <- function(n, ps) if (ps > n / 2) sqrt(n - ps) / ps else sqrt(ps) / ps
sd_cpp <- function(s, ss, n) sqrt(ss - ((s^2) / n) / n)   # line 101 as written
sd_pop <- function(s, ss, n) sqrt(max((ss - (s^2) / n) / n, 0))  # population SD
irrep <- function(n_pu, ps, a, t, s, ss, sdf) {
  mult <- n_pu / (n_pu - 1); wi <- ps / n_pu; we <- 1 - wi
  s <- (s - a) * mult; ss <- (ss - a^2) * mult; m <- s / n_pu
  sd <- sdf(s, ss, n_pu)
  tail <- function(mt, asd, zero_if) if (zero_if) 0 else if (asd < 1e-11) as.numeric(m >= mt) else 1 - pnorm((mt - m) / asd)
  rem <- tail(t / (ps - 1), sd * adj_ps(n_pu - 1, ps - 1), (s - a) < t)
  inc <- if (a >= t) 1 else tail((t - a) / (ps - 1), sd * adj_ps(n_pu - 1, ps - 1), FALSE)
  exc <- tail(t / ps, sd * adj_ps(n_pu - 1, ps), (s - a) < t)
  if (abs(inc + exc) < 1e-15) return(0)
  if (abs(inc) < 1e-15 && a > 1e-11) inc <- 1
  if (abs(inc + exc) < 1e-15) 0 else ((inc - rem) * wi) / (inc * wi + exc * we)
}
scores <- function(rij, targets, sel, sdf) {
  ref <- matrix(0, nrow(rij), ncol(rij))
  for (j in sel) for (i in seq_len(nrow(rij))) if (rij[i, j] != 0)
    ref[i, j] <- irrep(ncol(rij), length(sel), rij[i, j], targets[i], sum(rij[i, ]), sum(rij[i, ]^2), sdf)
  ref
}
cpp_scores <- function(rij, targets, sel) {
  out <- sparseMatrix(i = 1, j = 1, x = 0, dims = dim(rij)); out[, sel] <- 1; out <- drop0(out * rij)
  as.matrix(prioritizr:::rcpp_ferrier_score(rij, targets, length(sel), out))
}

# 1. constant data: every unit holds 1 unit of the feature, so the spread is 0
n_pu <- 100
s <- (n_pu - 1) * n_pu / (n_pu - 1); ss <- s     # sums after the code's leave-one-out and mult
cat(sprintf("constant amounts, n_pu = %d: line 101 'stdev' = %.3f, population SD = %.3f\n",
  n_pu, sd_cpp(s, ss, n_pu), sd_pop(s, ss, n_pu)))

# 2. effect on scores: random data as in f_ferrier.R
set.seed(1)
n_f <- 4; n_pu <- 30
rij <- as(rsparsematrix(n_f, n_pu, density = 0.6, rand.x = function(n) runif(n, 1, 10)), "dgCMatrix")
targets <- c(0.1, 0.3, 0.5, 0.3) * rowSums(rij)
sel <- 1:12
cpp <- cpp_scores(rij, targets, sel)
a <- scores(rij, targets, sel, sd_cpp)
b <- scores(rij, targets, sel, sd_pop)
cat("port matches C++ (max abs diff):", signif(max(abs(cpp - a)), 3), "\n")
cat("total score per feature, as written:     ", round(rowSums(a), 3), "\n")
cat("total score per feature, population SD:  ", round(rowSums(b), 3), "\n")
cat("largest change in a single score:", round(max(abs(a - b)), 3), "\n")
