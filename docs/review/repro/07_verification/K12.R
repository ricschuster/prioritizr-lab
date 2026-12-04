suppressPackageStartupMessages(library(prioritizr))
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
# features with known range sizes in km^2: build a 1-row problem with
# planning unit area units; use raster in metres projection
library(terra)
r <- rast(nrows = 10, ncols = 10, xmin = 0, xmax = 1e6, ymin = 0, ymax = 1e6,
  crs = "EPSG:3857") # each cell 1e5 m x 1e5 m = 10,000 km^2
values(r) <- 1
# feature 1: whole grid = 1,000,000 km^2 ; feature 2: 1 cell = 10,000 km^2
f1 <- r; f2 <- r; values(f2) <- c(1, rep(0, 99))
f3 <- r; values(f3) <- c(rep(1, 50), rep(0, 50)) # 500,000 km^2
fs <- c(f1, f2, f3); names(fs) <- c("big", "small", "mid")
p <- problem(r, fs) %>% add_min_set_objective()
abund <- p$feature_abundances_km2_in_total_units()[, 1]
cat("abundances km2:", abund, "\n")
show <- function(label, m) {
  t <- p %>% add_auto_targets(method = m)
  rel <- t$targets$output(t)$value
  cat(sprintf("%-28s rel: %s | km2: %s\n", label,
    paste(round(rel, 4), collapse = " "),
    paste(round(rel * abund), collapse = " ")))
}
show("jung default (VU,10%)", spec_jung_targets())
show("ward default (CR)", spec_ward_targets())
show("ward cap=NA", spec_ward_targets(cap_area_target = NA))
show("rle VU A3 B1 0 uplift", spec_rl_ecosystem_targets(status = "VU",
  criterion_a = "A3", criterion_b = "B1", prop_uplift = 0, method = "max"))
show("rle VU A1 B1 0 uplift", spec_rl_ecosystem_targets(status = "VU",
  criterion_a = "A1", criterion_b = "B1", prop_uplift = 0, method = "max"))
show("rle CR A3 B2", spec_rl_ecosystem_targets(status = "CR",
  criterion_a = "A3", criterion_b = "B2", prop_uplift = 0, method = "max"))
# population size: n = 1000 individuals, density 0.1 per km2
# docs: t = min(f, j, n*d) = 100 km2 ; dimensionally n/d = 10,000 km2
show("pop size n=1000 d=0.1", spec_pop_size_targets(pop_size_targets = 1000,
  pop_density = 0.1, density_units = "km^2"))
# wilson: r=0.1, var=0.1, d=0.1
b <- 2 * 0.1 / 0.1 - 1; k <- ((1e5 * 0.1 * b^2) / 2)^(1 / b)
cat("wilson k =", k, " doc d*k =", 0.1 * k, " k/d =", k / 0.1, "\n")
show("wilson r=.1 var=.1 d=.1", spec_wilson_targets(mean_growth_rates = 0.1,
  var_growth_rates = 0.1, pop_density = 0.1, density_units = "km^2"))
# swapped messages: call internal with bad criterion
f <- prioritizr:::calc_rl_species_targets
print(try(f(p, 1:3, status = "VU", criterion_a = "A2", criterion_b = "B1",
  prop_uplift = 0, method = "max", cap_area_target = NA, area_units = "km^2")))
