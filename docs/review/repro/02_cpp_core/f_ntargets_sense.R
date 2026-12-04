suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()[[1:2]]
f3 <- pu * 0 + 1; names(f3) <- "everywhere"   # 1 unit of feature 3 in every planning unit
f <- c(f, f3)
budget <- 0.15 * global(pu, "sum", na.rm = TRUE)[[1]]
run <- function(label, sense3, target3) {
  tg <- data.frame(feature = names(f), type = "absolute",
                   sense = c(">=", ">=", sense3), target = c(8, 3, target3))
  p <- problem(pu, f) %>% add_max_n_targets_met_objective(budget = budget) %>%
    add_manual_targets(tg) %>% add_binary_decisions() %>%
    add_highs_solver(gap = 0, verbose = FALSE)
  s <- solve(p, force = TRUE)
  h <- eval_feature_representation_summary(p, s)$absolute_held
  sprintf("%-40s units %2d, objective %g, held = %s", label,
    sum(values(s, mat = FALSE), na.rm = TRUE), attr(s, "objective"),
    paste(round(h, 2), collapse = " / "))
}
cat("targets: feature_1 >= 8, feature_2 >= 3, plus a target on feature 3\n")
cat(run("feature 3 >= 2.5 (control)", ">=", 2.5), "\n")
cat(run("feature 3 = 2.5 (cannot be met exactly)", "=", 2.5), "\n")
cat(run("feature 3 <= 0.5 (met only by 0 units)", "<=", 0.5), "\n")
