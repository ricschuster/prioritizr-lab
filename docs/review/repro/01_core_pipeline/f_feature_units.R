suppressMessages({library(prioritizr)})
pu <- data.frame(id = 1:4, cost = c(1, 2, 3, 4),
  a = c(1, 0, 1, 0), b = c(0, 1, 1, 0), c = c(1, 1, 0, 1))
# character features: a single unit string is recycled per feature
p1 <- problem(pu, c("a", "b", "c"), cost_column = "cost", feature_units = "km^2")
cat("character features, feature_units = \"km^2\":", p1$feature_units(), "\n")
# the same features given through zones() (one zone)
r <- try(problem(pu, zones(z1 = c("a", "b", "c"), feature_names = c("a", "b", "c")),
  cost_column = "cost", feature_units = "km^2"), silent = TRUE)
cat("zones() features, feature_units = \"km^2\":",
  if (inherits(r, "try-error")) gsub("\n", " ", conditionMessage(attr(r, "condition"))) else paste(r$feature_units()), "\n")
