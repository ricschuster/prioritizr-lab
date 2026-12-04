suppressPackageStartupMessages({library(prioritizr); library(terra); library(sf)})
cat("prioritizr", as.character(packageVersion("prioritizr")), " terra", as.character(packageVersion("terra")), "\n")
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
# 2 rows x 3 cols, cells 1 wide (x) by 10 tall (y)
r <- rast(nrows = 2, ncols = 3, xmin = 0, xmax = 3, ymin = 0, ymax = 20, crs = "EPSG:32610")
values(r) <- 1:6
cat("res:", res(r), "\n")
# which cells does terra call lr / ud neighbours?
lr <- matrix(c(0, 1, 0, 0, 0, 0, 0, 1, 0), 3, 3)
ud <- matrix(c(0, 0, 0, 1, 0, 1, 0, 0, 0), 3, 3)
cat("lr pairs from cell 2:\n"); print(adjacent(r, 2, pairs = TRUE, directions = lr))
cat("ud pairs from cell 2:\n"); print(adjacent(r, 2, pairs = TRUE, directions = ud))
bm_r <- boundary_matrix(r)
ply <- st_as_sf(as.polygons(r, aggregate = FALSE))
bm_p <- boundary_matrix(ply)
show <- function(m) print(round(as.matrix(m), 3))
cat("raster bm:\n"); show(bm_r)
cat("sf bm:\n"); show(bm_p)
cat("max abs diff:", max(abs(as.matrix(bm_r) - as.matrix(bm_p))), "\n")
# effect on a penalty: select cells 1,2 (horizontal pair) vs 1,4 (vertical pair)
for (s in list(c(1,2), c(1,4))) {
  x <- numeric(6); x[s] <- 1
  cat("cells", s, " raster boundary", as.numeric(t(x) %*% bm_r %*% x), "")
  # prioritizr total perimeter of selection = sum diag - 2*shared
  per <- function(m) sum(diag(as.matrix(m))[s]) - 2 * sum(as.matrix(m)[s, s][upper.tri(diag(2))])
  cat(" perimeter raster", per(bm_r), " sf", per(bm_p), "\n")
}
