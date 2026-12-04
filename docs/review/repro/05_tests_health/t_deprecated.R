# T1: two defunct stubs in R/deprecated.R share the name
# add_loglinear_targets(), so the second one wins.
#
# Usage: Rscript t_deprecated.R
suppressPackageStartupMessages(library(prioritizr))
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n\n")
show <- function(expr) {
  r <- tryCatch(expr, error = function(e) e)
  cat(deparse(substitute(expr)), "->\n  ", gsub("\n", "\n   ", conditionMessage(r)), "\n\n")
}
show(add_loglinear_targets())
show(add_max_features_objective())
cat("add_max_features_objective exported:",
  "add_max_features_objective" %in% getNamespaceExports("prioritizr"), "\n")
