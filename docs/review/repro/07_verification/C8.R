suppressMessages({library(prioritizr); library(Matrix)})
stopifnot(as.character(packageVersion("prioritizr")) == "9.0.1.2")
set.seed(1)
# 1-D line of 5 PUs: 1-2-3-4-5; one feature only in PU 3; k = 1
n <- 5
pu <- data.frame(id = 1:n, cost = c(1, 1, 1, 1, 1), locked_in = c(FALSE,FALSE,TRUE,FALSE,FALSE))
spp <- data.frame(id = 1L, name = "f")
rij <- data.frame(pu = 3L, species = 1L, amount = 1)
adj <- sparseMatrix(i = c(1,2,3,4), j = c(2,3,4,5), x = 1, dims = c(n,n), symmetric = TRUE)
run <- function(lock, clamp) {
  p <- problem(pu, spp, rij, cost_column = "cost") |>
    add_min_set_objective() |> add_absolute_targets(1) |> add_binary_decisions() |>
    add_neighbor_constraints(k = 1, clamp = clamp, data = adj) |>
    add_highs_solver(verbose = FALSE)
  if (lock) p <- add_locked_in_constraints(p, "locked_in")
  s <- solve(p, force = TRUE)
  o <- compile(p)
  A <- o$A(); nrow0 <- which(o$row_ids() == "n")
  coef3 <- A[nrow0[3], 3]; nbr3 <- sum(A[nrow0[3], -3])
  cat(sprintf("lock=%-5s clamp=%-5s sol=%s cost=%g  row3: coef_x3=%g sum_nbr_coefs=%g\n",
    lock, clamp, paste(s$solution_1, collapse=""), sum(s$solution_1), coef3, nbr3))
}
for (lock in c(FALSE, TRUE)) for (clamp in c(FALSE, TRUE)) run(lock, clamp)
