suppressPackageStartupMessages({library(prioritizr)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
pu <- data.frame(id = 1:4, cost = c(1, 2, 3, 4))
spp <- data.frame(id = 1:3, name = c("a", "b", "c"))
rij <- data.frame(pu = rep(1:4, 3), species = rep(1:3, each = 4), amount = rep(c(1, 5, 50), each = 4))
p <- problem(pu, spp, cost_column = "cost", rij = rij)
f <- function(cap) tryCatch({
  q <- add_auto_targets(p, method = spec_interp_absolute_targets(
    rare_absolute_threshold = 5, rare_relative_target = 1, rare_absolute_target = NA,
    rare_method = "max", common_absolute_threshold = 100, common_relative_target = 0.1,
    common_absolute_target = 15, common_method = "max", cap_absolute_target = cap,
    interp_method = "linear"))
  q$feature_targets()$value}, error = function(e) paste("ERR:", conditionMessage(e)))
cat("cap = NA (logical):", f(NA), "\n")
cat("cap = NA_real_:   ", f(NA_real_), "\n")
cat("cap = 1e6:        ", f(1e6), "\n")
