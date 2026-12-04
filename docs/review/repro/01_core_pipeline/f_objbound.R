suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
p <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions()
s <- solve(p %>% add_gurobi_solver(gap = 0.1, verbose = FALSE))
cat("gurobi: gap attr =", attr(s, "gap"), " objbound attr =", attr(s, "objbound"),
    " objective =", attr(s, "objective"), "\n")
# what gurobi itself reports as the bound
o <- compile(p)
m <- list(modelsense = o$modelsense(), vtype = o$vtype(), obj = o$obj(), A = o$A(),
  rhs = o$rhs(), sense = o$sense(), lb = o$lb(), ub = o$ub())
r <- gurobi::gurobi(m, list(OutputFlag = 0, MIPGap = 0.1))
cat("gurobi direct: objval =", r$objval, " objbound =", r$objbound, " mipgap =", r$mipgap, "\n")
