# rij_matrix() / fast_extract() edge cases
source("env.R")
pu_pol <- get_sim_pu_polygons(); f <- get_sim_features()
cat("a) rij_matrix(sf, single-layer raster, memory = TRUE):\n")
print(tryCatch(dim(rij_matrix(pu_pol[1:5, ], f[[1]], memory = TRUE)), error = function(e) conditionMessage(e)))
cat("   two layers, memory = TRUE: "); print(dim(rij_matrix(pu_pol[1:5, ], f[[1:2]], memory = TRUE)))
cat("b) which branch rij_matrix(SpatRaster) takes:\n")
pu <- get_sim_pu_raster()
for (mm in list(TRUE, FALSE, NA)) {
  used_values <- FALSE
  trace(terra::values, function(...) used_values <<- TRUE, print = FALSE, where = asNamespace("terra"))
  m <- suppressMessages(rij_matrix(pu, f, memory = mm))
  untrace(terra::values, where = asNamespace("terra"))
  cat("   memory =", mm, ": whole raster read with terra::values():", used_values, "\n")
}
cat("c) line planning unit crossing one NA cell of a feature layer:\n")
r <- terra::rast(nrows = 1, ncols = 4, xmin = 0, xmax = 4, ymin = 0, ymax = 1, crs = "local", vals = c(1, 1, NA, 1))
ln <- sf::st_sf(id = 1:2, geometry = sf::st_sfc(
  sf::st_linestring(rbind(c(0.1, 0.5), c(3.9, 0.5))),   # crosses cells 1 to 4 (cell 3 NA)
  sf::st_linestring(rbind(c(0.1, 0.5), c(1.9, 0.5))),   # cells 1 and 2 only
  crs = sf::st_crs(r)))
pl <- sf::st_sf(id = 1:2, geometry = sf::st_sfc(
  sf::st_polygon(list(rbind(c(0, 0), c(4, 0), c(4, 1), c(0, 1), c(0, 0)))),
  sf::st_polygon(list(rbind(c(0, 0), c(2, 0), c(2, 1), c(0, 1), c(0, 0)))),
  crs = sf::st_crs(r)))
cat("   lines,    fun = sum :", fast_extract(r, ln, "sum"), "\n")
cat("   polygons, fun = sum :", fast_extract(r, pl, "sum"), "\n")
cat("   lines via rij_matrix:", as.matrix(rij_matrix(ln, r))[1, ], "\n")
cat("d) line touching a cell only along its edge counts the whole cell:\n")
ln2 <- sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_linestring(rbind(c(0.1, 1), c(1.9, 1))), crs = sf::st_crs(r)))
r2 <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 2, ymin = 0, ymax = 2, crs = "local", vals = c(10, 10, 1, 1))
cat("   line along the boundary between the rows, sum:", fast_extract(r2, ln2, "sum"), "\n")
