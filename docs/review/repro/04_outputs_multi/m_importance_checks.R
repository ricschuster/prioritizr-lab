# importance functions against brute force on a tiny problem, and the
# 0.505 values handed over from area 1
source("env.R")
pu <- data.frame(id = 1:6, cost = c(4, 3, 5, 2, 6, 3),
  a = c(1, 0, 1, 0, 1, 0), b = c(0, 1, 1, 0, 0, 1), c = c(1, 1, 0, 1, 0, 0))
p <- problem(pu, features = c("a", "b", "c"), cost_column = "cost") %>%
  add_min_set_objective() %>% add_absolute_targets(c(2, 2, 2)) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
s <- solve(p); sel <- s$solution_1
cat("solution:", sel, " cost", attr(s, "objective"), "\n")
# brute force: cheapest feasible set without unit i
X <- as.matrix(expand.grid(rep(list(0:1), 6)))
feas <- (X %*% pu$a >= 2) & (X %*% pu$b >= 2) & (X %*% pu$c >= 2)
cost <- X %*% pu$cost
base <- sum(pu$cost * sel)
rc <- sapply(seq_len(6), function(i) {
  if (sel[i] == 0) return(0)
  k <- feas & X[, i] == 0
  if (!any(k)) Inf else min(cost[k]) - base
})
r <- eval_replacement_importance(p, s[, "solution_1"], rescale = FALSE)
cat("replacement cost, prioritizr :", r$rc, "\n")
cat("replacement cost, brute force:", rc, "\n")
# rarity weighted richness by hand (documented formula, total units)
M <- as.matrix(pu[, c("a", "b", "c")])
rwr <- as.numeric(M %*% (1 / (apply(M, 2, max) * colSums(M)))) * (sel > 0)
cat("rwr, prioritizr :", eval_rare_richness_importance(p, s[, "solution_1"],
  rescale = FALSE)$rwr, "\n")
cat("rwr, by hand    :", rwr, "\n")
# rescale collapses equal or single values to the midpoint of c(0.01, 1)
cat("prioritizr:::rescale(c(3, 3), to = c(0.01, 1)):",
  prioritizr:::rescale(c(3, 3), to = c(0.01, 1)), "\n")
cat("prioritizr:::rescale(7, to = c(0.01, 1)):",
  prioritizr:::rescale(7, to = c(0.01, 1)), "\n")
