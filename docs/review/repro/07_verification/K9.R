suppressPackageStartupMessages(library(prioritizr))
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
pu <- get_sim_pu_raster(); f <- get_sim_features()
terra::ext(pu) <- c(0, 1e5, 0, 1e5); terra::crs(pu) <- terra::crs("epsg:3857")
terra::ext(f) <- terra::ext(pu); terra::crs(f) <- terra::crs(pu)
p <- problem(pu, f)
run <- function(a, b, st = "CR") {
  r <- tryCatch({
    q <- add_auto_targets(p, method = spec_rl_ecosystem_targets(
      status = st, criterion_a = a, criterion_b = b, prop_uplift = 0.15,
      method = "max", cap_area_target = 7000, area_units = "km^2"))
    t <- q$targets$output(q); t <- as.numeric(t$value)
    sprintf("OK  targets[1:2] = %s", paste(signif(t[1:2], 5), collapse = ", "))
  }, error = function(e) paste("ERR", gsub("\n", " | ", conditionMessage(e))))
  cat(sprintf("%-5s %-4s %-3s %s\n", a, b, st, r))
}
for (a in c("A1","A2a","A2b","A3","a1","a2a","a2b","a3","A2A","A2B")) run(a, "B2")
for (b in c("B1","B2","b1","b2")) run("A1", b)
for (st in c("EN","VU")) run("A2b", "B2", st)
# what the normalisation does
x <- toupper(c("A2b","a2b","A2B")); x <- gsub("2A","2a",x,fixed=TRUE); x <- gsub("2b","2b",x,fixed=TRUE); print(x)
