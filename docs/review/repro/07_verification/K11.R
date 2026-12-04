suppressPackageStartupMessages({library(prioritizr); library(terra)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
k_fun <- function(r, v) { b <- 2*r/v - 1; ((1e5*v*b^2)/2)^(1/b) }
cat("== direct formula: k (individuals) for fixed var=0.1, sweeping r ==\n")
v <- 0.1
for (r in c(0.01, 0.03, 0.045, 0.049, 0.05, 0.051, 0.055, 0.06, 0.08, 0.1, 0.2, 0.5, 1))
  cat(sprintf("r=%6.3f var=%.2f b=%8.4f k=%.4g\n", r, v, 2*r/v-1, k_fun(r, v)))
cat("== docs example ranges r~U(1,3), var~U(1,2) ==\n")
rr <- runif(1e5, 1, 3); vv <- runif(1e5, 1, 2); kk <- k_fun(rr, vv); bb <- 2*rr/vv-1
cat("share b<=0:", mean(bb <= 0), " share b<0.1:", mean(bb < 0.1),
    " share k<10:", mean(kk < 10), " share k<100:", mean(kk < 100), "\n")
print(quantile(kk, c(0, .01, .05, .5, .95, 1)))
for (p in list(c(1,2), c(1,1.9), c(1.05,2), c(1.2,2), c(1.5,2), c(3,1)))
  cat(sprintf("r=%.2f var=%.2f b=%.4f k=%.4g\n", p[1], p[2], 2*p[1]/p[2]-1, k_fun(p[1], p[2])))
cat("== monotonicity in var at r=0.5 ==\n")
for (v2 in c(0.01, 0.1, 0.5, 0.8, 0.9, 0.95, 0.99, 1, 1.01, 1.5, 5))
  cat(sprintf("var=%5.2f b=%8.4f k=%.4g\n", v2, 2*0.5/v2-1, k_fun(0.5, v2)))
cat("== through the package ==\n")
pu <- get_sim_pu_raster(); f <- get_sim_features()
terra::ext(pu) <- c(0, nrow(pu)*1000, 0, ncol(pu)*1000); terra::crs(pu) <- "epsg:3857"
terra::ext(f) <- terra::ext(pu); terra::crs(f) <- terra::crs(pu)
p0 <- problem(pu, f)
r5 <- c(0.5, 0.06, 0.05, 0.04, 0.01); v5 <- rep(0.1, 5)
res <- tryCatch({
  p <- add_auto_targets(p0, method = spec_wilson_targets(
    mean_growth_rates = r5, var_growth_rates = v5, pop_density = 0.01,
    density_units = "km2"))
  p$targets$output(p)
}, warning = function(w) {cat("WARNING:", conditionMessage(w), "\n"); NULL},
   error = function(e) {cat("ERROR:", conditionMessage(e), "\n"); NULL})
print(data.frame(r = r5, var = v5, b = 2*r5/v5-1, k = k_fun(r5, v5),
  fa_km2 = c(p0$feature_abundances_km2_in_total_units()), target = res$value))
