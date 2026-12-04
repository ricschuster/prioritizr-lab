# connectivity_matrix(): raster, sf+raster and sf+column versions on the same 3x3 grid
source("env.R")
r <- terra::rast(nrows = 3, ncols = 3, xmin = 0, xmax = 3, ymin = 0, ymax = 3, crs = "local", vals = 1:9)
pol <- sf::st_as_sf(terra::as.polygons(r, aggregate = FALSE))
names(pol)[1] <- "cond"
m1 <- as.matrix(connectivity_matrix(r, r))
m2 <- as.matrix(connectivity_matrix(pol, r))
m3 <- as.matrix(connectivity_matrix(pol, "cond"))
# independent: shared edge length (1) x mean conductance for rook neighbours
adj <- as.matrix(adjacency_matrix(r))
v <- 1:9
ref <- adj * outer(v, v, "+") / 2
cat("raster vs reference max diff:", max(abs(m1 - ref)), "\n")
cat("sf+raster vs reference max diff:", max(abs(m2 - ref)), "\n")
cat("sf+column vs reference max diff:", max(abs(m3 - ref)), "\n")
cat("symmetric:", isSymmetric(m1), isSymmetric(m2), isSymmetric(m3), "\n")
