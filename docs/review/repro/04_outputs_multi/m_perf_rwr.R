# eval_rare_richness_importance(): dense intermediates on the large problems
# it is recommended for
source("env.R")
library(Matrix)
set.seed(1)
run <- function(n_pu, n_f, density = 0.02) {
  rij <- rsparsematrix(n_f, n_pu, density, rand.x = function(n) runif(n, 1, 10))
  cost <- runif(n_pu, 1, 10)
  p <- problem(cost, data.frame(id = seq_len(n_f), name = paste0("f", seq_len(n_f))),
    rij_matrix = rij) %>% add_min_set_objective() %>%
    add_relative_targets(0.1) %>% add_binary_decisions()
  sol <- as.numeric(runif(n_pu) < 0.2)
  gc(reset = TRUE)
  t1 <- system.time(v1 <- eval_rare_richness_importance(p, sol, rescale = FALSE))[[3]]
  mem <- sum(gc()[, 6])
  # sparse version of the documented formula
  t2 <- system.time({
    m <- apply(rij, 1, max)   # kept for a like-for-like max; see below
  })[[3]]
  t3 <- system.time({
    rs <- Matrix::rowSums(rij)
    mx <- vapply(split(rij@x, factor(rij@i, levels = 0:(n_f - 1))),
      function(z) if (length(z)) max(z) else 0, numeric(1))
    w <- ifelse(mx > 0 & rs > 0, 1 / (mx * rs), 0)
    v2 <- as.numeric(crossprod(rij[, sol > 0, drop = FALSE], w))
  })[[3]]
  cat(sprintf("%7d units x %4d features: eval %.1f s (peak R memory %.0f MB);",
    n_pu, n_f, t1, mem),
    sprintf(" apply(rij, 1, max) alone %.1f s; sparse formula %.2f s; same values: %s\n",
    t2, t3, isTRUE(all.equal(unname(v1[sol > 0]), v2))))
}
run(1e5, 100)
run(2e5, 300)
