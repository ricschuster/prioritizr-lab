suppressPackageStartupMessages({library(prioritizr); library(terra)})
stopifnot(as.character(packageVersion("prioritizr")) == "9.0.1.2")
set.seed(1)
sim_zones_pu_raster <- get_sim_zones_pu_raster()
sim_zones_features <- get_sim_zones_features()
pu <- sim_zones_pu_raster
nz <- number_of_zones(sim_zones_features); nf <- number_of_features(sim_zones_features)
cat("zones:", nz, "features:", nf, "PUs:", global(!is.na(pu[[1]]), "sum")[[1]], "\n")
# targets: zone 1 needs 10%, zones 2,3 need nothing
tg <- matrix(0, nrow = nf, ncol = nz); tg[, 1] <- 0.1
run <- function(p, lab) {
  s <- try(solve(p, force = TRUE, run_checks = FALSE), silent = TRUE)
  if (inherits(s, "try-error")) { cat(lab, ": ERROR/INFEASIBLE:", conditionMessage(attr(s,"condition")), "\n"); return(invisible()) }
  cnt <- sapply(seq_len(nz), function(z) global(s[[z]], "sum", na.rm = TRUE)[[1]])
  cat(sprintf("%s: obj=%.3f selected per zone=%s\n", lab, attr(s, "objective"), paste(cnt, collapse=",")))
}
base <- problem(pu, sim_zones_features) %>% add_min_set_objective() %>%
  add_relative_targets(tg) %>% add_binary_decisions() %>%
  add_default_solver(gap = 0, verbose = FALSE)
run(base, "multi-zone, no contiguity")
run(base %>% add_contiguity_constraints(), "multi-zone, contiguity (identity zones)")
run(base %>% add_contiguity_constraints(zones = diag(c(1,0,0))), "multi-zone, contiguity zone1 only")
run(base %>% add_contiguity_constraints(zones = matrix(1, 3, 3)), "multi-zone, contiguity all zones one cluster")
# feature contiguity: zone/feature with nothing required
zl <- lapply(seq_len(nf), function(i) diag(nz))
run(base %>% add_feature_contiguity_constraints(zones = zl), "multi-zone, feature contiguity identity")
# lock zone 3 out entirely -> infeasible?
ids <- which(!is.na(values(pu[[1]]))); lk <- data.frame(pu = ids, zone = zone_names(sim_zones_features)[3], status = 0)
run(base %>% add_manual_locked_constraints(lk) %>% add_contiguity_constraints(), "zone3 locked out, contiguity")
run(base %>% add_manual_locked_constraints(lk), "zone3 locked out, no contiguity")
# single zone, optimum empty: min set with zero targets
pu1 <- get_sim_pu_raster(); f1 <- get_sim_features()
p1 <- problem(pu1, f1) %>% add_min_set_objective() %>% add_relative_targets(0) %>%
  add_binary_decisions() %>% add_default_solver(gap = 0, verbose = FALSE)
s <- solve(p1, run_checks = FALSE); cat("single zone, zero targets, no contiguity: n selected =", global(s, "sum", na.rm=TRUE)[[1]], "obj", attr(s,"objective"), "\n")
s <- try(solve(p1 %>% add_contiguity_constraints(), run_checks = FALSE), silent=TRUE)
if (inherits(s,"try-error")) cat("single zone contiguity: ERROR\n") else cat("single zone, zero targets, contiguity: n selected =", global(s, "sum", na.rm=TRUE)[[1]], "obj", attr(s,"objective"), "\n")
# compiled check: c3 rows
o <- compile(base %>% add_contiguity_constraints())
cat("c3 rows:", sum(o$row_ids()=="c3"), " rhs:", unique(o$rhs()[o$row_ids()=="c3"]), " sense:", unique(o$sense()[o$row_ids()=="c3"]), "\n")
