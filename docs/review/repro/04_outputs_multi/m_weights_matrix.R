# approach_weights_matrix() keeps rows that are multiples of each other,
# although add_wtd_sum_approach() normalizes each row by its sum, so these
# rows give the same problem; and add_wtd_sum_approach() accepts all-zero
# weights
source("env.R")
w <- approach_weights_matrix(2, 5)
print(w)
wn <- round(w / rowSums(w), 10)
cat("rows:", nrow(w), " distinct after normalizing by row sum:",
  nrow(unique(wn)), "\n")
w3 <- approach_weights_matrix(3, 5)
cat("3 problems, 5 values: rows", nrow(w3), " distinct after normalizing:",
  nrow(unique(round(w3 / rowSums(w3), 10))), "\n")
# all-zero weights
pu <- get_sim_pu_raster(); f <- get_sim_features()
p1 <- problem(pu, f[[1:3]]) %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions()
p2 <- problem(pu, f[[4:5]]) %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions()
r <- tryCatch({
  s <- solve(multi_problem(p1, p2) %>% add_wtd_sum_approach(c(0, 0)) %>%
    add_highs_solver(verbose = FALSE))
  "solved"
}, error = function(e) conditionMessage(e))
cat("weights c(0, 0):", gsub("\n", " ", r), "\n")
