# Level 2: Washington (10,757 raster cells, 396 features) and Tasmania
# (1,130 polygons, 33 features) from prioritizrdata, prepared once into
# bench/data/ by bench/R/prepare_data.R.
#
# Same scenario format as level_1.R. `timing = FALSE` keeps a scenario out of
# the repeated timing runs (it is still checked). `gap` sets the solver's
# relative gap (default 0).
#
# Washington scenarios use a 1% gap: neither CBC nor single-threaded Gurobi
# proves even plain min set optimal at gap 0 within 10 minutes, while CBC at
# 1% reports optimal in about a minute (Richard's choice, 2026-12-04). CBC
# on one thread is deterministic, so identical compiled problems must still
# give objectives within 1e-6; reordered ones need only agree within the gap.

WA_GAP <- 0.01

# Tasmania uses 5%: no solver proves its unlocked scenarios at gap 0 within
# 10 minutes, and CBC does not prove them at 1%; at 5% CBC solves them in
# seconds, except min shortfall (about 4 minutes, so it is checked but not
# timed). Richard's choice, 2026-12-04.
TAS_GAP <- 0.05

wa_budget <- function(d, prop) {
  terra::global(d$pu, "sum", na.rm = TRUE)[[1]] * prop
}

wa_rij_problem <- function(d, memory) {
  idx <- which(!is.na(terra::values(d$pu)[, 1]))
  rij <- rij_matrix(d$pu, d$features, memory = memory)
  feats <- data.frame(id = seq_len(terra::nlyr(d$features)),
                      name = names(d$features))
  problem(terra::values(d$pu)[idx, 1], feats, rij_matrix = rij)
}

scenarios <- list(

  wa_min_set = list(
    data = "wa",
    gap = WA_GAP,
    build = function(d) {
      problem(d$pu, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  # 20% targets are infeasible once urban cells are locked out (4 features
  # have under 20% of their amount outside them), so each target is capped
  # at 90% of what lies outside the locked out cells
  wa_min_set_locked = list(
    data = "wa",
    gap = WA_GAP,
    build = function(d) {
      total <- terra::global(d$features, "sum", na.rm = TRUE)[[1]]
      outside <- terra::global(
        terra::mask(d$features, d$locked_out, maskvalues = 1), "sum",
        na.rm = TRUE
      )[[1]]
      problem(d$pu, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(pmin(0.2, 0.9 * outside / total)) %>%
        add_locked_in_constraints(d$locked_in) %>%
        add_locked_out_constraints(d$locked_out) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  wa_min_set_boundary = list(
    data = "wa",
    gap = WA_GAP,
    build = function(d) {
      problem(d$pu, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_boundary_penalties(penalty = 1e-5) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  wa_min_shortfall = list(
    data = "wa",
    gap = WA_GAP,
    build = function(d) {
      problem(d$pu, d$features) %>%
        add_min_shortfall_objective(budget = wa_budget(d, 0.1)) %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  wa_max_utility = list(
    data = "wa",
    gap = WA_GAP,
    build = function(d) {
      problem(d$pu, d$features) %>%
        add_max_utility_objective(budget = wa_budget(d, 0.1)) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  # K14: rij_matrix() for rasters with both memory settings
  wa_rij_memory_true = list(
    data = "wa",
    gap = WA_GAP,
    build = function(d) {
      wa_rij_problem(d, memory = TRUE) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  wa_rij_memory_false = list(
    data = "wa",
    gap = WA_GAP,
    build = function(d) {
      wa_rij_problem(d, memory = FALSE) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  wa_importance_rare_richness = list(
    data = "wa",
    gap = WA_GAP,
    build = function(d) {
      problem(d$pu, d$features) %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc",
    timing = FALSE,
    evaluate = function(p, s, d) {
      x <- terra::values(eval_rare_richness_importance(p, s))[, 1]
      x[!is.na(x)]
    }
  ),

  # sf planning units with raster features (exactextractr path)
  tas_min_set_sf_raster = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      problem(d$pu, d$features, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  # P15: feature amounts as sf columns and as data.frame columns
  tas_min_set_sf_columns = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      problem(d$pu_with_amounts, d$amount_columns, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  tas_min_set_df_columns = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      df <- sf::st_drop_geometry(d$pu_with_amounts)
      problem(df, d$amount_columns, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  tas_min_set_locked = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      problem(d$pu_with_amounts, d$amount_columns, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_locked_in_constraints("locked_in") %>%
        add_locked_out_constraints("locked_out") %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  # boundary_matrix() on polygons, computed inside the timed build
  tas_min_set_boundary = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      problem(d$pu_with_amounts, d$amount_columns, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_boundary_penalties(penalty = 1e-4) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  tas_connectivity = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      cm <- rescale_matrix(connectivity_matrix(d$pu, "cost"), max = 1)
      problem(d$pu_with_amounts, d$amount_columns, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_connectivity_penalties(penalty = 1, data = cm) %>%
        add_binary_decisions()
    },
    solvers = "cbc"
  ),

  tas_min_shortfall = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      b <- sum(d$pu$cost) * 0.1
      problem(d$pu_with_amounts, d$amount_columns, cost_column = "cost") %>%
        add_min_shortfall_objective(budget = b) %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc",
    # about 4 minutes per solve at 5%
    timing = FALSE
  ),

  tas_portfolio_cuts = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      problem(d$pu_with_amounts, d$amount_columns, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions() %>%
        add_cuts_portfolio(number_solutions = 5, verbose = FALSE)
    },
    solvers = "cbc"
  ),

  tas_importance_replacement = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      problem(d$pu_with_amounts, d$amount_columns, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc",
    timing = FALSE,
    evaluate = function(p, s, d) {
      x <- eval_replacement_importance(p, s[, "solution_1"])
      x$rc
    }
  ),

  tas_importance_rank = list(
    data = "tas",
    gap = TAS_GAP,
    build = function(d) {
      problem(d$pu_with_amounts, d$amount_columns, cost_column = "cost") %>%
        add_min_set_objective() %>%
        add_relative_targets(0.2) %>%
        add_binary_decisions()
    },
    solvers = "cbc",
    timing = FALSE,
    evaluate = function(p, s, d) {
      x <- eval_rank_importance(p, s[, "solution_1"], n = 5)
      x$rs
    }
  )
)
