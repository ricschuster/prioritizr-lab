suppressMessages({library(prioritizr); library(Matrix)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
as_Matrix <- prioritizr:::as_Matrix
source(file.path(normalizePath("../../../../../prioritizr"), "tests", "testthat", "helper_ferrier_scores.R"))
code_sd <- internal_calculate_standard_dev
pop_sd  <- function(S, Q, n) sqrt(pmax(Q / n - (S / n)^2, 0))
samp_sd <- function(S, Q, n) sqrt(pmax((Q - S^2 / n) / (n - 1), 0))

# 1. algebra on a small vector (what the code sees: n values with sum S, sumsq Q)
x <- c(1, 2, 3, 4, 10); n <- length(x); S <- sum(x); Q <- sum(x^2)
cat("x =", x, "\n")
cat("code expr  sqrt(Q - S^2/n^2) =", code_sd(S, Q, n), "\n")
cat("population sd               =", pop_sd(S, Q, n), "\n")
cat("sample sd (sd())            =", sd(x), "\n")
cat("sqrt(n)*pop sd              =", sqrt(n) * pop_sd(S, Q, n), "\n")
cat("misplaced paren sqrt((Q-S^2/n)/n) =", sqrt((Q - S^2/n)/n), "\n")
y <- rep(5, 5)
cat("constant amounts 5x5: code =", code_sd(sum(y), sum(y^2), 5),
    " pop sd =", pop_sd(sum(y), sum(y^2), 5), "\n")

# 2. package vs oracle on a problem
set.seed(1)
npu <- 200; nf <- 5
rij <- matrix(rpois(nf * npu, 2) * rbinom(nf * npu, 1, 0.6), nrow = nf)
rownames(rij) <- paste0("f", 1:nf)
cost <- runif(npu)
p <- problem(cost, data.frame(id = 1:nf, name = rownames(rij)), rij_matrix = rij)
p <- p |>
  add_min_set_objective() |> add_absolute_targets(0.3 * rowSums(rij)) |>
  add_binary_decisions() |> add_highs_solver(verbose = FALSE)
s <- solve(p)
tg <- 0.3 * rowSums(rij)
pkg <- eval_ferrier_importance(p, s)
orc <- ferrier_scores_r(rij, tg, s)
cat("max |package - oracle| =", max(abs(as.matrix(pkg) - as.matrix(orc))), "\n")

# 3. oracle with a population sd
internal_calculate_standard_dev <- function(s, q, n) pop_sd(s, q, n)
fix <- ferrier_scores_r(rij, tg, s)
sel <- which(s > 0.5)
a <- as.matrix(orc)[sel, "total"]; b <- as.matrix(fix)[sel, "total"]
cat("n selected =", length(sel), "\n")
cat("current : range", range(a), " sd", sd(a), "\n")
cat("pop sd  : range", range(b), " sd", sd(b), "\n")
cat("Spearman rank cor =", cor(a, b, method = "spearman"),
    " top-10 overlap =", length(intersect(order(-a)[1:10], order(-b)[1:10])), "/10\n")
cat("per-feature current vs fixed (first 6 selected units):\n")
print(round(cbind(cur = a, fix = b)[1:6, ], 4))

# 4. heterogeneous features: rare/clumped vs common/even
set.seed(2)
rij <- rbind(
  rare   = rbinom(npu, 1, 0.05) * rlnorm(npu, 2, 1),
  common = rpois(npu, 20),
  patchy = rbinom(npu, 1, 0.3) * rexp(npu, 0.2),
  even   = runif(npu, 9, 11))
tg <- 0.3 * rowSums(rij)
p <- problem(cost, data.frame(id = 1:4, name = rownames(rij)), rij_matrix = rij)
p <- p |> add_min_set_objective() |> add_absolute_targets(tg) |>
  add_binary_decisions() |> add_highs_solver(verbose = FALSE)
s <- solve(p); sel <- which(s > 0.5)
internal_calculate_standard_dev <- code_sd; orc <- ferrier_scores_r(rij, tg, s)
internal_calculate_standard_dev <- function(s, q, n) pop_sd(s, q, n); fix <- ferrier_scores_r(rij, tg, s)
a <- as.matrix(orc)[sel, "total"]; b <- as.matrix(fix)[sel, "total"]
cat("\nheterogeneous: n selected =", length(sel), "\n")
cat("current sd of totals", sd(a), " fixed", sd(b), "\n")
cat("Spearman =", cor(a, b, method = "spearman"),
    " top-10 overlap =", length(intersect(order(-a)[1:10], order(-b)[1:10])), "/10\n")
cat("per-feature mean score, current:\n"); print(colMeans(as.matrix(orc)[sel, 1:4]))
cat("per-feature mean score, pop sd:\n"); print(colMeans(as.matrix(fix)[sel, 1:4]))
