suppressPackageStartupMessages({library(prioritizr); library(terra); library(Matrix)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
# 3 PUs, budget 1 => pick exactly one (max objectives)
pu  <- rast(matrix(c(1, 1, 1)))
f1  <- rast(matrix(c(10, 4, 0)))
f2  <- rast(matrix(c(0, 4, 10)))
mk <- function(f) problem(pu, f) %>% add_max_wtd_sum_objective(budget = 1) %>% add_binary_decisions()
# brute force with best=10, worst=0, w=1, rescale => w_o = 0.1, ref = best
sols <- expand.grid(a = 0:1, b = 0:1, c = 0:1); sols <- sols[rowSums(sols) <= 1, ]
v1 <- as.matrix(sols) %*% c(10, 4, 0); v2 <- as.matrix(sols) %*% c(0, 4, 10)
sh <- cbind(pmax(10 - v1, 0), pmax(10 - v2, 0)) * 0.1
bf <- cbind(sols, v1, v2, wmax = apply(sh, 1, max), wsum = rowSums(sh)); print(bf)
cap <- new.env()
trace("rcpp_convert_ref_point_method", where = asNamespace("prioritizr"), print = FALSE,
      exit = quote(assign("mo", returnValue(), envir = get("cap", globalenv()))))
for (sv in c("gurobi", "highs", "cbc")) {
  mp <- multi_problem(o1 = mk(f1), o2 = mk(f2)) %>% add_ref_point_approach(verbose = FALSE)
  mp <- switch(sv, gurobi = add_gurobi_solver(mp, gap = 0, verbose = FALSE),
               highs = add_highs_solver(mp, gap = 0, verbose = FALSE),
               cbc = add_cbc_solver(mp, gap = 0, verbose = FALSE))
  s <- solve(mp, run_checks = FALSE)
  cat(sv, ": selection =", c(values(s)), " objectives =", attr(s, "objective")[1, ], "\n")
}
untrace("rcpp_convert_ref_point_method", where = asNamespace("prioritizr"))
# inspect compiled rows
op <- prioritizr:::OptimizationProblem$new(ptr = cap$mo$opt)
A <- op$A(); ids <- op$row_ids(); cid <- op$col_ids()
cat("col ids:", cid, "\nlb:", op$lb(), "\nub:", op$ub(), "\n")
for (r in which(ids %in% c("rsh", "max"))) {
  cat(ids[r], ":", paste(round(A[r, ], 4), collapse = " "), op$sense()[r], op$rhs()[r], "\n")
}
print(cap$mo$obj)
# solve converted model with gurobi stage by stage, as package does, and with flipped sense
run <- function(sense) {
  m <- list(A = A, rhs = op$rhs(), sense = sense, lb = op$lb(), ub = op$ub(), vtype = op$vtype(),
            modelsense = "min", obj = cap$mo$obj[1, ])
  r1 <- gurobi::gurobi(m, list(OutputFlag = 0))
  m2 <- m; m2$A <- rbind(A, cap$mo$obj[1, ]); m2$rhs <- c(m$rhs, r1$objval + 1e-9)
  m2$sense <- c(sense, "<="); m2$obj <- cap$mo$obj[2, ]
  r2 <- gurobi::gurobi(m2, list(OutputFlag = 0))
  cat("stage1 min mobj =", r1$objval, "; final x =", round(r2$x, 4), "\n")
}
cat("as shipped:\n"); run(op$sense())
sn <- op$sense(); sn[ids == "max"] <- ">="
cat("with max rows flipped to >=:\n"); run(sn)
