suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
base <- problem(pu, f) %>% add_relative_targets(0.1) %>% add_binary_decisions()
s0 <- solve(base %>% add_min_set_objective() %>% add_highs_solver(gap = 0, verbose = FALSE))
try_solver <- function(label, p) {
  o <- compile(p)
  r <- try(solve(p), silent = TRUE)
  msg <- if (inherits(r, "try-error")) paste("ERROR:", gsub("\n", " ", conditionMessage(attr(r, "condition")))) else
    paste("ok, objective", round(attr(r, "objective"), 2))
  cat(sprintf("%-40s ncol %d: %s\n", label, o$ncol(), msg))
}
budget <- 0.1 * sum(values(pu), na.rm = TRUE)
for (sv in c("highs", "gurobi", "cbc")) {
  add_sv <- switch(sv,
    highs = function(x) add_highs_solver(x, gap = 0, start_solution = s0, verbose = FALSE),
    gurobi = function(x) add_gurobi_solver(x, gap = 0, start_solution = s0, verbose = FALSE),
    cbc = function(x) add_cbc_solver(x, gap = 0, start_solution = s0, verbose = FALSE))
  try_solver(paste(sv, "min set"), base %>% add_min_set_objective() %>% add_sv())
  try_solver(paste(sv, "min shortfall"), base %>% add_min_shortfall_objective(budget) %>% add_sv())
  try_solver(paste(sv, "min set + boundary"), base %>% add_min_set_objective() %>%
    add_boundary_penalties(1) %>% add_sv())
}
