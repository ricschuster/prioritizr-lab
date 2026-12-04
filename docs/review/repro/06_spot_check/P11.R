# P11 spot check: solve() on a multi_problem() with no approach.
# Shows that the intended "must have an approach" check in
# R/solve.R:381 (at e128ed9f) never fires because it reads the misspelled
# field `a$appraoch` (NULL on the R6 object, so !is.Waiver(NULL) is TRUE),
# and that solve() then fails later with a generic R error instead.
# Run: R_LIBS=<lib with prioritizr e128ed9f> Rscript P11.R
suppressPackageStartupMessages(library(prioritizr))
cat("prioritizr version:", format(packageVersion("prioritizr")), "\n")

costs <- terra::rast(matrix(c(1, 2, NA, 3), ncol = 4))
spp <- c(
  terra::rast(matrix(c(1, 2, 0, 0), ncol = 4)),
  terra::rast(matrix(c(NA, 0, 1, 1), ncol = 4))
)
names(spp) <- make.unique(names(spp))
p <- multi_problem(
  obj1 = problem(costs, spp) %>%
    add_min_set_objective() %>%
    add_absolute_targets(c(1, 1)) %>%
    add_binary_decisions(),
  obj2 = problem(costs, spp) %>%
    add_min_set_objective() %>%
    add_cost_penalties(1) %>%
    add_absolute_targets(c(1, 1)) %>%
    add_binary_decisions()
) %>%
  add_default_solver(gap = 0, verbose = FALSE)
# note: no add_*_approach()

cat("class(p$approach):", class(p$approach), "\n")
cat("is.null(p$appraoch) (misspelled field):", is.null(p$appraoch), "\n")
cat("!is.Waiver(p$appraoch) (what the check tests):",
    !prioritizr:::is.Waiver(p$appraoch), "\n")
cat("!is.Waiver(p$approach) (what it should test):",
    !prioritizr:::is.Waiver(p$approach), "\n\n")

res <- tryCatch(solve(p), error = function(e) e)
cat("solve(p) result class:", class(res), "\n")
cat("message:\n")
print(conditionMessage(res))
cat("\ncall:\n")
print(conditionCall(res))
cat("\nexpected message contains 'must have an approach':",
    grepl("must have an approach", conditionMessage(res)), "\n")
