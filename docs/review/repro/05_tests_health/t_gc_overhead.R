# T4: time selected prioritizr test files with and without the full gc()
# that base::system.time(gcFirst = TRUE) runs before every solver call.
#
# Usage: Rscript t_gc_overhead.R <tests/testthat> <filter regex> <TRUE|FALSE>
#   TRUE  = trace system.time() to set gcFirst = FALSE (no other change)
#   FALSE = leave it as is (the trace only counts calls)
# Uses the installed prioritizr (load_package = "installed").
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 3)
Sys.setenv(NOT_CRAN = "true")
suppressPackageStartupMessages({library(testthat); library(prioritizr)})
cnt <- new.env()
cnt$n <- 0
assign("cnt", cnt, globalenv())
tracer <- if (as.logical(args[[3]])) {
  quote({gcFirst <- FALSE; cnt$n <- cnt$n + 1})
} else {
  quote({cnt$n <- cnt$n + 1})
}
suppressMessages(
  trace(base::system.time, tracer = tracer, print = FALSE, where = baseenv())
)
t0 <- Sys.time()
r <- as.data.frame(test_dir(
  args[[1]], filter = args[[2]], package = "prioritizr",
  load_package = "installed", reporter = ListReporter$new(),
  stop_on_failure = FALSE
))
cat(sprintf(paste(
  "RESULT patch=%s files=%d blocks=%d failed=%d skipped=%d real=%.1f",
  "wall=%.1f system.time_calls=%d\n"),
  args[[3]], length(unique(r$file)), nrow(r), sum(r$failed), sum(r$skipped),
  sum(r$real), as.numeric(difftime(Sys.time(), t0, units = "secs")), cnt$n
))
