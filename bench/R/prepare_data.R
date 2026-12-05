# One-time data preparation for levels 1 and 2.
#
# Run from prioritizr-lab:  Rscript bench/R/prepare_data.R
#
# Copies the Washington and Tasmania files out of the installed
# prioritizrdata package into bench/data/prioritizrdata/, so the data stays
# fixed whatever prioritizrdata or prioritizr version is installed later,
# and writes the Tasmania feature amounts per planning unit as a CSV (the
# data.frame variant of the Tasmania scenarios). Every file's SHA-256 goes
# into bench/data-manifest.csv, which is committed; bench/run.R refuses to run
# if a file no longer matches it. Simulated data is not prepared here: it
# ships with each prioritizr build and is loaded from the version under test.
#
# NPLCC preparation (levels 3 and 4) is build order step 2 and not here yet.

local({
  args <- commandArgs(trailingOnly = FALSE)
  self <- sub("^--file=", "", grep("^--file=", args, value = TRUE))
  Sys.setenv(BENCH_ROOT = normalizePath(file.path(dirname(self), "..")))
})
source(file.path(Sys.getenv("BENCH_ROOT"), "R", "common.R"))

suppressPackageStartupMessages({
  library(terra)
  library(sf)
})

out_dir <- bench_path("data", "prioritizrdata")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

pkg_files <- c(
  "wa_pu.tif", "wa_features.tif", "wa_features_names.txt",
  "wa_locked_in.tif", "wa_locked_out.tif",
  "tas_pu.gpkg.zip", "tas_features.tif"
)
for (f in pkg_files) {
  src <- system.file("extdata", f, package = "prioritizrdata", mustWork = TRUE)
  file.copy(src, file.path(out_dir, f), overwrite = TRUE)
}

# Tasmania feature names live in prioritizrdata's R code, not in a file
writeLines(
  names(prioritizrdata::get_tas_features()),
  file.path(out_dir, "tas_features_names.txt")
)

# Tasmania feature amounts per planning unit (exactextractr "sum"), fixed once
tas_pu <- prioritizrdata::get_tas_pu()
tas_features <- prioritizrdata::get_tas_features()
amounts <- exactextractr::exact_extract(
  tas_features, tas_pu, fun = "sum", progress = FALSE
)
names(amounts) <- sprintf("f%02d", seq_len(ncol(amounts)))
amounts <- cbind(id = tas_pu$id, amounts)
utils::write.csv(
  amounts, file.path(out_dir, "tas_feature_amounts.csv"), row.names = FALSE
)

files <- sort(list.files(out_dir))
manifest <- data.frame(
  file = file.path("prioritizrdata", files),
  bytes = file.size(file.path(out_dir, files)),
  sha256 = vapply(file.path(out_dir, files), sha256_file, character(1)),
  row.names = NULL
)
utils::write.csv(manifest, bench_path("data-manifest.csv"), row.names = FALSE)

writeLines(c(
  sprintf("prepared %d files in %s", nrow(manifest), out_dir),
  sprintf("prioritizrdata %s, exactextractr %s, terra %s, sf %s",
          packageVersion("prioritizrdata"), packageVersion("exactextractr"),
          packageVersion("terra"), packageVersion("sf")),
  "manifest written to bench/data-manifest.csv"
))
