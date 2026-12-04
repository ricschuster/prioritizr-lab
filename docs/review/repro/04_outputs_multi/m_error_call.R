# error paths that pass a function as `call`, so the intended message is
# replaced by an rlang error about the `call` argument
source("env.R")
pu <- data.frame(id = 1:4, cost = c(1, 2, 3, 4), a = c(2, 3, 5, 7),
  b = c(1, 1, 1, 1))
# eval_ferrier_importance(): a `<=` target should give the message
# "all of the feature targets for `x` have a `>=` sense"
p <- problem(pu, features = c("a", "b"), cost_column = "cost") %>%
  add_min_set_objective() %>%
  add_manual_targets(data.frame(feature = c("a", "b"), type = "absolute",
    sense = c(">=", "<="), target = c(5, 4))) %>%
  add_binary_decisions()
r <- tryCatch(eval_ferrier_importance(p, data.frame(s = c(1, 1, 0, 0))),
  error = function(e) conditionMessage(e))
cat("eval_ferrier_importance with a <= target:\n  ", gsub("\n", " ", r), "\n")
