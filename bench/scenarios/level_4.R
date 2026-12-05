# Level 4: NPLCC at 5000, 1500, 500 and 200 m (1,478; 12,902; 102,242;
# 606,180 planning units), for scaling curves. On demand, three timing runs
# per version (results labelled indicative).
#
# Same recipes as level_3.R: the published benchmark's min set problem (10%
# relative targets, binary decisions, 5% gap) with and without a boundary
# penalty of 1e-3 on the unscaled boundary matrix. The 500 m scenarios repeat
# level 3's under level 4 names, so a scaling curve comes from one run.
#
# Memory: at 500 m one solve peaks at 5.3 GiB (1.1 GiB after compile()); the
# 200 m min set solve was killed at 14.4 GiB on a 15 GiB machine and needs
# about 30 GiB, the boundary scenario more. Run the 200 m scenarios only on a
# machine with 64 GiB or more; elsewhere select the others with
#   --scenarios '_(5000|1500|500)_'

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

scenarios <- list()
for (size in c(5000, 1500, 500, 200)) {
  scenarios[[sprintf("nplcc_%d_min_set", size)]] <- list(
    data = sprintf("nplcc_%d", size), gap = NPLCC_GAP,
    build = nplcc_min_set, solvers = "cbc"
  )
  scenarios[[sprintf("nplcc_%d_min_set_boundary", size)]] <- list(
    data = sprintf("nplcc_%d", size), gap = NPLCC_GAP,
    build = nplcc_min_set_boundary, solvers = "cbc"
  )
}
rm(size)
