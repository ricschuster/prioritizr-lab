suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()[[1:3]]
budget <- global(pu, "sum", na.rm = TRUE)[[1]] * 0.1
check <- function(feat, label) {
  p <- suppressWarnings(problem(pu, feat)) %>% add_min_shortfall_objective(budget) %>%
    add_relative_targets(0.2) %>% add_binary_decisions() %>% add_highs_solver(verbose = FALSE)
  o <- compile(p, compressed_formulation = FALSE)
  A <- o$A(); ci <- which(o$col_ids() == "spp_met")
  rows <- vapply(ci, function(j) { r <- which(A[, j] != 0); if (length(r) == 1) r else NA_integer_ }, 1L)
  cat(label, "\n   spp_met columns sit on rows", rows, "(row_ids:", o$row_ids()[rows], ")\n")
  cat("   spp_target rows are", which(o$row_ids() == "spp_target"), "\n")
  s1 <- suppressWarnings(solve(p, compressed_formulation = TRUE, force = TRUE))
  s2 <- suppressWarnings(solve(p, compressed_formulation = FALSE, force = TRUE))
  cat("   objective compressed:", attr(s1, "objective"), " expanded:", attr(s2, "objective"), "\n")
}
check(f, "control (no zero feature)")
fz <- f; fz[[3]] <- fz[[3]] * 0
check(fz, "last feature all zero")
