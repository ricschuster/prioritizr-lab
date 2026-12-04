suppressPackageStartupMessages({library(prioritizr); library(terra)})
d <- terra::rast(matrix(c(NA, 2:9), ncol = 3), ext = terra::ext(0, 6, 0, 3))
print(res(d)); print(crs(d) == "")
x <- boundary_matrix(d)
y <- boundary_matrix(sf::st_as_sf(terra::as.polygons(d)))
y <- rbind(0, cbind(0, y))
print(all(x == y)); print(as.matrix(x)[2:4, 2:6]); print(as.matrix(y)[2:4, 2:6])
cat("cell -> value:\n"); print(cbind(cell = 1:9, value = values(d)[, 1]))
p <- sf::st_as_sf(terra::as.polygons(d)); cat("polygon order (value):", p[[1]], "\n")
# cell-ordered comparison
d2 <- d; values(d2) <- 1:9
y2 <- boundary_matrix(sf::st_as_sf(terra::as.polygons(d2, aggregate = FALSE)))
cat("cell-ordered sf vs raster equal (excluding NA cell 1):", all(as.matrix(x)[-1, -1] == as.matrix(y2)[-1, -1]), "\n")
print(as.matrix(y2)[2:4, 2:6])
