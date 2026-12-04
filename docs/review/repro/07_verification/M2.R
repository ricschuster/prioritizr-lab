suppressPackageStartupMessages({library(prioritizr); library(sf)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(500)
pu <- get_sim_pu_polygons(); feat <- get_sim_features()
bm_raw <- boundary_matrix(pu)
cat("max raw bm entry:", max(bm_raw@x), "\n")
mk <- function() problem(pu, feat, cost_column = "cost") |>
  add_min_set_objective() |> add_relative_targets(0.2) |>
  add_boundary_penalties(penalty = 50) |> add_binary_decisions() |>
  add_gurobi_solver(verbose = FALSE, gap = 0, time_limit = 20)
sol0 <- data.frame(solution_1 = rep(c(1, 0), length.out = nrow(pu)))
# order A: solve first, then summary
pA <- mk()
sA <- solve(pA, force = TRUE)
cat("A: after solve, boundary cached is waiver? ", inherits(pA$get_data("boundary"), "Waiver"), "\n")
bA <- eval_boundary_summary(pA, sA[, "solution_1"])
cat("A: max cached after summary:", max(pA$get_data("boundary")@x), "\n")
# order B: summary first (with arbitrary solution), then solve
pB <- mk()
bB0 <- eval_boundary_summary(pB, sol0)
sB <- solve(pB, force = TRUE)
bB <- eval_boundary_summary(pB, sB[, "solution_1"])
# order C: compile/calc cache via a solve, then summary on fresh solution
pC <- mk()
invisible(compile(pC))
cat("C: after compile cached is waiver?", inherits(pC$get_data("boundary"), "Waiver"), "\n")
if (!inherits(pC$get_data("boundary"), "Waiver"))
  cat("C: max cached after compile:", max(pC$get_data("boundary")@x), "\n")
bC <- eval_boundary_summary(pC, sA[, "solution_1"])
cat("A summary:", bA$boundary, " C summary (same sol, after compile):", bC$boundary, "\n")
cat("A objective:", attr(sA, "objective"), " n selected:", sum(sA$solution_1), "\n")
cat("B objective:", attr(sB, "objective"), " n selected:", sum(sB$solution_1), "\n")
cat("A vs B solutions identical:", identical(sA$solution_1, sB$solution_1), "\n")
cat("A summary boundary:", bA$boundary, " B summary boundary:", bB$boundary, "\n")
# reference: explicit data
pR <- problem(pu, feat, cost_column = "cost") |> add_min_set_objective() |>
  add_relative_targets(0.2) |> add_boundary_penalties(50, data = bm_raw) |>
  add_binary_decisions() |> add_gurobi_solver(verbose = FALSE, gap = 0, time_limit = 20)
sR <- solve(pR)
cat("explicit raw data objective:", attr(sR, "objective"), " same sol as B:", identical(sR$solution_1, sB$solution_1), "\n")
