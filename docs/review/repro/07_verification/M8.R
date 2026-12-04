suppressPackageStartupMessages(library(prioritizr))
stopifnot(as.character(packageVersion("prioritizr")) == "9.0.1.2")
set.seed(1)
try_show <- function(label, expr) {
  r <- tryCatch(expr, error = function(e) e)
  if (inherits(r, "error")) cat(label, ": ERROR:", conditionMessage(r), "\n")
  else { cat(label, ": OK\n"); print(as.matrix(r)) }
}
cat("== Sub-claim 1: single shared edge ==\n")
d1 <- data.frame(id1 = 1L, id2 = 2L, boundary = 1)
try_show("one edge, one direction (conn)", marxan_connectivity_data_to_matrix(NULL, d1))
try_show("one edge, one direction (bnd)", marxan_boundary_data_to_matrix(NULL, d1))
d2 <- data.frame(id1 = c(1L, 2L), id2 = c(2L, 1L), boundary = c(1, 1))
try_show("one edge, both directions (conn)", marxan_connectivity_data_to_matrix(NULL, d2))
d3 <- data.frame(id1 = c(1L, 1L, 2L), id2 = c(1L, 2L, 2L), boundary = c(4, 1, 4))
try_show("one edge + diagonals (bnd)", marxan_boundary_data_to_matrix(NULL, d3))
d4 <- data.frame(id1 = c(1L, 2L), id2 = c(2L, 3L), boundary = c(1, 1))
try_show("two edges (conn)", marxan_connectivity_data_to_matrix(NULL, d4))
try_show("one edge asymmetric (symmetric=FALSE)",
  marxan_connectivity_data_to_matrix(NULL, d1, symmetric = FALSE))
# through problem functions
pu <- data.frame(id = 1:3, cost = c(1, 2, 3))
ft <- data.frame(id = 1L, name = "sp")
rij <- data.frame(pu = 1:3, species = 1L, amount = 1)
p <- problem(pu, ft, rij, cost_column = "cost") |>
  add_min_set_objective() |> add_absolute_targets(1) |>
  add_binary_decisions() |> add_default_solver(verbose = FALSE)
try_show("add_boundary_penalties one edge",
  { q <- add_boundary_penalties(p, 1, data = d1); compile(q)$A() })
try_show("add_connectivity_penalties one edge",
  { q <- add_connectivity_penalties(p, 1, data = d1); compile(q)$A() })
sol <- data.frame(solution_1 = c(1, 0, 0))
try_show("eval_boundary_summary one edge",
  eval_boundary_summary(p, sol, data = d1))
try_show("eval_connectivity_summary one edge",
  eval_connectivity_summary(p, sol, data = d1))

cat("\n== Sub-claim 2: column order ==\n")
dd <- data.frame(id1 = c(1L, 2L, 3L), id2 = c(2L, 3L, 4L), boundary = c(3, 1, 2))
ref <- marxan_connectivity_data_to_matrix(NULL, dd)
re <- dd[, c("boundary", "id1", "id2")]
r2 <- tryCatch(marxan_connectivity_data_to_matrix(NULL, re), error = function(e) e)
if (inherits(r2, "error")) cat("reordered int: ERROR", conditionMessage(r2), "\n") else {
  cat("reordered int (boundary,id1,id2): reference\n"); print(as.matrix(ref))
  cat("result\n"); print(as.matrix(r2))
  cat("identical to reference:", isTRUE(all.equal(as.matrix(ref), as.matrix(r2))), "\n")
}
re2 <- dd[, c("id2", "id1", "boundary")]
r3 <- marxan_connectivity_data_to_matrix(NULL, re2)
cat("swap id1/id2 symmetric -> same:", isTRUE(all.equal(as.matrix(ref), as.matrix(r3))), "\n")
r3a <- marxan_connectivity_data_to_matrix(NULL, re2, symmetric = FALSE)
r3b <- marxan_connectivity_data_to_matrix(NULL, dd, symmetric = FALSE)
cat("swap id1/id2 asymmetric -> same:", isTRUE(all.equal(as.matrix(r3a), as.matrix(r3b))), "\n")
dn <- dd; dn$boundary <- c(0.5, 1.5, 2.5)
r4 <- tryCatch(marxan_connectivity_data_to_matrix(NULL, dn[, c("boundary","id1","id2")]), error = function(e) e)
cat("reordered non-integer:", if (inherits(r4, "error")) paste("ERROR", conditionMessage(r4)) else "OK", "\n")
r5 <- tryCatch(marxan_connectivity_data_to_matrix(NULL, cbind(dd, extra = 1)), error = function(e) e)
cat("extra column:", if (inherits(r5, "error")) paste("ERROR", conditionMessage(r5)) else "OK", "\n")
# silent wrong via add_boundary_penalties with problem (dims fixed to 4 PUs)
pu4 <- data.frame(id = 1:4, cost = c(1, 1, 1, 1))
p4 <- problem(pu4, ft, data.frame(pu = 1:4, species = 1L, amount = 1), cost_column = "cost") |>
  add_min_set_objective() |> add_absolute_targets(1) |> add_binary_decisions()
dd2 <- data.frame(id1 = c(1L, 2L, 3L), id2 = c(2L, 3L, 4L), boundary = c(3, 1, 2))
s <- data.frame(solution_1 = c(1, 1, 0, 0))
e1 <- eval_boundary_summary(p4, s, data = dd2)
e2 <- tryCatch(eval_boundary_summary(p4, s, data = dd2[, c("boundary","id1","id2")]), error = function(e) e)
cat("eval_boundary_summary correct order:", e1$boundary, "\n")
cat("eval_boundary_summary reordered:", if (inherits(e2, "error")) paste("ERROR", conditionMessage(e2)) else e2$boundary, "\n")
