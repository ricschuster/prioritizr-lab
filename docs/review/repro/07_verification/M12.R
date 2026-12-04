suppressPackageStartupMessages({library(prioritizr)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
cat("== Sub-claim 1: duplicated puvspr rows ==\n")
pu <- data.frame(id = 1:4, cost = c(1, 2, 3, 4), status = 0L)
spec <- data.frame(id = 1:2, name = c("a", "b"), prop = 0.5)
puvspr <- data.frame(species = c(1,1,2,2), pu = c(1,2,3,4), amount = c(1,2,3,4))
p1 <- marxan_problem(pu, spec, puvspr)
p2 <- tryCatch(withCallingHandlers(
  marxan_problem(pu, spec, rbind(puvspr, puvspr)),
  warning = function(w) {cat("WARNING:", conditionMessage(w), "\n"); invokeRestart("muffleWarning")},
  message = function(m) {cat("MESSAGE:", conditionMessage(m), "\n"); invokeRestart("muffleMessage")}),
  error = function(e) {cat("ERROR:", conditionMessage(e), "\n"); NULL})
cat("single rij:\n"); print(as.matrix(p1$data$rij_matrix[[1]]))
if (!is.null(p2)) {cat("doubled rij:\n"); print(as.matrix(p2$data$rij_matrix[[1]]))
  cat("feature abundances single:", p1$feature_abundances_in_total_units(), " doubled:", p2$feature_abundances_in_total_units(), "\n")}
# also via problem() with rij data.frame
p3 <- problem(pu, spec, rij = rbind(puvspr, puvspr), cost_column = "cost")
cat("problem() rij doubled:\n"); print(as.matrix(p3$data$rij_matrix[[1]]))

cat("\n== Sub-claim 2: tab-separated input.dat ==\n")
d <- file.path(tempdir(), "M12_files")
src <- system.file("extdata/marxan/input", package = "prioritizr")
dir.create(file.path(d, "input"), recursive = TRUE, showWarnings = FALSE)
file.copy(list.files(src, full.names = TRUE), file.path(d, "input"), overwrite = TRUE)
base <- readLines(system.file("extdata/marxan/input.dat", package = "prioritizr"))
writeLines(base, file.path(d, "space.dat"))
tab_all <- sub("^([A-Z]+) ", "\\1\t", base)
writeLines(tab_all, file.path(d, "tab_all.dat"))
tab_blm <- sub("^BLM ", "BLM\t", base); tab_blm <- sub("^BLM\t1$", "BLM\t5", tab_blm)
spc_blm <- sub("^BLM 1$", "BLM 5", base)
writeLines(tab_blm, file.path(d, "tab_blm.dat")); writeLines(spc_blm, file.path(d, "spc_blm.dat"))
r <- tryCatch(marxan_problem(file.path(d, "tab_all.dat")), error = function(e) {cat("tab_all ERROR:\n", conditionMessage(e), "\n"); NULL})
pb5 <- marxan_problem(file.path(d, "spc_blm.dat"))
pt5 <- marxan_problem(file.path(d, "tab_blm.dat"))
cat("penalties with 'BLM 5':", length(pb5$penalties), " with 'BLM<tab>5':", length(pt5$penalties), "\n")
pen <- function(pp) pp$penalties[[1]]$get_data("penalty")
get_pen <- function(pp) { pe <- pp$penalties[[1]]; v <- tryCatch(pe$penalty, error=function(e) NULL); if (is.null(v)) v <- tryCatch(pe$get_data("penalty"), error=function(e) NA); v }
cat("penalty object names:", paste(ls(pt5$penalties[[1]]), collapse=","), "\n")
cat("BLM penalty value, space 'BLM 5':", get_pen(pb5), " tab 'BLM<tab>5':", get_pen(pt5), "\n")
cat("parse 'BLM\\t5':", prioritizr:::marxan_parse_field("BLM", "BLM\t5"), "\n")
# trailing whitespace / leading space variants
cat("parse 'BLM  5' (two spaces):", prioritizr:::marxan_parse_field("BLM", "BLM  5"), "\n")
cat("parse 'BLMX 5':", prioritizr:::marxan_parse_field("BLM", c("BLMX 5")), "\n")

cat("\n== Sub-claim 3: zone names in connectivity data, single-zone problem ==\n")
p <- problem(pu, spec, rij = puvspr, cost_column = "cost")
cd <- data.frame(id1 = c(1, 2), id2 = c(2, 3), zone1 = c("zzz", "zzz"), zone2 = c("zzz", "zzz"), boundary = c(1, 2))
cat("x zone names:", p$zone_names(), "; has_name(p,'zone1'):", assertthat::has_name(p, "zone1"), "\n")
m <- tryCatch(marxan_connectivity_data_to_matrix(p, cd), error = function(e) {cat("ERROR:", conditionMessage(e), "\n"); NULL})
if (!is.null(m)) {cat("class:", class(m), " sum:", sum(m), " nnz:", if (is.array(m)) sum(m != 0) else Matrix::nnzero(m), "\n"); print(m)}
cd1 <- cd; cd1$boundary <- c(1, 1)
m1 <- tryCatch(marxan_connectivity_data_to_matrix(p, cd1[1, ]), error = function(e) {cat("ERROR(1 row):", conditionMessage(e), "\n"); NULL})
if (!is.null(m1)) {cat("1-row result sum:", sum(m1), "\n")}
pc <- tryCatch(p %>% add_connectivity_penalties(1, data = cd), error = function(e) {cat("add_connectivity_penalties ERROR:", conditionMessage(e), "\n"); NULL})
# multi-zone comparator
sim_zones_pu_raster <- NULL
cd_ok <- cd; cd_ok$zone1 <- "1"; cd_ok$zone2 <- "1"
cat("with matching zone name '1':\n"); print(tryCatch(marxan_connectivity_data_to_matrix(p, cd_ok), error=function(e) conditionMessage(e)))
cat("1-row unknown zone result:\n"); print(m1)
cd_c <- cd; cd_c$zone1 <- "cost"; cd_c$zone2 <- "cost"
cat("with matching zone name 'cost':\n"); print(marxan_connectivity_data_to_matrix(p, cd_c))
cat("no zone columns:\n"); print(marxan_connectivity_data_to_matrix(p, cd[, c("id1","id2","boundary")]))
