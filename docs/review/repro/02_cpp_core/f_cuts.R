suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
p <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
s <- solve(p %>% add_cuts_portfolio(3))
v <- sapply(names(s), function(n) values(s[[n]], mat = FALSE))
v[is.na(v)] <- 0
k <- colSums(v); cost <- colSums(v * values(pu, mat = FALSE), na.rm = TRUE)
cat("selected per solution:", k, "\ncost per solution:", round(cost, 1), "\n")
cat("overlap sol2 with sol1:", sum(v[,1] & v[,2]), " (k1-1)/2 =", (k[1]-1)/2, "\n")
cat("overlap sol3 with sol1:", sum(v[,1] & v[,3]), " overlap sol3 with sol2:", sum(v[,2] & v[,3]), "\n")
# what a correct no-good cut gives: re-solve with the canonical cut added manually
o <- compile(p); x1 <- v[!is.na(values(pu, mat = FALSE)), 1]
A <- Matrix::sparseMatrix(i = rep(1, o$ncol()), j = seq_len(o$ncol()), x = 2 * x1 - 1, dims = c(1, o$ncol()))
o$append_linear_constraints(rhs = sum(x1) - 1, sense = "<=", A = A, row_ids = "cut")
r <- highs::highs_solve(L = o$obj(), lower = o$lb(), upper = o$ub(),
  A = o$A(), lhs = ifelse(o$sense() == "<=", -Inf, o$rhs()), rhs = ifelse(o$sense() == ">=", Inf, o$rhs()),
  types = rep("I", o$ncol()), maximum = FALSE)
cat("canonical-cut second solution: cost", round(r$objective_value, 1), " selected", sum(round(r$primal_solution)),
    " overlap with sol1", sum(round(r$primal_solution) & x1), "\n")
