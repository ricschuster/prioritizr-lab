d <- file.path(normalizePath("../../../../../prioritizr"), "tests", "testthat")
fs <- list.files(d, "^test_.*\\.R$", full.names = TRUE)
rows <- list()
for (f in fs) {
  ex <- parse(f, keep.source = FALSE)
  walk <- function(e) {
    if (is.call(e) && identical(e[[1]], as.name("test_that"))) {
      txt <- paste(deparse(e, width.cutoff = 500L), collapse = "\n")
      rows[[length(rows) + 1]] <<- data.frame(
        file = basename(f),
        cran = grepl("skip_on_cran\\(", txt),
        fastsolver = grepl("skip_if_no_(fast|commercial)_solvers_installed\\(|skip_if_no_solvers_installed\\(", txt),
        solverpkg = grepl("skip_if_not_installed\\(\"(gurobi|rcbc|highs|cplexAPI|lpsymphony|Rsymphony|Rcplex)\"", txt),
        solve = grepl("\\bsolve\\(|eval_[a-z_]+_importance\\(|calibrate_cohon|presolve_check\\(", txt),
        net = grepl("download|url\\(|skip_if_offline|get_[a-z_]+\\(", txt) & grepl("prioritizrdata|download|offline|url\\(", txt))
      return(invisible())
    }
    if (is.call(e) || is.expression(e)) for (i in seq_along(e)) if (!is.null(e[[i]]) && !identical(e[[i]], quote(expr=))) walk(e[[i]])
  }
  for (e in ex) walk(e)
}
r <- do.call(rbind, rows)
cat("blocks:", nrow(r), "\n")
cat("skip_on_cran:", sum(r$cran), "\n")
needsolver <- r$fastsolver | r$solverpkg | r$solve
cat("needs solver (skip or solve call):", sum(needsolver), "\n")
cat("network-ish:", sum(r$net), "\n")
free <- !needsolver & !r$net
cat("no solver, no net:", sum(free), sprintf("(%.0f%%)", 100*mean(free)), "\n")
cat("no solver, no net, and no skip_on_cran:", sum(free & !r$cran), sprintf("(%.0f%%)", 100*mean(free & !r$cran)), "\n")
cat("of skip_on_cran blocks, needing no solver:", sum(r$cran & free), "\n")
