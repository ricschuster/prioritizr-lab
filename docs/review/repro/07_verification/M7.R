suppressPackageStartupMessages(library(prioritizr))
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
pu <- data.frame(id = 1:10, cost = runif(10, 1, 5), status = 0L)
puvspr <- expand.grid(species = 1:3, pu = 1:10)
puvspr$amount <- round(runif(nrow(puvspr), 0, 2), 2)
tot <- tapply(puvspr$amount, puvspr$species, sum)
cat("totals:", round(tot, 2), "\n")
try_tgt <- function(lab, spec) {
  cat("\n==", lab, "==\n")
  r <- tryCatch({
    p <- marxan_problem(pu, spec, puvspr)
    print(p$feature_targets())
    s <- solve(p %>% add_highs_solver(verbose = FALSE))
    print(eval_feature_representation_summary(p, s[, "solution_1", drop = FALSE])[, c("feature","absolute_held")])
  }, error = function(e) cat("ERROR:", conditionMessage(e), "\n"))
}
# 1. target only (Marxan standard)
try_tgt("df: target only", data.frame(id = 1:3, target = c(2, 3, 4), spf = 1, name = c("a","b","c")))
# 2. prop + target; Marxan style: prop 0 where target used
try_tgt("df: prop + target", data.frame(id = 1:3, prop = c(0.5, 0, 0), target = c(0, 3, 4), spf = 1, name = c("a","b","c")))
# 3. amount (prioritizr convention) for comparison
try_tgt("df: amount", data.frame(id = 1:3, amount = c(2, 3, 4), spf = 1, name = c("a","b","c")))
# file interface
d <- file.path(tempdir(), "mx"); dir.create(file.path(d, "input"), recursive = TRUE, showWarnings = FALSE)
write.csv(pu, file.path(d, "input/pu.dat"), row.names = FALSE, quote = FALSE)
write.csv(puvspr, file.path(d, "input/puvspr.dat"), row.names = FALSE, quote = FALSE)
writeLines(c("INPUTDIR input", "PUNAME pu.dat", "SPECNAME spec.dat", "PUVSPRNAME puvspr.dat"), file.path(d, "input.dat"))
ft <- function(lab, spec) {
  write.csv(spec, file.path(d, "input/spec.dat"), row.names = FALSE, quote = FALSE)
  cat("\n== file:", lab, "==\n")
  tryCatch({p <- marxan_problem(file.path(d, "input.dat")); print(p$feature_targets())},
    error = function(e) cat("ERROR:", conditionMessage(e), "\n"))
}
ft("target only", data.frame(id = 1:3, target = c(2, 3, 4), spf = 1, name = c("a","b","c")))
ft("prop + target", data.frame(id = 1:3, prop = c(0.5, 0, 0), target = c(0, 3, 4), spf = 1, name = c("a","b","c")))
