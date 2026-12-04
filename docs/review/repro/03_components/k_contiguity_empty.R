# contiguity constraints force at least one selected unit per constrained zone
source("env.R")
r <- terra::rast(nrows = 2, ncols = 2, crs = "local", xmin = 0, xmax = 2, ymin = 0, ymax = 2, vals = 10)
f <- terra::rast(r); terra::values(f) <- 1; names(f) <- "a"
p <- problem(r, f) %>% add_max_cover_objective(budget = 5) %>% add_binary_decisions() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
run <- function(q) tryCatch({ s <- suppressWarnings(solve(q, force = TRUE)); paste("selected", sum(terra::values(s), na.rm = TRUE), "units") },
  error = function(e) "no solution (infeasible)")
cat("max cover, budget 5, every unit costs 10\n")
cat("  without contiguity:", run(p), "\n")
cat("  with contiguity:   ", run(p %>% add_contiguity_constraints()), "\n")
cat("  with feature contiguity:", run(p %>% add_feature_contiguity_constraints()), "\n")
