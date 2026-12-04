library(prioritizr)
p <- problem(get_sim_pu_raster(), get_sim_features()) |> add_min_set_objective() |> add_relative_targets(0.1) |> add_binary_decisions()
r <- try(add_scip_solver(p, gap = 0)); print(r)
