# K16: error paths and missing range check. Do NOT attach prioritizr.
stopifnot(as.character(utils::packageVersion("prioritizr")) == "9.0.1.2")
cat("prioritizr attached?", "package:prioritizr" %in% search(), "\n")
pz <- asNamespace("prioritizr")
`%>%` <- magrittr::`%>%`
show_err <- function(label, expr) {
  cat("\n=== ", label, " ===\n", sep = "")
  r <- tryCatch({force(expr); "NO ERROR"}, error = function(e) e)
  if (inherits(r, "error")) {
    cat("class:", paste(class(r), collapse = ","), "\n")
    print(r)
  } else cat(r, "\n")
  invisible(r)
}
## sub-claim 2 first (package not attached)
p1 <- prioritizr::problem(prioritizr::get_sim_pu_raster(), prioritizr::get_sim_features()) |>
  prioritizr::add_min_set_objective() |> prioritizr::add_binary_decisions()
show_err("2a unattached: invalid method 'foo'", prioritizr::add_auto_targets(p1, "foo"))
show_err("2b unattached: 'wilson' (needs params)", prioritizr::add_auto_targets(p1, "wilson"))
## sub-claim 1 (multi-zone)
pz2 <- prioritizr::problem(prioritizr::get_sim_zones_pu_raster(), prioritizr::get_sim_zones_features())
show_err("1a multi-zone add_auto_targets('jung')", prioritizr::add_auto_targets(pz2, "jung"))
show_err("1b multi-zone add_auto_targets(spec_relative_targets(0.1))",
  prioritizr::add_auto_targets(pz2, prioritizr::spec_relative_targets(0.1)))
## now attach and repeat 2 for comparison
suppressPackageStartupMessages(library(prioritizr))
show_err("2c attached: invalid method 'foo'", add_auto_targets(p1, "foo"))
show_err("2d attached: 'wilson'", add_auto_targets(p1, "wilson"))
## sub-claim 3
nf <- number_of_features(p1)
show_err("3a add_relative_targets(1.5)", add_relative_targets(p1, 1.5))
tg <- data.frame(feature = feature_names(p1), type = "relative", target = c(1.5, rep(0.1, nf - 1)))
p3 <- NULL
show_err("3b add_manual_targets relative 1.5", p3 <- add_manual_targets(p1, tg))
if (!is.null(p3)) {
  show_err("3c solve with highs", solve(p3 %>% add_highs_solver(verbose = FALSE)))
  show_err("3d solve with gurobi", solve(p3 %>% add_gurobi_solver(verbose = FALSE)))
}
tg2 <- tg; tg2$target[1] <- -0.2
show_err("3e add_manual_targets relative -0.2", add_manual_targets(p1, tg2))
## multi-zone add_relative_targets matrix > 1
m <- matrix(1.5, nrow = number_of_features(pz2), ncol = number_of_zones(pz2))
show_err("3f add_relative_targets matrix 1.5 zones", add_relative_targets(pz2, m))
## extra: valid method names when not attached? (run in a subprocess without library())
cat("\n=== extra: valid name 'jung' single zone, unattached (subprocess) ===\n")
cat(system2(file.path(R.home("bin"), "Rscript"), c("-e", shQuote(paste0(
  "p <- prioritizr::problem(prioritizr::get_sim_pu_raster(), prioritizr::get_sim_features());",
  "r <- tryCatch(prioritizr::add_auto_targets(p, 'jung'), error = function(e) conditionMessage(e));",
  "print(if (is.character(r)) r else 'OK');",
  "r2 <- tryCatch(prioritizr::add_auto_targets(p, prioritizr::spec_jung_targets()), error = function(e) conditionMessage(e));",
  "print(if (is.character(r2)) r2 else 'OK (spec object)')"))), stdout = TRUE, stderr = TRUE), sep = "\n")
show_err("1c attached multi-zone 'jung'", add_auto_targets(pz2, "jung"))
show_err("1d attached multi-zone spec_jung_targets()", add_auto_targets(pz2, spec_jung_targets()))
