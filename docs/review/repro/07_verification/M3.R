suppressPackageStartupMessages(library(prioritizr))
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
pu <- data.frame(id = 1:4, cost = 1, f1 = c(1,1,1,1), f2 = c(1,1,1,1), f3 = c(1,1,1,1))
for (sense in c("=", ">=", "<=")) {
  tg <- tibble::tibble(feature = c("f1","f2","f3"), zone = "zone_1", sense = sense,
                       type = "absolute", target = 2)
  p <- problem(pu, c("f1","f2","f3"), "cost") %>% add_manual_targets(tg[, -2])
  for (k in 0:4) {
    s <- data.frame(s = c(rep(1, k), rep(0, 4 - k)))
    r <- eval_target_coverage_summary(p, s, include_sense = TRUE)[1, ]
    cat(sprintf("sense %-2s target 2 held %d: met=%s abs_short=%g rel_short=%g\n",
      r$sense, k, r$met, r$absolute_shortfall, r$relative_shortfall))
  }
}
# also show eval_target_coverage_amount-like sibling if exists
