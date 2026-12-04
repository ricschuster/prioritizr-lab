# K4: adjacency_matrix() on multi-layer raster drops cells NA in any layer
suppressPackageStartupMessages({library(prioritizr); library(terra); library(sf)})
stopifnot(as.character(packageVersion("prioritizr")) == "9.0.1.2")
set.seed(1); t0 <- Sys.time()
ext <- terra::ext(0, 5, 0, 1)
c2 <- rast(matrix(1, 1, 5), extent = ext)          # zone 2 cost: all finite
c1 <- c2; c1[3] <- NA                              # zone 1 ruled out at cell 3
cost <- c(c1, c2); names(cost) <- c("z1", "z2")
cat("planning_unit_indices (problem):", prioritizr:::planning_unit_indices(cost), "\n")
am  <- adjacency_matrix(cost); am1 <- adjacency_matrix(c2)
cat("multi-layer adjacency row sums :", Matrix::rowSums(am), "\n")
cat("single-layer adjacency row sums:", Matrix::rowSums(am1), "\n")
ply <- sf::st_as_sf(terra::as.polygons(c2, aggregate = FALSE))
ply$z1 <- values(c1)[, 1]; ply$z2 <- 1
cat("sf adjacency row sums (NA cost) :", Matrix::rowSums(adjacency_matrix(ply)), "\n")
sol <- function(pp, lab) cat(sprintf("%-42s -> %s\n", lab, tryCatch({
  s <- suppressWarnings(solve(pp, force = TRUE, run_checks = FALSE)); v <- values(s)
  paste0("z1=", paste(v[,1], collapse=""), " z2=", paste(v[,2], collapse=""))
}, error = function(e) "INFEASIBLE")))
mk <- function(feat, tg) problem(cost, feat) |> add_min_set_objective() |>
  add_absolute_targets(tg) |> add_binary_decisions() |> add_default_solver(verbose = FALSE)
lay <- function(v) rast(matrix(v, nrow = 1), extent = ext)
# A) contiguity: zone 1 needs cell 1; zone 2 needs cells 3 and 5
pA <- mk(zones(z1 = c(lay(c(1,0,0,0,0)), lay(c(0,0,1,0,1))),
               z2 = c(lay(c(1,0,0,0,0)), lay(c(0,0,1,0,1))),
               feature_names = c("a", "b")), matrix(c(1, 0, 0, 2), 2))
sol(pA, "A no contiguity")
sol(pA |> add_contiguity_constraints(diag(2)), "A contiguity, default adjacency")
sol(pA |> add_contiguity_constraints(diag(2), data = am1), "A contiguity, single-layer adjacency")
# B) neighbour constraints: zone 2 needs cell 3, k = 1 neighbour in same zone
pB <- mk(zones(z1 = lay(c(0,0,1,0,0)), z2 = lay(c(0,0,1,0,0)), feature_names = "g"),
         matrix(c(0, 1), 1))
sol(pB |> add_neighbor_constraints(k = c(1, 1)), "B neighbor k=1, default adjacency")
sol(pB |> add_neighbor_constraints(k = c(1, 1), data = am1), "B neighbor k=1, single-layer adjacency")
cat("time:", format(Sys.time() - t0), "\n")
