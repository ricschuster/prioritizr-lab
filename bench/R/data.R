# Data loaders, run in the child process. Each returns a named list that
# scenario build functions receive as `d`.

check_data_manifest <- function() {
  m <- utils::read.csv(bench_path("data-manifest.csv"), stringsAsFactors = FALSE)
  paths <- bench_path("data", m$file)
  missing <- m$file[!file.exists(paths)]
  if (length(missing)) {
    stop("missing prepared data (run Rscript bench/R/prepare_data.R): ",
         paste(missing, collapse = ", "))
  }
  got <- vapply(paths, sha256_file, character(1))
  bad <- m$file[got != m$sha256]
  if (length(bad)) {
    stop("prepared data does not match bench/data-manifest.csv: ",
         paste(bad, collapse = ", "))
  }
  invisible(TRUE)
}

pd_path <- function(f) bench_path("data", "prioritizrdata", f)

# Tiny problems for brute-force checks (review finding T3): 16 square
# planning units on a 4 x 4 grid and 4 features, built with base R only so
# the optimum by enumeration does not depend on the prioritizr version.
tiny_data <- function() {
  old <- RNGkind()
  on.exit(do.call(RNGkind, as.list(old)), add = TRUE)
  set.seed(20261204, kind = "Mersenne-Twister", normal.kind = "Inversion",
           sample.kind = "Rejection")
  n <- 16
  side <- 4
  cost <- round(stats::runif(n, 1, 10), 2)
  amount <- matrix(
    round(stats::runif(n * 4, 0, 10), 1) * (stats::runif(n * 4) < 0.6),
    nrow = n
  )
  # boundary: shared edge 1 between rook neighbours; the diagonal holds each
  # unit's total perimeter, as boundary_matrix() does
  row <- (seq_len(n) - 1) %/% side
  col <- (seq_len(n) - 1) %% side
  B <- matrix(0, n, n)
  for (i in seq_len(n)) for (j in seq_len(n)) {
    if (i != j && abs(row[i] - row[j]) + abs(col[i] - col[j]) == 1) B[i, j] <- 1
  }
  diag(B) <- 4
  rij <- which(amount > 0, arr.ind = TRUE)
  list(
    pu = data.frame(id = seq_len(n), cost = cost),
    features = data.frame(id = 1:4, name = paste0("f", 1:4)),
    rij = data.frame(pu = rij[, 1], species = rij[, 2], amount = amount[rij]),
    amount = amount,
    cost = cost,
    boundary = B,
    targets = round(0.3 * colSums(amount), 2),
    budget = round(0.3 * sum(cost), 2),
    # tighter budget for min shortfall, so that the targets cannot all be met
    # and the oracle can tell a correct formulation from a wrong one
    shortfall_budget = 10,
    # chosen so each lock changes the optimum (min set: 16.30 unlocked,
    # 18.24 with unit 3 locked in, 18.80 with unit 2 locked out, 20.74 both)
    locked_in = 3L,
    locked_out = 2L,
    # every selection of the 16 units, one per row
    X = as.matrix(expand.grid(rep(list(0:1), n)))
  )
}

# The simulated zones data (10 x 10 cells, 3 zones) is too hard for CBC to
# prove optimal at gap 0 within 10 minutes; cropped to the lower-left 70% of
# the grid (46 planning units) CBC proves it in about a second.
add_small_zones <- function(d) {
  e <- terra::ext(d$zones_pu_raster)
  small <- terra::ext(e[1], e[1] + 0.7 * (e[2] - e[1]),
                      e[3], e[3] + 0.7 * (e[4] - e[3]))
  f <- d$zones_features
  d$zones_small_pu_raster <- terra::crop(d$zones_pu_raster, small)
  d$zones_small_features <- do.call(prioritizr::zones, c(
    lapply(seq_len(prioritizr::number_of_zones(f)),
           function(z) terra::crop(f[[z]], small)),
    list(zone_names = prioritizr::zone_names(f),
         feature_names = prioritizr::feature_names(f))
  ))
  d
}

load_dataset <- function(name) {
  switch(name,
    none = list(),
    tiny = tiny_data(),
    sim = list(
      pu_raster = prioritizr::get_sim_pu_raster(),
      pu_polygons = prioritizr::get_sim_pu_polygons(),
      features = prioritizr::get_sim_features(),
      locked_in = prioritizr::get_sim_locked_in_raster(),
      locked_out = prioritizr::get_sim_locked_out_raster(),
      zones_pu_raster = prioritizr::get_sim_zones_pu_raster(),
      zones_pu_polygons = prioritizr::get_sim_zones_pu_polygons(),
      zones_features = prioritizr::get_sim_zones_features(),
      phylogeny = prioritizr::get_sim_phylogeny()
    ) |> add_small_zones(),
    wa = {
      features <- terra::rast(pd_path("wa_features.tif"))
      names(features) <- readLines(pd_path("wa_features_names.txt"))
      locked_in <- terra::rast(pd_path("wa_locked_in.tif"))
      names(locked_in) <- "protected areas"
      locked_out <- terra::rast(pd_path("wa_locked_out.tif"))
      names(locked_out) <- "urban areas"
      list(
        pu = terra::rast(pd_path("wa_pu.tif")),
        features = features,
        locked_in = locked_in,
        locked_out = locked_out
      )
    },
    tas = {
      td <- tempfile()
      dir.create(td)
      utils::unzip(pd_path("tas_pu.gpkg.zip"), exdir = td)
      pu <- sf::read_sf(
        dir(td, "\\.gpkg$", recursive = TRUE, full.names = TRUE)[[1]]
      )
      unlink(td, recursive = TRUE, force = TRUE)
      features <- terra::rast(pd_path("tas_features.tif"))
      names(features) <- readLines(pd_path("tas_features_names.txt"))
      amounts <- utils::read.csv(pd_path("tas_feature_amounts.csv"))
      stopifnot(identical(as.integer(amounts$id), as.integer(pu$id)))
      pu_df <- cbind(pu, amounts[, -1])
      list(
        pu = pu,
        features = features,
        pu_with_amounts = pu_df,
        amount_columns = names(amounts)[-1]
      )
    },
    stop("unknown dataset: ", name)
  )
}
