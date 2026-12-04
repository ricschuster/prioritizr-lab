suppressMessages(library(prioritizr)); OptimizationProblem <- prioritizr:::OptimizationProblem
l <- list(
  modelsense = "min", number_of_features = 1, number_of_planning_units = 3,
  number_of_zones = 1, A_i = c(0L, 0L, 0L), A_j = c(0L, 1L, 2L),
  A_x = c(1, 1, 1), obj = c(1, 2, 3), lb = c(0, 0, 0), ub = c(1, 1, 1),
  rhs = 2, compressed_formulation = TRUE, sense = ">=", vtype = rep("B", 3),
  row_ids = "spp_target", col_ids = rep("pu", 3), obj_id = "min_set")
o <- optimization_problem(l)
# append an all-zero row (what drop0() yields for an all-zero objective)
o$append_linear_constraints(rhs = 10, sense = "<=",
  A = Matrix::drop0(Matrix::sparseMatrix(i = rep(1, 3), j = 1:3, x = c(0, 0, 0), dims = c(1, 3))),
  row_ids = "h1")
o$append_linear_constraints(rhs = 1, sense = "<=",
  A = Matrix::sparseMatrix(i = rep(1, 3), j = 1:3, x = c(5, 5, 5), dims = c(1, 3)),
  row_ids = "h2")
cat("after 2 appends: nrow =", o$nrow(), "\n"); print(as.matrix(o$A())); print(o$rhs())
o$remove_last_linear_constraint(); o$remove_last_linear_constraint()
cat("after 2 removes: nrow =", o$nrow(), "\n"); print(as.matrix(o$A())); print(o$rhs())
