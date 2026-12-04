# T5: Cohon calibration tests (tests/testthat/test_calibrate_cohon_method.R)
# Shows, for the two min set tests at e128ed9f:
#  - how long each calibrate_cohon_penalty() call takes,
#  - the actual values compared at :69 (tolerance = 300) and :129-132 (<= 800),
#  - how far off the calibrated penalty could be and still pass those checks.
# Run: R_LIBS=<lib with prioritizr 9.0.1.2> Rscript T5.R
suppressPackageStartupMessages({library(prioritizr); library(testthat)})
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")
set.seed(500)
sim_pu_raster <- get_sim_pu_raster()
sim_features <- get_sim_features()
gap <- 0.02
bd <- boundary_matrix(sim_pu_raster)
p1 <- problem(sim_pu_raster, sim_features) %>%
  add_min_set_objective() %>% add_relative_targets(0.6) %>%
  add_binary_decisions() %>%
  add_cbc_solver(gap = gap, verbose = FALSE, control = list(RandomC = 500))
p2 <- p1 %>% add_boundary_penalties(penalty = 1, data = bd)

## test 1 (:22, :69)
t_robust <- system.time(
  x <- calibrate_cohon_penalty(p2, verbose = FALSE, approx = FALSE))[["elapsed"]]
s1 <- solve(p1)
s2 <- suppressWarnings(p2 %>% add_min_penalties_objective(1e6) %>%
  add_default_solver(gap = gap, verbose = FALSE, start_solution = s1) %>%
  solve(run_checks = FALSE))
dc <- abs(eval_cost_summary(p2, s1)$cost - eval_cost_summary(p2, s2)$cost)
db <- abs(eval_boundary_summary(p2, s1, data = bd)$boundary -
          eval_boundary_summary(p2, s2, data = bd)$boundary)
y <- dc / db
cat(sprintf("\n[test 1] robust calibrate time: %.1f s\n", t_robust))
cat(sprintf("[test 1] x (calibrated) = %.4f, y (reference) = %.4f\n", x[[1]], y))
# edition 3 expect_equal -> waldo: tolerance is relative to mean(abs(y))
# when that exceeds tolerance (y > 300 here), so :69 is |x - y| / y < 300.
pass <- function(v) local({
  testthat::local_edition(3)
  tryCatch({expect_equal(v, y, tolerance = 300); TRUE},
           expectation_failure = function(e) FALSE)
})
cand <- c(0, -y, y / 100, y * 10, y * 100, y * 299, y * 302)
for (v in cand) cat(sprintf("  x = %10.4f would %s :69\n", v,
  if (pass(v)) "PASS" else "FAIL"))

## test 2 (:90-92, :129-132)
t_approx <- system.time(
  ya <- calibrate_cohon_penalty(p2, verbose = FALSE, approx = TRUE))[["elapsed"]]
cat(sprintf("\n[test 2] approx calibrate time: %.1f s\n", t_approx))
cat(sprintf("[test 2] robust = %.4f, approx = %.4f, |diff| = %.4f (limit 800)\n",
  x[[1]], ya[[1]], abs(x[[1]] - ya[[1]])))
cat(sprintf("[test 2] approx could be anywhere in [%.1f, %.1f] and pass,\n",
  x[[1]] - 800, x[[1]] + 800))
cat(sprintf("         i.e. %.2fx to %.2fx the robust value\n", (x[[1]] - 800) / x[[1]], (x[[1]] + 800) / x[[1]]))
print(attributes(x)[c("solution_1_objective", "solution_1_penalty",
                      "solution_2_objective", "solution_2_penalty")])
print(attributes(ya)[c("solution_1_objective", "solution_1_penalty",
                       "solution_2_objective", "solution_2_penalty")])
