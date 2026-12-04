# K13 spot check: line planning units and NA raster cells.
# Shows that fast_extract() (R/fast_extract.R:98-110, na.rm = FALSE at :107)
# returns NA for a line that touches one NA cell, and rij_matrix()
# (R/rij_matrix.R:191 and :205) then turns that NA into 0, so the line gets
# zero for the feature. A polygon over the same cells keeps the non-NA sum
# (exactextractr skips NA), and a line clear of the NA cell is unaffected.
# Run: R_LIBS=<lib with prioritizr e128ed9f> Rscript K13.R
suppressPackageStartupMessages({library(prioritizr); library(sf); library(terra)})
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")

# 5 x 5 raster, every cell = 1, one cell (row 3, col 3) set to NA
r <- rast(nrows = 5, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 5,
          crs = "EPSG:3857", vals = 1)
names(r) <- "feat"
r[3, 3] <- NA  # cell centred at (2.5, 2.5)

# line 1: horizontal through row 3 (crosses the NA cell)
# line 2: horizontal through row 1 (no NA cell)
l <- st_sf(id = 1:2, geometry = st_sfc(
  st_linestring(rbind(c(0.1, 2.5), c(4.9, 2.5))),
  st_linestring(rbind(c(0.1, 4.5), c(4.9, 4.5))),
  crs = 3857))
# polygon covering the same row 3 cells as line 1
p <- st_sf(id = 1, geometry = st_sfc(
  st_polygon(list(rbind(c(0, 2), c(5, 2), c(5, 3), c(0, 3), c(0, 2)))),
  crs = 3857))

cat("\nfast_extract(lines, sum):\n"); print(fast_extract(r, l, fun = "sum"))
cat("\nrij_matrix(lines, sum), memory = FALSE and TRUE:\n")
print(as.matrix(rij_matrix(l, r, fun = "sum", memory = FALSE)))
print(as.matrix(rij_matrix(l, r, fun = "sum", memory = TRUE)))
cat("\nrij_matrix(lines, mean):\n")
print(as.matrix(rij_matrix(l, r, fun = "mean", memory = FALSE)))
cat("\nrij_matrix(polygon over same row, sum):\n")
print(as.matrix(rij_matrix(p, r, fun = "sum")))

# end to end: problem() with sf lines and a raster feature
pu <- l; pu$cost <- 1
prob <- problem(pu, r, cost_column = "cost")
cat("\nproblem() feature data for lines (rij):\n"); print(as.matrix(prob$data$rij_matrix[[1]]))
cat("feature abundances in total units:\n"); print(prob$feature_abundances_in_total_units())
