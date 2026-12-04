suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
fz <- f[[1:3]]; fz[[3]] <- fz[[3]] * 0   # last feature: zero everywhere
names(fz) <- c("a", "b", "zero")
budget <- global(pu, "sum", na.rm = TRUE)[[1]] * 0.3
p1 <- problem(pu, f[[4:5]]) %>% add_min_shortfall_objective(budget) %>%
  add_relative_targets(0.45) %>% add_binary_decisions()
p2 <- problem(pu, fz) %>% add_min_set_objective() %>%
  add_relative_targets(0.2) %>% add_binary_decisions()
# reference: p1 optimum
s1 <- solve(p1 %>% add_highs_solver(verbose = FALSE))
o1 <- eval_feature_representation_summary(p1, s1)
sf1 <- sum(pmax(0, 0.45 * o1$total_amount - o1$absolute_held) / (0.45 * o1$total_amount))
cat("p1 optimal shortfall objective:", sf1, "\n")
mp <- multi_problem(obj1 = p1, obj2 = p2) %>%
  add_hier_approach(rel_tol = 0.01, priority = c(2, 1), verbose = FALSE) %>%
  add_highs_solver(verbose = FALSE)
s <- solve(mp)
o <- eval_feature_representation_summary(p1, s)
sf <- sum(pmax(0, 0.45 * o$total_amount - o$absolute_held) / (0.45 * o$total_amount))
cat("hierarchical solution, obj1 shortfall:", sf, " allowed max:", sf1 * 1.01, "\n")
cat("selected cost:", global(s * pu, "sum", na.rm = TRUE)[[1]], " budget:", budget, "\n")
