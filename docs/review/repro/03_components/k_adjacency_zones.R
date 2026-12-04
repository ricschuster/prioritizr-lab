# adjacency_matrix() on a multi-layer raster drops cells that are NA in any
# layer, although planning units are cells that are non-NA in at least one
# layer; also boundary_matrix() on a single-row raster, and contiguity with an
# empty zone
source("env.R")
mk <- function(v) terra::rast(nrows = 1, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 1, crs = "local", vals = v)
cost <- c(mk(c(1, 1, 1, 1, 1)), mk(c(1, 1, NA, 1, 1)))
names(cost) <- c("z1", "z2")
cat("a) adjacency_matrix of a 1 x 5 two-layer raster, cell 3 NA in layer 2 only:\n")
print(as.matrix(adjacency_matrix(cost)))
cat("   planning unit indices of a problem with this cost raster: ")
f1 <- mk(c(1, 0, 0, 0, 1)); f2 <- mk(c(0, 0, 0, 0, 0.5))
fz <- zones(z1 = c(f1), z2 = c(f2), feature_names = "a")
base <- problem(cost, fz) %>% add_min_set_objective() %>%
  add_absolute_targets(matrix(c(2, 0), nrow = 1)) %>% add_binary_decisions() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
cat(base$planning_unit_indices(), "\n")
cat("b) boundary_matrix of the same raster (single row):\n")
print(tryCatch(boundary_matrix(cost[[1]]), error = function(e) conditionMessage(e)))
cat("   boundary_matrix of a single-column raster:\n")
print(tryCatch(boundary_matrix(terra::rast(nrows = 3, ncols = 1, crs = "local", vals = 1:3)), error = function(e) conditionMessage(e)))
z10 <- matrix(c(1, 0, 0, 0), 2)
sol <- function(p) {
  s <- tryCatch(suppressWarnings(solve(p, force = TRUE)), error = function(e) NULL)
  if (is.null(s)) return("no solution (infeasible)")
  paste("zone 1 =", paste(terra::values(s[[1]])[, 1], collapse = " "), "; zone 2 =", paste(terra::values(s[[2]])[, 1], collapse = " "), "; cost", attr(s, "objective"))
}
cat("c) contiguity in zone 1 only (zones = diag(c(1, 0))), default adjacency: ",
  sol(base %>% add_contiguity_constraints(zones = z10)), "\n")
cat("d) same, adjacency from layer 1 passed as data:                       ",
  sol(base %>% add_contiguity_constraints(zones = z10, data = adjacency_matrix(cost[[1]]))), "\n")
cat("e) contiguity in both zones (default zones), adjacency from layer 1:   ",
  sol(base %>% add_contiguity_constraints(data = adjacency_matrix(cost[[1]]))), "\n")
cat("f) as e but zone 2 must hold 0.5 of feature a:                          ",
  sol(problem(cost, fz) %>% add_min_set_objective() %>%
    add_absolute_targets(matrix(c(1, 0.5), nrow = 1)) %>% add_binary_decisions() %>%
    add_highs_solver(gap = 0, verbose = FALSE) %>%
    add_contiguity_constraints(data = adjacency_matrix(cost[[1]]))), "\n")
