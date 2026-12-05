# One-time data preparation for levels 3 and 4 (NPLCC).
#
# Run from prioritizr-lab:  Rscript bench/R/prepare_nplcc.R
#
# Ports the data preparation of prioritizr/benchmark at commit 5390240d
# (tag v0.0.4/v0.0.5), the code that produced the published 2022 results
# (release v0.0.5, results.rda), so that our problems can be checked against
# those objective values:
#
# - the 100 m cost and occupancy table (release v0.0.1) is aggregated to
#   5000, 1500, 500 and 200 m planning units with max() over a raster in
#   which every 100 m planning unit is 1 and every other cell -1;
# - a coarse planning unit is a coarse cell holding at least one 100 m unit;
#   its id is that cell's number, and its cost and occupancy are sums over
#   the 100 m units inside it;
# - costs are not rescaled and boundary data are not rescaled (both came in
#   later, in commit 8e6bd46b of 2023, which the 2022 results predate).
#
# One departure: boundary matrices are made with the installed prioritizr's
# boundary_matrix(). The 2021 code used prioritizr 7.0.1, whose output format
# prioritizr 8.0.0 changed; the current format is what the versions under
# test expect. The version used is recorded in the summary.
#
# Writes into bench/data/nplcc/ (git-ignored), for each size S in metres:
#   pu_S.rds   data.frame: pu (coarse cell id), cost, one column per species
#   bd_S.rds   boundary matrix (dsCMatrix or dgCMatrix), rows in pu order
#   pu_S.tif   raster with 1 in each planning unit cell
# plus reference_2022.csv (published results, from results.rda) and
# summary.json. SHA-256 of every input and output goes into
# bench/data-manifest-nplcc.csv (committed), checked at levels 3 and 4 only.
#
# Peak memory is about 5 GiB (the 100 m table is 2.38 million rows by 74
# columns); run it on its own, not next to a level 2 run.

local({
  args <- commandArgs(trailingOnly = FALSE)
  self <- sub("^--file=", "", grep("^--file=", args, value = TRUE))
  Sys.setenv(BENCH_ROOT = normalizePath(file.path(dirname(self), "..")))
})
source(file.path(Sys.getenv("BENCH_ROOT"), "R", "common.R"))

suppressPackageStartupMessages({
  library(terra)
  library(Matrix)
})

t_start <- Sys.time()
say <- function(...) {
  message(sprintf("[%6.1f min] ", as.numeric(Sys.time() - t_start, units = "mins")),
          ...)
}

# --- inputs, pinned ------------------------------------------------------------

out_dir <- bench_path("data", "nplcc")
raw_dir <- file.path(out_dir, "raw")
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)

bench_commit <- "5390240d"
gh_raw <- "https://raw.githubusercontent.com/prioritizr/benchmark"
gh_rel <- "https://github.com/prioritizr/benchmark/releases/download"

# zip and results.rda are release assets with no published digest: the
# SHA-256 below is of the copy downloaded on 2026-12-04 and 2026-12-05.
# The two repository files are checked against their git blob ids at
# bench_commit (identical at 586e2a74).
inputs <- list(
  zip = list(
    path = file.path(out_dir, "nplcc_cost_occupancy.zip"),
    url = file.path(gh_rel, "v0.0.1", "nplcc_cost_occupancy.zip"),
    sha256 = "18b00fc179c169f65ed51da710f9786d23bdc2c28d77a1e4387f144cec550310"
  ),
  pu_tif = list(
    path = file.path(raw_dir, "nplcc_planning_units.tif"),
    url = file.path(gh_raw, bench_commit,
                    "data/raw/planning-units/nplcc_planning_units.tif"),
    git_blob = "122a1ec493eaf0573ecd28a2ea465aa1fce19651"
  ),
  species = list(
    path = file.path(raw_dir, "nplcc_species.csv"),
    url = file.path(gh_raw, bench_commit, "data/raw/species/nplcc_species.csv"),
    git_blob = "9f3d71a7b8556b79f96ca58d1ac689dd4cd7f189"
  ),
  results = list(
    path = file.path(raw_dir, "results.rda"),
    url = file.path(gh_rel, "v0.0.5", "results.rda"),
    sha256 = NA_character_
  )
)

git_blob_sha1 <- function(path) {
  out <- system2("git", c("hash-object", shQuote(path)), stdout = TRUE)
  trimws(out)
}

for (nm in names(inputs)) {
  x <- inputs[[nm]]
  if (!file.exists(x$path)) {
    say("downloading ", basename(x$path))
    old <- options(timeout = max(3600, getOption("timeout")))
    utils::download.file(x$url, x$path, mode = "wb", quiet = TRUE)
    options(old)
  }
  if (!is.null(x$git_blob)) {
    got <- git_blob_sha1(x$path)
    if (!identical(got, x$git_blob)) {
      stop(basename(x$path), ": git blob ", got, ", expected ", x$git_blob)
    }
  } else if (!is.na(x$sha256)) {
    got <- sha256_file(x$path)
    if (!identical(got, x$sha256)) {
      stop(basename(x$path), ": sha256 ", got, ", expected ", x$sha256)
    }
  }
}
say("inputs verified")

# --- published results (reference values) ----------------------------------------

e <- new.env()
load(inputs$results$path, envir = e)
published_n <- unname(e$pu_data_n)
ref <- as.data.frame(e$benchmark_results)
ref <- ref[, c("number_of_planning_units", "objective", "budget",
               "relative_target", "boundary_penalty", "solver", "threads",
               "time_limit", "gap", "objective_value", "status", "run_time",
               "total_time", "exceeded_run_time")]
ref <- ref[do.call(order, ref[, c("number_of_planning_units", "objective",
                                  "boundary_penalty", "relative_target",
                                  "solver")]), ]
utils::write.csv(ref, file.path(out_dir, "reference_2022.csv"), row.names = FALSE)
rm(e)

# --- 100 m data (01-import-data.R) ---------------------------------------------------

spp <- utils::read.csv(inputs$species$path, stringsAsFactors = FALSE)
spp_codes <- spp$species_code
stopifnot(!anyDuplicated(spp_codes), length(spp_codes) == 72)

say("reading the 100 m table (3.3 GB csv)")
full <- data.table::fread(
  cmd = paste("unzip -p", shQuote(inputs$zip$path)),
  header = TRUE, showProgress = FALSE
)
stopifnot(
  all(c("pu", "cost", spp_codes) %in% names(full)),
  !anyDuplicated(full$pu),
  nrow(full) > 0
)
data.table::setcolorder(full, c("pu", "cost", spp_codes))
extra <- setdiff(names(full), c("pu", "cost", spp_codes))
if (length(extra)) full[, (extra) := NULL]
full[, pu := as.integer(pu)]
for (j in c("cost", spp_codes)) data.table::set(full, j = j, value = as.double(full[[j]]))
# the 2021 code matched rows to raster cells in ascending cell order
stopifnot(!is.unsorted(full$pu, strictly = TRUE))
say(sprintf("read %d rows, %d columns", nrow(full), ncol(full)))

r100 <- terra::rast(inputs$pu_tif$path)
# the source raster's cells are slightly off 100 m; overwrite the extent as
# the benchmark does (equivalent to nearest neighbour resampling)
fixed_res <- round(terra::res(r100))
terra::ext(r100) <- terra::ext(
  terra::xmin(r100), terra::xmin(r100) + ncol(r100) * fixed_res[1],
  terra::ymin(r100), terra::ymin(r100) + nrow(r100) * fixed_res[2]
)
stopifnot(all(terra::res(r100) == fixed_res), fixed_res[1] == fixed_res[2])
stopifnot(max(full$pu) <= terra::ncell(r100))
v <- rep(-1, terra::ncell(r100))
v[full$pu] <- 1
r100 <- terra::setValues(r100, v)
rm(v)
pu_xy <- terra::xyFromCell(r100, full$pu)

# --- aggregate (02-prepare-data.R) -------------------------------------------------

sizes <- c(5000, 1500, 500, 200)
summary_rows <- list()
for (k in seq_along(sizes)) {
  s <- sizes[k]
  fact <- round(s / fixed_res[1])
  say(sprintf("%d m (factor %d)", s, fact))
  # na.rm = TRUE as in raster::aggregate(): terra pads the partial blocks on
  # the right and bottom edges with NA, which would drop edge units
  agg <- terra::aggregate(r100, fact = fact, fun = "max", na.rm = TRUE)
  ids <- which(terra::values(agg, mat = FALSE) > 0)
  # coarse cell of each 100 m unit; the 2021 code disaggregated the coarse
  # raster back to 100 m and read it at the units' cells, which is the same
  coarse <- terra::cellFromXY(agg, pu_xy)
  stopifnot(!anyNA(coarse))
  d <- full[, lapply(.SD, sum), by = .(pu_new = coarse),
            .SDcols = c("cost", spp_codes)]
  data.table::setorder(d, pu_new)
  data.table::setnames(d, "pu_new", "pu")
  stopifnot(nrow(d) == length(ids), identical(as.integer(d$pu), as.integer(ids)))
  d <- as.data.frame(d)
  d$pu <- as.integer(d$pu)

  pu_r <- terra::setValues(agg, NA_real_)
  pu_r[ids] <- 1

  bd <- prioritizr::boundary_matrix(pu_r)
  if (nrow(bd) == terra::ncell(pu_r)) bd <- bd[ids, ids]
  stopifnot(nrow(bd) == length(ids))
  # sanity: square cells of side s, total perimeter on the diagonal
  stopifnot(isTRUE(all.equal(unname(Matrix::diag(bd)), rep(4 * s, length(ids)))))

  saveRDS(d, file.path(out_dir, sprintf("pu_%d.rds", s)), compress = FALSE)
  saveRDS(bd, file.path(out_dir, sprintf("bd_%d.rds", s)), compress = FALSE)
  terra::writeRaster(pu_r, file.path(out_dir, sprintf("pu_%d.tif", s)),
                     overwrite = TRUE, NAflag = -9999, datatype = "INT2S")

  summary_rows[[k]] <- data.frame(
    size_m = s, planning_units = nrow(d), published = published_n[k],
    total_cost = sum(d$cost), boundary_nonzeros = length(bd@x)
  )
  say(sprintf("  %d planning units (published %d)", nrow(d), published_n[k]))
  rm(d, bd, agg, pu_r, coarse, ids)
  invisible(gc())
}
summ <- do.call(rbind, summary_rows)
print(summ, row.names = FALSE)
if (!identical(as.integer(summ$planning_units), as.integer(summ$published))) {
  stop("planning unit counts do not match the published benchmark")
}

# --- summary and manifest ------------------------------------------------------------

jsonlite::write_json(
  list(
    benchmark_commit = bench_commit,
    sizes = summ,
    species = spp_codes,
    r_version = R.version.string,
    packages = lapply(c(prioritizr = "prioritizr", terra = "terra",
                        data.table = "data.table", Matrix = "Matrix"),
                      function(p) as.character(utils::packageVersion(p))),
    prepared = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")
  ),
  file.path(out_dir, "summary.json"), auto_unbox = TRUE, pretty = TRUE,
  digits = NA
)

files <- c(
  "nplcc_cost_occupancy.zip", "raw/nplcc_planning_units.tif",
  "raw/nplcc_species.csv", "raw/results.rda", "reference_2022.csv",
  sprintf("pu_%d.rds", sizes), sprintf("bd_%d.rds", sizes),
  sprintf("pu_%d.tif", sizes)
)
manifest <- data.frame(
  file = file.path("nplcc", files),
  bytes = file.size(file.path(out_dir, files)),
  sha256 = vapply(file.path(out_dir, files), sha256_file, character(1)),
  row.names = NULL
)
utils::write.csv(manifest, bench_path("data-manifest-nplcc.csv"), row.names = FALSE)
say(sprintf("done; %d files in bench/data-manifest-nplcc.csv", nrow(manifest)))
