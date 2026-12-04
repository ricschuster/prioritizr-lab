suppressPackageStartupMessages(library(prioritizr))
stopifnot(as.character(packageVersion("prioritizr")) == "9.0.1.2")
set.seed(1)
pu <- data.frame(id = 1:3, cost = c(10, 10, 10), f1 = c(1, 1, 1))
spec <- data.frame(id = 1, name = "f1")
rij <- data.frame(pu = 1:3, species = 1, amount = 1)
base <- problem(pu, spec, rij, cost_column = "cost") %>%
  add_min_set_objective() %>% add_absolute_targets(1) %>% add_binary_decisions()
show <- function(lbl, m, fun) {
  o <- compile(fun(base, 2, data = m))
  cat(lbl, ": obj =", round(o$obj(), 3), " ncol =", o$ncol(), "\n")
}
D1 <- Matrix::Matrix(0, 3, 3, sparse = TRUE); D1[1, 1] <- 5      # diagonal only
D2 <- Matrix::Matrix(0, 3, 3, sparse = TRUE); D2[1, 2] <- 5      # off-diag only
cat("baseline obj:", compile(base)$obj(), "\n")
show("asym diag D11=5,p=2", D1, add_asym_connectivity_penalties)
show("sym  diag D11=5,p=2", D1, add_connectivity_penalties)
show("asym D12=5,p=2     ", D2, add_asym_connectivity_penalties)
show("sym  D12=5 (D21=5) ", D2 + Matrix::t(D2), add_connectivity_penalties)
# documented asym formula for diagonal: p*X1*D11 - p*X1*X1*D11 = 0 for binary X1
# solve: unit 1 with diagonal should be chosen (all costs equal, target needs 1 unit)
s <- solve(add_asym_connectivity_penalties(base, 2, data = D1) %>% add_highs_solver(verbose = FALSE), force = TRUE)
cat("asym diag solution:", s$solution_1, " objective:", attr(s, "objective"), "\n")
# max-utility sense
mb <- problem(pu, spec, rij, cost_column = "cost") %>% add_max_utility_objective(budget = 10) %>% add_binary_decisions()
o <- compile(add_asym_connectivity_penalties(mb, 2, data = D1)); cat("max_utility asym diag obj:", round(o$obj(),3), o$modelsense(), "\n")
o <- compile(add_connectivity_penalties(mb, 2, data = D1)); cat("max_utility sym diag obj:", round(o$obj(),3), "\n")
# diagonal alongside real asymmetric data (no warning): D12=5 plus D11=5
D3 <- D2; D3[1, 1] <- 5
show("asym D12=5 + D11=5 ", D3, add_asym_connectivity_penalties)
