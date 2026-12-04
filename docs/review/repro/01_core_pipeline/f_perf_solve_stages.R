suppressMessages({library(prioritizr); library(terra)})
# R-side stages of solve() on a larger formulation (no solver run)
set.seed(1)
n <- 400  # 160,000 cells
pu <- rast(nrows = n, ncols = n, xmin = 0, xmax = n, ymin = 0, ymax = n, vals = runif(n * n, 1, 10), crs = "local")
f <- rast(lapply(1:20, function(i) rast(pu, vals = rbinom(n * n, 1, 0.1) * runif(n * n))))
names(f) <- paste0("f", 1:20)
p <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions() %>% add_boundary_penalties(0.001)
st <- function(e) system.time(e, gcFirst = FALSE)[[3]]
t1 <- st(o <- compile(p))
cat(sprintf("compiled: %d rows, %d cols, %d nonzeros; compile %.2f s (boundary data cached after this)\n", o$nrow(), o$ncol(), o$ncell(), t1))
t2 <- st(o <- compile(p))
t_A <- st(A <- o$A())
t_pre <- st(suppressMessages(presolve_check(o)))
res <- sapply(c("highs", "gurobi", "cbc", "cplex"), function(sv) {
  q <- switch(sv, highs = add_highs_solver(p, verbose = FALSE), gurobi = add_gurobi_solver(p, verbose = FALSE),
    cbc = add_cbc_solver(p, verbose = FALSE), cplex = add_cplex_solver(p, verbose = FALSE))
  st(q$solver$calculate(o))
})
cat(sprintf("second compile %.2f | o$A() %.2f | presolve_check %.2f | solver calculate: %s | gc %.2f s\n",
  t2, t_A, t_pre, paste(names(res), sprintf("%.2f", res), collapse = ", "), st(gc())))
