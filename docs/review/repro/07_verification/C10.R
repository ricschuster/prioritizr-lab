suppressPackageStartupMessages(library(prioritizr))
stopifnot(as.character(packageVersion("prioritizr")) == "9.0.1.2")
set.seed(1)
# 3 PUs; PU1 holds f1 and f2 (both ">=" targets) but also lots of f3
pu <- data.frame(id = 1:3, cost = c(1, 1, 1),
  f1 = c(5, 0, 0), f2 = c(5, 0, 0), f3 = c(10, 1, 0))
feats <- c("f1", "f2", "f3")
mk <- function(sense3, t3, obj) {
  targs <- data.frame(feature = feats, type = "absolute",
    sense = c(">=", ">=", sense3), target = c(5, 5, t3))
  problem(pu, feats, cost_column = "cost") %>% obj %>%
    add_manual_targets(targs) %>% add_binary_decisions() %>%
    add_highs_solver(verbose = FALSE)
}
run <- function(lbl, p) {
  s <- solve(p, force = TRUE)
  r <- eval_target_coverage_summary(p, s[, "solution_1", drop = FALSE])
  cat(sprintf("%-38s sel=%s obj=%s met=%s held=%s\n", lbl,
    paste(s$solution_1, collapse = ""), format(attr(s, "objective")),
    paste(r$met, collapse = ","), paste(r$absolute_held, collapse = ",")))
}
nm <- function(p) add_max_n_targets_met_objective(p, budget = 3)
ms <- function(p) add_min_shortfall_objective(p, budget = 3)
ml <- function(p) add_min_largest_shortfall_objective(p, budget = 3)
for (o in list(list("max_n_targets_met", nm), list("min_shortfall", ms),
               list("min_largest_shortfall", ml))) {
  run(paste(o[[1]], "f3 >= 0 (control)"), mk(">=", 0, o[[2]]))
  run(paste(o[[1]], "f3 <= 3"), mk("<=", 3, o[[2]]))
  run(paste(o[[1]], "f3 = 5"), mk("=", 5, o[[2]]))
  run(paste(o[[1]], "f3 = 1"), mk("=", 1, o[[2]]))
}
# compiled rows for max_n_targets_met with f3 "="
o <- compile(mk("=", 5, nm)); print(as.matrix(o$A())); print(o$sense()); print(o$rhs())
