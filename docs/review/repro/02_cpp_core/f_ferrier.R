suppressMessages({library(prioritizr); library(Matrix)})
# pure-R port of src/rcpp_ferrier_score.cpp, element by element
adj_ps <- function(n, ps) if (ps > n / 2) sqrt(n - ps) / ps else sqrt(ps) / ps
irrep <- function(n_pu, ps, a, t, s, ss) {
  mult <- n_pu / (n_pu - 1); wi <- ps / n_pu; we <- 1 - wi
  s <- (s - a) * mult; ss <- (ss - a^2) * mult; m <- s / n_pu
  sd <- sqrt(ss - ((s^2) / n_pu) / n_pu)
  tail <- function(mt, asd, zero_if) if (zero_if) 0 else if (asd < 1e-11) as.numeric(m >= mt) else 1 - pnorm((mt - m) / asd)
  rem <- tail(t / (ps - 1), sd * adj_ps(n_pu - 1, ps - 1), (s - a) < t)
  inc <- if (a >= t) 1 else tail((t - a) / (ps - 1), sd * adj_ps(n_pu - 1, ps - 1), FALSE)
  exc <- tail(t / ps, sd * adj_ps(n_pu - 1, ps), (s - a) < t)
  if (abs(inc + exc) < 1e-15) return(0)
  if (abs(inc) < 1e-15 && a > 1e-11) inc <- 1
  if (abs(inc + exc) < 1e-15) 0 else ((inc - rem) * wi) / (inc * wi + exc * we)
}
set.seed(1)
n_f <- 4; n_pu <- 30
rij <- rsparsematrix(n_f, n_pu, density = 0.6, rand.x = function(n) runif(n, 1, 10))
rij <- as(rij, "dgCMatrix")
targets <- c(0, 0.3, 0, 0.3) * rowSums(rij)   # features 1 and 3 have zero targets -> scores of 0
sel <- 1:12
out <- sparseMatrix(i = 1, j = 1, x = 0, dims = dim(rij)); out[, sel] <- 1; out <- drop0(out * rij)
cpp <- as.matrix(prioritizr:::rcpp_ferrier_score(rij, targets, length(sel), out))
ref <- matrix(0, n_f, n_pu)
for (j in sel) for (i in seq_len(n_f)) if (rij[i, j] != 0)
  ref[i, j] <- irrep(n_pu, length(sel), rij[i, j], targets[i], sum(rij[i, ]), sum(rij[i, ]^2))
bad <- which(abs(cpp - ref) > 1e-9, arr.ind = TRUE)
cat("entries:", sum(ref != 0 | cpp != 0), " mismatches:", nrow(bad), "\n")
if (nrow(bad)) print(head(cbind(bad, cpp = cpp[bad], ref = ref[bad], rij = as.matrix(rij)[bad]), 8))
