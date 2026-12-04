# locked constraints vs decision bounds
source("env.R")
pu <- get_sim_pu_raster(); f <- get_sim_features()
p <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_highs_solver(gap = 0, verbose = FALSE)
run <- function(q, lab) {
  r <- tryCatch({
    o <- compile(q); s <- solve(q, force = TRUE)
    v <- terra::values(s)[, 1]
    sprintf("solved; cell 1 = %s, cell 2 = %s, bounds cell1 [%s, %s]", v[1], v[2], o$lb()[1], o$ub()[1])
  }, error = function(e) paste("error:", gsub("\n", " ", conditionMessage(e))),
     warning = function(w) paste("warning:", gsub("\n", " ", conditionMessage(w))))
  cat(lab, ": ", r, "\n", sep = "")
}
run(p %>% add_binary_decisions() %>% add_locked_in_constraints(1) %>% add_locked_out_constraints(1), "a) cell 1 locked in and out")
run(p %>% add_semicontinuous_decisions(0.5) %>% add_locked_in_constraints(1), "b) semicontinuous(0.5) + locked in")
run(p %>% add_binary_decisions() %>% add_manual_locked_constraints(data.frame(pu = 1, status = 0.5)), "c) binary + manual status 0.5")
run(p %>% add_binary_decisions() %>% add_manual_locked_constraints(data.frame(pu = 1, status = 2)), "d) binary + manual status 2")
run(p %>% add_proportion_decisions() %>% add_manual_locked_constraints(data.frame(pu = 1, status = -1)), "e) proportion + manual status -1")
run(p %>% add_binary_decisions() %>% add_manual_locked_constraints(data.frame(pu = c(1, 1), status = c(1, 0))), "f) manual: cell 1 listed twice, status 1 then 0")
cat("g) logical locked_in with NA:\n")
li <- rep(FALSE, terra::ncell(pu)); li[1] <- TRUE; li[2] <- NA
print(tryCatch({add_locked_in_constraints(p, li); "accepted"}, error = function(e) conditionMessage(e)))
