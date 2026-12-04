# K8 spot check: spec_interp_absolute_targets() with a missing (NA) cap.
#
# Shows: when cap_absolute_target = NA, the common_absolute_target is
# dropped (R/spec_interp_absolute_targets.R:360 assigns NA_real_ to
# common_absolute_target instead of cap_absolute_target). The result is
# compared against the same call with a huge, non-binding finite cap,
# which should give identical targets. Also tries NA_real_ for the cap.
# Observed at e128ed9f: logical NA errors with an internal error;
# NA_real_ silently drops the common absolute target.
#
# Run: R_LIBS=<lib with prioritizr e128ed9f> Rscript K8.R

suppressPackageStartupMessages(library(prioritizr))
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")

pu <- get_sim_pu_raster()
ft <- get_sim_features()
totals <- terra::global(ft, "sum", na.rm = TRUE)[, 1]
cat("feature totals:", round(totals, 2), "\n")

make_targets <- function(cap) {
  m <- spec_interp_absolute_targets(
    rare_absolute_threshold = 30,
    rare_relative_target = 0.5,
    rare_absolute_target = NA,
    rare_method = "max",
    common_absolute_threshold = 50,     # totals > 50 are "common"
    common_relative_target = 0.1,
    common_absolute_target = 40,        # with "max": target >= 40
    common_method = "max",
    cap_absolute_target = cap,
    interp_method = "linear"
  )
  tryCatch({
    p <- problem(pu, ft) %>%
      add_min_set_objective() %>%
      add_auto_targets(method = m)
    round(p$feature_targets()$value, 3)
  }, error = function(e) paste("ERROR:", conditionMessage(e$parent)))
}

cat("\nabsolute targets, cap = 1e9 (non-binding):\n")
print(make_targets(1e9))
cat("\nabsolute targets, cap = NA (logical):\n")
print(make_targets(NA))
cat("\nabsolute targets, cap = NA_real_:\n")
print(make_targets(NA_real_))
cat("\nexpected if common_absolute_target were dropped",
  "(0.1 * total for features with total > 50):\n")
print(round(ifelse(totals > 50, 0.1 * totals, NA), 3))
