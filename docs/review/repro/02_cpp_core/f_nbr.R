suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
lock <- pu * 0; lock[45] <- 1
p <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.05) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE) %>%
  add_locked_in_constraints(lock)
adj <- adjacency_matrix(pu); cat("adjacency dims", dim(adj), " ncell", ncell(pu), " neighbours of cell 45:", sum(adj[45, ] > 0), "\n")
for (cl in c(TRUE, FALSE)) {
  s <- solve(p %>% add_neighbor_constraints(k = 2, clamp = cl), force = TRUE)
  v <- values(s, mat = FALSE); v[is.na(v)] <- 0
  cat("clamp =", cl, ": cell 45 selected:", v[45] > 0.5, " selected neighbours:", sum(adj[45, v > 0.5] > 0),
      " units selected:", sum(v), "\n")
}
