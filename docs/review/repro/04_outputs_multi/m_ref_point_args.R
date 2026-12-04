# add_ref_point_approach(): argument combinations that the documentation
# allows but the code cannot run
source("env.R")
pu <- get_sim_pu_raster()
f <- get_sim_features()
b <- terra::global(pu, "sum", na.rm = TRUE)[[1]] * 0.3
p1 <- problem(pu, f[[1:3]]) %>%
  add_min_shortfall_objective(b) %>%
  add_relative_targets(0.4) %>%
  add_binary_decisions()
p2 <- problem(pu, f[[4:5]]) %>%
  add_min_shortfall_objective(b) %>%
  add_relative_targets(0.45) %>%
  add_binary_decisions()
mp <- multi_problem(p1 = p1, p2 = p2)
try_solve <- function(label, expr) {
  r <- tryCatch({
    s <- suppressMessages(solve(
      eval(expr) %>% add_highs_solver(gap = 0, verbose = FALSE)
    ))
    paste("solved; objective", paste(round(attr(s, "objective"), 4),
      collapse = " / "))
  }, error = function(e) paste("ERROR:", conditionMessage(e)))
  cat(label, "\n   ", gsub("\n", " ", r), "\n")
}
try_solve("a) defaults", quote(add_ref_point_approach(mp, verbose = FALSE)))
try_solve("b) ref_points vector, no weights",
  quote(add_ref_point_approach(mp, ref_points = c(0.5, 0.5), verbose = FALSE)))
try_solve("c) ref_points matrix (2 rows), no weights",
  quote(add_ref_point_approach(mp, ref_points = matrix(c(0.5, 0.5, 0.2, 0.2),
    ncol = 2, byrow = TRUE), verbose = FALSE)))
try_solve("d) rescale = FALSE, defaults otherwise",
  quote(add_ref_point_approach(mp, rescale = FALSE, verbose = FALSE)))
try_solve("e) rescale = FALSE, weights and ref_points given",
  quote(add_ref_point_approach(mp, weights = c(1, 1), ref_points = c(0.5, 0.5),
    rescale = FALSE, verbose = FALSE)))
try_solve("f) rescale = FALSE, best and worst given",
  quote(add_ref_point_approach(mp, weights = c(1, 1), best = c(0, 0),
    worst = c(3, 2), rescale = FALSE, verbose = FALSE)))
try_solve("g) weights c(1, 0)",
  quote(add_ref_point_approach(mp, weights = c(1, 0), verbose = FALSE)))
