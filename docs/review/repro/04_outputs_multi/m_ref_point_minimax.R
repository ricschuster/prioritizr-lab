# add_ref_point_approach(): the "max" rows built by
# rcpp_convert_ref_point_method() read mobj - w * sh <= 0, so minimizing
# mobj always gives 0 and the minimax stage has no effect; the result is the
# weighted-sum-of-shortfalls optimum, not the documented minimax optimum
source("env.R")
pu <- data.frame(
  id = 1:3, cost = c(1, 1, 1),
  a = c(10, 0, 4), b = c(0, 10, 4)
)
mk <- function(f) {
  p <- problem(pu, features = f, cost_column = "cost")
  p <- suppressMessages(add_max_utility_objective(p, budget = 1))
  add_binary_decisions(p)
}
mp <- multi_problem(obj_a = mk("a"), obj_b = mk("b")) %>%
  add_ref_point_approach(verbose = FALSE) %>%
  add_highs_solver(gap = 0, verbose = FALSE)
s <- suppressMessages(solve(mp, force = TRUE))
cat("selected unit(s):", which(s$solution_1 > 0.5), "\n")
print(attr(s, "objective"))
# brute force with the documented formula: best = (10, 10), worst = (0, 0)
# (select nothing), so s_o = 1 / 10 and r_o = best
for (k in 1:3) {
  v <- c(pu$a[k], pu$b[k])
  sh <- pmax(c(10, 10) - v, 0) / 10
  cat(sprintf("unit %d: max weighted shortfall %.2f, sum %.2f\n",
    k, max(sh), sum(sh)))
}
# compiled rows of the converted problem
o <- multi_compile(mp)
mo <- o$opt$copy()
mo <- prioritizr:::rcpp_convert_ref_point_method(
  mo$ptr, o$modelsense, o$obj, c(0.1, 0.1), c(10, 10), c(10, 10)
)
op <- prioritizr:::OptimizationProblem$new(ptr = mo$opt)
A <- as.matrix(op$A())
dimnames(A) <- list(op$row_ids(), op$col_ids())
print(cbind(A, sense = NA)[op$row_ids() == "max", , drop = FALSE])
cat("senses of max rows:", op$sense()[op$row_ids() == "max"], "\n")
