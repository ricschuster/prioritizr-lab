# add_linear_constraints(): feasibility pre-check uses signed column sums
source("env.R")
pu <- data.frame(id = 1:3, cost = c(1, 1, 1), spp = c(1, 1, 1), lc = c(5, -10, 0))
p <- problem(pu, "spp", cost_column = "cost") %>% add_min_set_objective() %>%
  add_absolute_targets(1) %>% add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
cat("a) data = c(5, -10, 0), sense '>=', threshold 4 (unit 1 alone gives 5):\n")
r <- tryCatch({ s <- suppressWarnings(solve(add_linear_constraints(p, 4, ">=", "lc"), force = TRUE)); paste("solved:", paste(s$solution_1, collapse = " ")) },
  error = function(e) paste("error:", gsub("\n", " ", conditionMessage(e))))
cat("  ", r, "\n")
cat("b) the same constraint written as '<=' on the negated data (-lc <= -4):\n")
s <- suppressWarnings(solve(add_linear_constraints(p, -4, "<=", -pu$lc), force = TRUE)); cat("   solved:", s$solution_1, "\n")
