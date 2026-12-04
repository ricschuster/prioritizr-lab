suppressPackageStartupMessages({library(prioritizr); library(Matrix)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(42)
n <- 10
pu <- data.frame(id = 1:n, cost = round(runif(n, 1, 10), 1))
nf <- 3
spp <- data.frame(id = 1:nf, name = paste0("f", 1:nf))
rij <- expand.grid(pu = 1:n, species = 1:nf)
rij$amount <- round(runif(nrow(rij), 0, 5), 1)
p <- problem(pu, spp, cost_column = "cost", rij = rij) %>%
  add_min_set_objective() %>% add_relative_targets(0.3) %>%
  add_binary_decisions()
o <- compile(p)
A <- as.matrix(o$A()); rhs <- o$rhs(); sense <- o$sense(); obj <- o$obj()
cat("n vars:", ncol(A), "\n")
## enumerate all binary vectors
X <- as.matrix(expand.grid(rep(list(0:1), n)))
feas <- function(X, A, sense, rhs) {
  ax <- X %*% t(A); ok <- rep(TRUE, nrow(X))
  for (r in seq_along(rhs)) ok <- ok & switch(sense[r],
    ">=" = ax[, r] >= rhs[r] - 1e-9, "<=" = ax[, r] <= rhs[r] + 1e-9,
    "=" = abs(ax[, r] - rhs[r]) < 1e-9)
  ok
}
f <- feas(X, A, sense, rhs); objv <- drop(X %*% obj)
cat("feasible vectors:", sum(f), "of", nrow(X), "\n")
ord <- order(objv[f]); bf <- X[f, , drop = FALSE][ord, ]; bfo <- objv[f][ord]
cat("brute-force 6 best objectives:", head(bfo, 6), "\n")

## what does the cut exclude? apply rcpp_forbid_solution on a fresh compiled problem
s1 <- bf[1, ]
o2 <- compile(p)
prioritizr:::rcpp_forbid_solution(o2$ptr, as.integer(s1))
A2 <- as.matrix(o2$A()); r <- nrow(A2)
cat("cut row coefs:", A2[r, ], " sense:", o2$sense()[r], " rhs:", o2$rhs()[r], "\n")
cut_ok <- drop(X %*% A2[r, ]) <= o2$rhs()[r] + 1e-9
canon_ok <- (drop(X %*% (2 * s1 - 1)) <= sum(s1) - 1)
cat("|S| =", sum(s1), "\n")
cat("vectors excluded by prioritizr cut:", sum(!cut_ok), " by canonical no-good:", sum(!canon_ok), "\n")
cat("feasible vectors excluded by prioritizr cut:", sum(!cut_ok & f), " canonical:", sum(!canon_ok & f), "\n")
## check: prioritizr cut excludes exactly x with sum_{i in S} x_i > (|S|-1)/2
k <- drop(X %*% s1)
cat("cut == [overlap with S <= floor((|S|-1)/2)]:", all(cut_ok == (k <= floor((sum(s1) - 1) / 2))), "\n")

## true sequential next-best under canonical cuts (brute force)
seqbf <- function(m) {
  ok <- f; out <- c()
  for (j in seq_len(m)) {
    idx <- which(ok); b <- idx[which.min(objv[idx])]; out <- c(out, objv[b])
    xs <- X[b, ]; ok <- ok & (drop(X %*% (2 * xs - 1)) <= sum(xs) - 1)
  }
  out
}
cat("brute force canonical-cut sequence objs:", seqbf(5), "\n")
## and simulate the prioritizr cut sequence by brute force
seqpr <- function(m) {
  ok <- f; out <- c()
  for (j in seq_len(m)) {
    idx <- which(ok); if (!length(idx)) break
    b <- idx[which.min(objv[idx])]; out <- c(out, objv[b])
    xs <- X[b, ]; ok <- ok & (drop(X %*% (2 * xs)) <= sum(xs) - 1)
  }
  out
}
cat("brute force prioritizr-cut sequence objs:", seqpr(5), "\n")

## actual add_cuts_portfolio
for (sv in c("highs", "gurobi", "rcbc")) {
  pp <- p %>% add_cuts_portfolio(5, verbose = FALSE)
  pp <- switch(sv, highs = add_highs_solver(pp, gap = 0, verbose = FALSE),
    gurobi = add_gurobi_solver(pp, gap = 0, verbose = FALSE),
    rcbc = add_cbc_solver(pp, gap = 0, verbose = FALSE))
  s <- solve(pp, force = TRUE)
  objs <- sapply(s[grepl("^solution_", names(s))], function(z) sum(z * pu$cost))
  cat(sv, "portfolio n =", length(objs), " objs:", round(objs, 2), "\n")
  m <- as.matrix(s[, grepl("^solution_", names(s))])
  cat(sv, " selections:", apply(m, 2, function(z) paste(which(z > 0.5), collapse = ",")), "\n")
}
