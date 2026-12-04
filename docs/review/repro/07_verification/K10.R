suppressPackageStartupMessages({library(prioritizr); library(terra)})
stopifnot(as.character(packageVersion("prioritizr")) == "9.0.1.2")
set.seed(1)
pu <- get_sim_pu_raster(); ft <- get_sim_features()
ext(pu) <- c(0, 2e5, 0, 2e5); crs(pu) <- crs("epsg:3857")
ext(ft) <- ext(pu); crs(ft) <- crs(pu)
p0 <- problem(pu, ft)
cat("feature km2:", round(p0$feature_abundances_km2_in_total_units()[,1]), "\n")
d <- data.frame(feature = names(ft), cr = c(TRUE, FALSE, TRUE, FALSE, TRUE))
w <- c(cr = 0.5)
try_cap <- function(label, cap, via = "auto") {
  r <- tryCatch({
    m <- spec_rule_targets(0.3, w, d, cap_area_target = cap)
    p <- if (via == "auto") add_auto_targets(p0, m) else
      add_group_targets(p0, groups = rep("a", 5), method = list(a = m))
    t <- p$targets$output(p)
    paste("OK rel targets:", paste(round(t$value / p0$feature_abundances_in_total_units()[,1], 3), collapse = " "))
  }, error = function(e) paste("ERROR:", gsub("\n", " ", conditionMessage(e))))
  cat(sprintf("%-28s [%s] %s\n", label, via, r))
}
caps <- list("default (1e6)" = 1e6, "5000" = 5000, "NA" = NA, "NA_real_" = NA_real_,
             "NULL" = NULL, "Inf" = Inf, "NA_integer_" = NA_integer_)
for (v in c("auto", "group")) for (n in names(caps)) try_cap(n, caps[[n]], v)
# missing arg (cap omitted -> default)
cat("-- comparison: spec_rodrigues_targets / spec_interp_area_targets / spec_wilson_targets with NA --\n")
for (fn in c("spec_rodrigues_targets", "spec_wilson_targets", "spec_rl_species_targets")) {
  cat(fn, "args:", paste(names(formals(fn)), collapse = ","), "\n")
}
r <- tryCatch({p <- add_auto_targets(p0, spec_rodrigues_targets(cap_area_target = NA)); t <- p$targets$output(p); paste("OK", paste(round(t$value / p0$feature_abundances_in_total_units()[,1],3), collapse=" "))}, error = function(e) paste("ERROR:", conditionMessage(e)))
cat("rodrigues NA:", r, "\n")
r <- tryCatch({p <- add_auto_targets(p0, spec_rodrigues_targets(cap_area_target = 1)); t <- p$targets$output(p); paste("OK", paste(round(t$value / p0$feature_abundances_in_total_units()[,1],3), collapse=" "))}, error = function(e) paste("ERROR:", conditionMessage(e)))
cat("rodrigues cap=1:", r, "\n")
