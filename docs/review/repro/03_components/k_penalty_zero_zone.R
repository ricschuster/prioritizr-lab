# linear and cost penalties: one zone with penalty 0 switches off every zone
source("env.R")
pu <- get_sim_zones_pu_raster(); f <- get_sim_zones_features()
p <- problem(pu, f) %>% add_min_set_objective() %>%
  add_relative_targets(matrix(0.1, nrow = number_of_features(f), ncol = 3)) %>%
  add_binary_decisions()
o0 <- compile(p)$obj()
d <- matrix(1, nrow = terra::ncell(pu), ncol = 3)  # penalise every unit by 1 in every zone
chg <- function(o) { k <- length(o0); z <- rep(1:3, each = k / 3); tapply(o[seq_len(k)] - o0, z, function(v) round(mean(v), 6)) }
cat("objective change per zone, mean over planning units:\n")
for (pen in list(c(5, 5, 5), c(0, 5, 5), c(1e-12, 5, 5))) {
  cat(" linear penalties, penalty =", format(pen), ":", chg(compile(p %>% add_linear_penalties(pen, d))$obj()), "\n")
}
cc <- p$planning_unit_costs()
for (pen in list(c(2, 2, 2), c(0, 2, 2))) {
  cat(" cost penalties,   penalty =", format(pen), ":", chg(compile(p %>% add_cost_penalties(pen))$obj()), "\n")
}
cat(" (cost penalties expected change = penalty x mean cost: ", round(2 * colMeans(cc, na.rm = TRUE), 6), ")\n")
