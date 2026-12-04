suppressMessages({library(prioritizr); library(terra); library(Matrix)})
# 4 x 4 grid, cost 1 everywhere, one feature with amount 1 everywhere, target 4 units
r <- rast(nrows = 4, ncols = 4, vals = 1, crs = "local", extent = ext(0, 4, 0, 4))
f <- r; names(f) <- "a"
set.seed(5)
D <- matrix(0, 16, 16)
D[sample(256, 60)] <- runif(60)      # asymmetric off-diagonal connectivity
diag(D) <- c(rep(0, 12), rep(5, 4))  # strong self-recruitment in cells 13-16
p0 <- problem(r, f) %>% add_min_set_objective() %>% add_absolute_targets(4) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
pen <- 1
documented <- function(x) {          # cost + p * (sum_ij x_i D_ij - sum_ij x_i x_j D_ij)
  sum(x) + pen * (sum(x * rowSums(D)) - sum(D * outer(x, x)))
}
for (d in c("with diagonal", "diagonal zeroed")) {
  Dm <- if (d == "with diagonal") D else { D2 <- D; diag(D2) <- 0; D2 }
  p <- p0 %>% add_asym_connectivity_penalties(pen, data = Dm)
  s <- solve(p, force = TRUE); x <- values(s, mat = FALSE)
  cat(sprintf("%-16s cells %-14s solver objective %7.3f, documented formula %7.3f, diag term -p*sum(D_ii x_i) %6.2f\n",
    d, paste(which(x == 1), collapse = ","), attr(s, "objective"), documented(x),
    -pen * sum(diag(Dm) * x)))
}
