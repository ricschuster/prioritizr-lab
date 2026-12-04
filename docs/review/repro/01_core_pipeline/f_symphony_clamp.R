# Mechanism of the binary clamp in the Rsymphony and lpsymphony wrappers
# (R/add_rsymphony_solver.R:164-168, R/add_lpsymphony_solver.R:175-179),
# copied verbatim onto a made-up solver output.
# Columns 1-4 are binary planning unit variables; columns 5-8 are continuous
# auxiliary variables (for example shortfall amounts or boundary variables).
types <- c(rep("B", 4), rep("C", 4))
solution <- c(1.0000001, 0, 1, 0,   7.5, 3.2, 12.0, 0.4)
x <- list(solution = solution)
b <- which(types == "B")
if (any(x$solution[b] > 1)) {
  if (max(x$solution[b]) < 1.01) {
    x$solution[x$solution[b] > 1] <- 1
  }
}
cat("before:", solution, "\n")
cat("after: ", x$solution, "\n")
cat("changed positions:", which(x$solution != solution), "\n")
# the logical index has length 4 and is recycled over all 8 values,
# so column 5 (continuous, 7.5) is also set to 1
