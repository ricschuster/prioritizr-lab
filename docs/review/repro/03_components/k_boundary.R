# boundary_matrix(): raster vs polygon versions of the same grid, and polygon edge cases
source("env.R")
cmp <- function(r, lab) {
  b1 <- as.matrix(boundary_matrix(r))
  pol <- sf::st_as_sf(terra::as.polygons(r, aggregate = FALSE, na.rm = FALSE))
  b2 <- as.matrix(boundary_matrix(pol))
  cat(lab, ": xres", terra::xres(r), "yres", terra::yres(r), "\n")
  cat("  raster version, cell 1 row: ", b1[1, ], "\n")
  cat("  sf version,     cell 1 row: ", b2[1, ], "\n")
  cat("  max abs difference:", max(abs(b1 - b2)), "\n")
}
r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 2, ymin = 0, ymax = 20, crs = "local", vals = 1:4)
cmp(r, "a) 2x2 grid, cells 1 wide and 10 tall")
r2 <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0, ymax = 2, crs = "local", vals = 1:4)
cmp(r2, "b) 2x2 grid, cells 10 wide and 1 tall")
cat("terra version:", as.character(packageVersion("terra")), "\n")

sq <- function(x0, y0, w = 1, h = 1) sf::st_polygon(list(rbind(c(x0, y0), c(x0 + w, y0), c(x0 + w, y0 + h), c(x0, y0 + h), c(x0, y0))))
show <- function(g, lab) { x <- sf::st_sf(id = seq_along(g), geometry = sf::st_sfc(g, crs = 3857)); cat(lab, "\n"); print(as.matrix(boundary_matrix(x))) }
show(list(sq(0, 0), sq(1, 1)), "c) two squares touching at a corner")
show(list(sq(0, 0), sq(1, 0.5)), "d) two squares sharing half an edge")
show(list(sq(0, 0, 2, 2), sq(1, 0, 2, 2)), "e) two overlapping squares (overlap 1 x 2)")
hole <- sf::st_polygon(list(rbind(c(0,0),c(3,0),c(3,3),c(0,3),c(0,0)), rbind(c(1,1),c(1,2),c(2,2),c(2,1),c(1,1))))
show(list(hole, sq(1, 1)), "f) square with a hole, and the island filling it")
mp <- sf::st_multipolygon(list(list(rbind(c(0,0),c(1,0),c(1,1),c(0,1),c(0,0))), list(rbind(c(2,0),c(3,0),c(3,1),c(2,1),c(2,0)))))
show(list(mp, sq(1, 0)), "g) multipolygon (two unit squares) and the square between them")
