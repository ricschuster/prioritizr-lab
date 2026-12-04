suppressMessages({library(prioritizr); library(terra); library(sf)})
# zone x planning unit ordering and NA costs, through every planning unit format
pu_r <- get_sim_zones_pu_raster(); f <- get_sim_zones_features()
pu_r[[2]][c(5, 17, 40)] <- NA   # some units unavailable in zone 2 only
pu_s <- get_sim_zones_pu_polygons()
pu_s$cost_2[c(3, 9)] <- NA
mk <- function(p) p %>% add_min_set_objective() %>%
  add_absolute_targets(matrix(5, nrow = number_of_features(f), ncol = number_of_zones(f))) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0.1, verbose = FALSE)
check <- function(label, p, s, sol, cost) {
  sol <- unname(as.matrix(sol)); cost <- unname(as.matrix(cost))
  cat(sprintf("%-12s objective %.3f | sum(cost * solution) %.3f | NA pattern matches cost: %s | max units per row %d | selected where cost NA: %d\n",
    label, attr(s, "objective"), sum(cost * sol, na.rm = TRUE),
    all(is.na(sol) == is.na(cost)), max(rowSums(sol, na.rm = TRUE)),
    sum(sol[is.na(cost)] %in% 1)))
}
p <- mk(problem(pu_r, f)); s <- solve(p)
check("SpatRaster", p, s, values(s), values(pu_r))
p <- mk(problem(pu_s, f, cost_column = c("cost_1", "cost_2", "cost_3"))); s <- solve(p)
check("sf", p, s, st_drop_geometry(s)[, paste0("solution_1_zone_", 1:3)], st_drop_geometry(pu_s)[, c("cost_1", "cost_2", "cost_3")])
m <- as.matrix(st_drop_geometry(pu_s)[, c("cost_1", "cost_2", "cost_3")])
rij <- lapply(1:3, function(z) rij_matrix(pu_s, f[[z]]))
fd <- data.frame(id = seq_len(number_of_features(f)), name = feature_names(f))
p <- mk(problem(m, fd, rij_matrix = rij)); s <- solve(p)
check("matrix", p, s, s, m)
cat("sf solution columns:", paste(setdiff(names(s <- solve(mk(problem(pu_s, f, cost_column = c("cost_1", "cost_2", "cost_3"))))), names(pu_s)), collapse = ", "), "\n")
