# spec_* target methods: NA caps, criterion names, growth rates, documented formulas
source("env.R")
pu <- get_sim_complex_pu_raster(); f <- get_sim_complex_features()[[1:5]]
p <- problem(pu, f) %>% add_min_set_objective() %>% add_binary_decisions()
fa_km2 <- p$feature_abundances_km2_in_total_units()[, 1]
fa <- p$feature_abundances_in_total_units()[, 1]
cat("total abundance (feature units):", fa, "\n")
cat("total abundance (km^2):", fa_km2, "\n")
# absolute targets (feature units) computed by a method, or the error message
tg <- function(m, pp = p) {
  r <- try(add_auto_targets(pp, m), silent = TRUE)
  if (inherits(r, "try-error")) return(gsub("\n", " ", conditionMessage(attr(r, "condition"))))
  r$targets$output(r)$value
}
cat("\n== K3: spec_interp_absolute_targets() with cap_absolute_target = NA\n")
m <- function(cap, common_abs) spec_interp_absolute_targets(
  rare_absolute_threshold = 100, rare_relative_target = 0.5,
  rare_absolute_target = NA, rare_method = "max",
  common_absolute_threshold = 150, common_relative_target = 0.1,
  common_absolute_target = common_abs, common_method = "max",
  cap_absolute_target = cap, interp_method = "linear")
cat("common target max(10%, 500), cap 1e9     :", tg(m(1e9, 500)), "\n")
cat("common target max(10%, 500), cap NA_real_:", tg(m(NA_real_, 500)), "\n")
cat("cap NA (logical):", tg(m(NA, NA)), "\n")
cat("\n== K3: spec_rule_targets() with cap_area_target = NA\n")
d <- data.frame(feature = names(f), big = c(TRUE, FALSE, TRUE, FALSE, TRUE))
cat("cap NA      :", tg(spec_rule_targets(0.2, c(big = 0.1), d, cap_area_target = NA)), "\n")
cat("cap NA_real_:", tg(spec_rule_targets(0.2, c(big = 0.1), d, cap_area_target = NA_real_)), "\n")
cat("controls, cap NA in other methods (all accepted):\n")
cat("  rodrigues:", tg(spec_rodrigues_targets(cap_area_target = NA)), "\n")
cat("  jung     :", tg(spec_jung_targets(cap_area_target = NA)), "\n")
cat("  pop_size :", tg(spec_pop_size_targets(1000, 10, "km^2", cap_area_target = NA)), "\n")
cat("\n== K4: spec_rl_ecosystem_targets() criterion_a values (documented: A1, A2a, A2b, A3)\n")
for (a in c("A1", "A2a", "a2a", "A2b", "a2b", "A3")) cat(sprintf("%-4s:", a), tg(spec_rl_ecosystem_targets("EN", a, "B2")), "\n")
cat("\n== K5: spec_wilson_targets() with mean growth <= variance / 2\n")
for (r in c(0.5, 0.05, 0.01)) cat("r =", r, " sigma^2 = 0.1 :", tg(spec_wilson_targets(r, 0.1, 1, "km^2")), "\n")
cat("\n== K6: documented formulas vs code\n")
cat("jung default, relative target (doc: 80% or 2,200 km^2):", tg(spec_jung_targets(cap_area_target = NA)) / fa, "\n")
cat("ward default, relative target (doc: max(100,000 km^2, 20%) would give 100% for features 1, 3, 4):", tg(spec_ward_targets()) / fa, "\n")
cat("pop_size 1000 individuals at 10 per km^2, as km^2 (doc formula n x d = 10,000; n / d = 100):",
  tg(spec_pop_size_targets(1000, 10, "km^2", cap_area_target = NA)) * fa_km2 / fa, "\n")
cat("\n== K7: add_auto_targets() on a multi-zone problem\n")
pz <- problem(get_sim_zones_pu_raster(), get_sim_zones_features())
cat(tg(spec_relative_targets(0.1), pz), "\n")
