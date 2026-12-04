# eval_target_coverage_summary(): "=" targets that are not met are reported
# as met; also the error path when the solution is malformed
source("env.R")
pu <- data.frame(id = 1:4, cost = c(1, 2, 3, 4), a = c(2, 3, 5, 7),
  b = c(1, 1, 1, 1))
p <- problem(pu, features = c("a", "b"), cost_column = "cost") %>%
  add_min_set_objective() %>%
  add_manual_targets(data.frame(
    feature = c("a", "b"), type = "absolute", sense = c("=", "<="),
    target = c(10, 2)
  )) %>%
  add_binary_decisions()
sol <- data.frame(solution = c(1, 0, 0, 0))   # holds a = 2, b = 1
r <- eval_target_coverage_summary(p, sol, include_sense = TRUE)
print(as.data.frame(r[, c("feature", "sense", "met", "absolute_target",
  "absolute_held", "absolute_shortfall", "relative_shortfall")]))
cat("feature a: target = 10, held = 2, so `met` should be FALSE\n")
sol2 <- data.frame(solution = c(1, 1, 1, 1))  # a = 17 (above 10), b = 4
r2 <- eval_target_coverage_summary(p, sol2, include_sense = TRUE)
print(as.data.frame(r2[, c("feature", "sense", "met", "absolute_target",
  "absolute_held", "absolute_shortfall")]))
# error path: a solution with the wrong number of rows
cat("\nmalformed solution (3 rows):\n")
r3 <- tryCatch(eval_target_coverage_summary(p, data.frame(s = c(1, 0, 0))),
  error = function(e) e)
print(class(r3))
cat(conditionMessage(r3), "\n")
cat("same malformed solution, eval_feature_representation_summary():\n")
r4 <- tryCatch(eval_feature_representation_summary(p, data.frame(s = c(1, 0, 0))),
  error = function(e) e)
cat(conditionMessage(r4), "\n")
