# K2 spot check: with multiple zones, a zero penalty value for any single zone
# makes add_linear_penalties() and add_cost_penalties() add nothing at all to
# the objective, including in zones that were given a non-zero penalty.
# Cause (prioritizr e128ed9f): the guard `if (min(abs(p)) > 1e-50)` in
# R/add_linear_penalties.R:410 and R/add_cost_penalties.R:178 skips the whole
# rcpp_apply_linear_penalties() call. The C++ itself handles per-zone zeros fine.
# Run: R_LIBS=<lib with prioritizr e128ed9f> Rscript K2.R
suppressPackageStartupMessages({library(prioritizr); library(terra)})
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")
pu <- get_sim_zones_pu_raster()
ft <- get_sim_zones_features()
base <- problem(pu, ft) %>%
  add_min_set_objective() %>%
  add_relative_targets(matrix(0.1, nrow = number_of_features(ft),
                              ncol = number_of_zones(ft))) %>%
  add_binary_decisions()
obj <- function(p) compile(p)$obj()
nz <- number_of_zones(base); n <- base$number_of_planning_units()
zone_sum <- function(o) round(tapply(o[seq_len(n * nz)], rep(seq_len(nz), each = n), sum), 2)
pdata <- pu * 0 + 1  # penalty data = 1 everywhere, 3 layers
cat("\nobjective sum per zone, no penalties:\n"); print(zone_sum(obj(base)))
cat("\nlinear penalties c(0, 1000, 1000):\n")
print(zone_sum(obj(base %>% add_linear_penalties(c(0, 1000, 1000), pdata))))
cat("\nlinear penalties c(1e-9, 1000, 1000) (expected for zones 2 and 3):\n")
print(zone_sum(obj(base %>% add_linear_penalties(c(1e-9, 1000, 1000), pdata))))
cat("\ncost penalties c(0, 1000, 1000):\n")
print(zone_sum(obj(base %>% add_cost_penalties(c(0, 1000, 1000)))))
cat("\ncost penalties c(1e-9, 1000, 1000):\n")
print(zone_sum(obj(base %>% add_cost_penalties(c(1e-9, 1000, 1000)))))
# effect on a solution
s0 <- solve(base %>% add_linear_penalties(c(0, 1000, 1000), pdata) %>%
  add_highs_solver(verbose = FALSE))
s1 <- solve(base %>% add_linear_penalties(c(1e-9, 1000, 1000), pdata) %>%
  add_highs_solver(verbose = FALSE))
cat("\nsolutions identical with penalty 0 vs 1e-9 in zone 1?",
    isTRUE(all.equal(values(s0), values(s1))), "\n")
cat("cells allocated per zone, penalty c(0,1000,1000):",
    global(s0, "sum", na.rm = TRUE)[, 1], "\n")
cat("cells allocated per zone, penalty c(1e-9,1000,1000):",
    global(s1, "sum", na.rm = TRUE)[, 1], "\n")
