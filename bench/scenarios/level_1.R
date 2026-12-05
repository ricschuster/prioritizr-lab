# Level 1: brute-force problems and prioritizr's simulated data.
#
# Each scenario is a list:
#   data      dataset name for load_dataset() (bench/R/data.R)
#   build     function(d) returning a problem() or multi_problem() with no
#             solver; the harness adds the solver
#   solvers   solvers to check it with ("cbc", "highs", "gurobi")
#   oracle    optional function(d) giving the optimal objective by enumeration
#   evaluate  optional function(p, s, d) giving a named numeric vector of
#             derived results (importance scores, summaries) to compare
#
# Scenario names are stable: never change a recipe in place, add a new name
# (docs/design/02_bench_harness.md, "Scenarios").

ALL_SOLVERS <- c("cbc", "highs", "gurobi")

# --- brute-force oracles ----------------------------------------------------

held <- function(d) d$X %*% d$amount

oracle_min_set <- function(d, extra_ok = TRUE) {
  ok <- apply(sweep(held(d), 2, d$targets, ">="), 1, all) & extra_ok
  min((d$X %*% d$cost)[ok])
}

locked_ok <- function(d) d$X[, d$locked_in] == 1 & d$X[, d$locked_out] == 0

# exposed boundary of each selection, with exterior edges scaled by
# edge_factor (the diagonal holds each unit's total perimeter)
exposed_boundary <- function(d, edge_factor) {
  B <- d$boundary
  shared <- B
  diag(shared) <- 0
  exterior <- diag(B) - rowSums(shared)
  per_unit <- edge_factor * exterior + rowSums(shared)
  as.numeric(d$X %*% per_unit) - rowSums((d$X %*% shared) * d$X)
}

tiny_problem <- function(d) {
  problem(d$pu, d$features, rij = d$rij, cost_column = "cost")
}

# --- scenarios ----------------------------------------------------------------

sim_budget <- function(d) {
  terra::global(d$pu_raster, "sum", na.rm = TRUE)[[1]] * 0.3
}

scenarios <- list(

  bf_min_set = list(
    data = "tiny",
    build = function(d) {
      tiny_problem(d) %>%
        add_min_set_objective() %>%
        add_absolute_targets(d$targets) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS,
    oracle = function(d) oracle_min_set(d)
  ),

  bf_min_set_locked = list(
    data = "tiny",
    build = function(d) {
      tiny_problem(d) %>%
        add_min_set_objective() %>%
        add_absolute_targets(d$targets) %>%
        add_locked_in_constraints(d$locked_in) %>%
        add_locked_out_constraints(d$locked_out) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS,
    oracle = function(d) oracle_min_set(d, locked_ok(d))
  ),

  bf_min_set_boundary = list(
    data = "tiny",
    build = function(d) {
      tiny_problem(d) %>%
        add_min_set_objective() %>%
        add_absolute_targets(d$targets) %>%
        add_boundary_penalties(penalty = 2, data = d$boundary) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS,
    oracle = function(d) {
      ok <- apply(sweep(held(d), 2, d$targets, ">="), 1, all)
      obj <- as.numeric(d$X %*% d$cost) + 2 * exposed_boundary(d, 0.5)
      min(obj[ok])
    }
  ),

  bf_max_utility = list(
    data = "tiny",
    build = function(d) {
      tiny_problem(d) %>%
        add_max_utility_objective(budget = d$budget) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS,
    oracle = function(d) {
      ok <- as.numeric(d$X %*% d$cost) <= d$budget
      max(rowSums(held(d))[ok])
    }
  ),

  bf_min_shortfall = list(
    data = "tiny",
    build = function(d) {
      tiny_problem(d) %>%
        add_min_shortfall_objective(budget = d$shortfall_budget) %>%
        add_absolute_targets(d$targets) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS,
    oracle = function(d) {
      ok <- as.numeric(d$X %*% d$cost) <= d$shortfall_budget
      short <- pmax(-sweep(held(d), 2, d$targets, "-"), 0)
      short <- sweep(short, 2, d$targets, "/")
      min(rowSums(short)[ok])
    }
  ),

  sim_min_set_raster = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  sim_min_set_locked = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_locked_in_constraints(d$locked_in) %>%
        add_locked_out_constraints(d$locked_out) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  sim_min_set_boundary_raster = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_boundary_penalties(penalty = 0.01) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS,
    evaluate = function(p, s, d) {
      x <- eval_boundary_summary(p, s)
      stats::setNames(x$boundary, x$summary)
    }
  ),

  sim_min_set_boundary_sf = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_polygons, d$features, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_boundary_penalties(penalty = 0.01) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  sim_min_shortfall = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_shortfall_objective(budget = sim_budget(d)) %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  sim_max_utility = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_max_utility_objective(budget = sim_budget(d)) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  sim_proportion = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_proportion_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  sim_semicontinuous = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_semicontinuous_decisions(upper_limit = 0.5)
    },
    solvers = ALL_SOLVERS
  ),

  sim_connectivity = list(
    data = "sim",
    build = function(d) {
      cm <- rescale_matrix(connectivity_matrix(d$pu_polygons, "cost"), max = 1)
      problem(d$pu_polygons, d$features, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_connectivity_penalties(penalty = 5, data = cm) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS,
    evaluate = function(p, s, d) {
      cm <- rescale_matrix(connectivity_matrix(d$pu_polygons, "cost"), max = 1)
      x <- eval_connectivity_summary(p, s[, "solution_1"], data = cm)
      stats::setNames(x$connectivity, x$summary)
    }
  ),

  # zones on a cropped grid (see add_small_zones() in bench/R/data.R)
  sim_zones_small = list(
    data = "sim",
    build = function(d) {
      nz <- number_of_zones(d$zones_small_features)
      nf <- number_of_features(d$zones_small_features)
      problem(d$zones_small_pu_raster, d$zones_small_features) %>%
        add_min_set_objective() %>%
        add_relative_targets(matrix(0.1, nrow = nf, ncol = nz)) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  # C14: connectivity between zones given as a 4-D array
  sim_zones_small_connectivity_array = list(
    data = "sim",
    build = function(d) {
      nz <- number_of_zones(d$zones_small_features)
      nf <- number_of_features(d$zones_small_features)
      bm <- as.matrix(boundary_matrix(d$zones_small_pu_raster[[1]]))
      diag(bm) <- 0
      # sized to every cell, NA included (number_of_total_units())
      n <- nrow(bm)
      arr <- array(0, dim = c(n, n, nz, nz))
      for (z1 in seq_len(nz)) for (z2 in seq_len(nz)) {
        arr[, , z1, z2] <- bm * ifelse(z1 == z2, 1, 0.25)
      }
      problem(d$zones_small_pu_raster, d$zones_small_features) %>%
        add_min_set_objective() %>%
        add_relative_targets(matrix(0.1, nrow = nf, ncol = nz)) %>%
        add_connectivity_penalties(penalty = 1, zones = NULL, data = arr) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  sim_phylo_div = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_max_phylo_div_objective(budget = sim_budget(d), tree = d$phylogeny) %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  # C15: a caterpillar (fully unbalanced) tree with unit branch lengths
  sim_phylo_caterpillar = list(
    data = "sim",
    build = function(d) {
      tree <- ape::stree(terra::nlyr(d$features), type = "left")
      tree$tip.label <- names(d$features)
      tree <- ape::compute.brlen(tree, 1)
      problem(d$pu_raster, d$features) %>%
        add_max_phylo_div_objective(budget = sim_budget(d), tree = tree) %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions()
    },
    solvers = ALL_SOLVERS
  ),

  sim_portfolio_cuts = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions() %>%
        add_cuts_portfolio(number_solutions = 3, verbose = FALSE)
    },
    solvers = ALL_SOLVERS
  ),

  sim_portfolio_shuffle = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions() %>%
        add_shuffle_portfolio(number_solutions = 3, verbose = FALSE)
    },
    solvers = ALL_SOLVERS
  ),

  sim_portfolio_gap = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions() %>%
        add_gap_portfolio(number_solutions = 3, pool_gap = 0.1)
    },
    solvers = "gurobi"
  ),

  sim_importance_replacement = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions()
    },
    solvers = c("cbc", "highs"),
    evaluate = function(p, s, d) {
      x <- terra::values(eval_replacement_importance(p, s))[, 1]
      x[!is.na(x)]
    }
  ),

  sim_importance_rare_richness = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions()
    },
    solvers = c("cbc", "highs"),
    evaluate = function(p, s, d) {
      x <- terra::values(eval_rare_richness_importance(p, s))[, 1]
      x[!is.na(x)]
    }
  ),

  sim_importance_rank = list(
    data = "sim",
    build = function(d) {
      problem(d$pu_raster, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.1) %>%
        add_binary_decisions()
    },
    solvers = c("cbc", "highs"),
    evaluate = function(p, s, d) {
      x <- terra::values(eval_rank_importance(p, s, n = 4))[, 1]
      x[!is.na(x)]
    }
  ),

  sim_multi_wtd_sum = list(
    data = "sim",
    build = function(d) {
      b <- sim_budget(d)
      p1 <- problem(d$pu_raster, d$features[[1:3]]) %>%
        add_min_shortfall_objective(b) %>%
        add_relative_targets(0.4) %>%
        add_binary_decisions()
      p2 <- problem(d$pu_raster, d$features[[4:5]]) %>%
        add_min_shortfall_objective(b) %>%
        add_relative_targets(0.45) %>%
        add_binary_decisions()
      multi_problem(obj1 = p1, obj2 = p2) %>%
        add_wtd_sum_approach(c(0.5, 0.5), verbose = FALSE)
    },
    solvers = ALL_SOLVERS
  ),

  sim_multi_hier = list(
    data = "sim",
    build = function(d) {
      b <- sim_budget(d)
      p1 <- problem(d$pu_raster, d$features[[1:3]]) %>%
        add_min_shortfall_objective(b) %>%
        add_relative_targets(0.4) %>%
        add_binary_decisions()
      p2 <- problem(d$pu_raster, d$features[[4:5]]) %>%
        add_min_shortfall_objective(b) %>%
        add_relative_targets(0.45) %>%
        add_binary_decisions()
      multi_problem(obj1 = p1, obj2 = p2) %>%
        add_hier_approach(rel_tol = 0.01, priority = c(2, 1), verbose = FALSE)
    },
    solvers = ALL_SOLVERS
  )
)
