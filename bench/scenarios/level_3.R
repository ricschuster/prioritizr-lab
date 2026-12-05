# Level 3: NPLCC at 500 m (102,242 planning units, 72 species), prepared
# once into bench/data/nplcc/ by bench/R/prepare_nplcc.R.
#
# Same scenario format as level_2.R. The min set scenario repeats the
# published benchmark's problem (prioritizr/benchmark release v0.0.5:
# 10% relative targets, binary decisions, 5% gap, one thread) so that our
# numbers can be put next to the 2022 ones; the boundary scenario uses the
# published penalty of 1e-3 on the unscaled boundary matrix.
#
# 5% is the published gap. CBC on one thread is deterministic, so identical
# compiled problems must still give objectives within 1e-6; reordered ones
# need only agree within the gap.

NPLCC_GAP <- 0.05

nplcc_min_set <- function(d) {
  problem(d$pu, d$species, cost_column = "cost") %>%
    add_min_set_objective() %>%
    add_relative_targets(0.1) %>%
    add_binary_decisions()
}

nplcc_min_set_boundary <- function(d) {
  nplcc_min_set(d) %>%
    add_boundary_penalties(penalty = 1e-3, data = d$boundary)
}

scenarios <- list(

  nplcc_500_min_set = list(
    data = "nplcc_500",
    gap = NPLCC_GAP,
    build = nplcc_min_set,
    solvers = "cbc"
  ),

  nplcc_500_min_set_boundary = list(
    data = "nplcc_500",
    gap = NPLCC_GAP,
    build = nplcc_min_set_boundary,
    solvers = "cbc"
  )
)
