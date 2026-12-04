# Census of expectations, randomness and tolerances in test_that() blocks.
#
# Usage: Rscript t_expectation_census.R path/to/prioritizr/tests/testthat [out.csv]
#
# For each test_that() block: number of expect_*() calls, whether all of them
# are "shape only" (class, length, names, no error), whether the block draws
# random numbers without setting a seed in the block, and any explicit
# `tolerance =` values. Also lists test names used twice in one file.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 1)
dir <- args[[1]]
files <- sort(list.files(dir, pattern = "^test_.*\\.R$", full.names = TRUE))

rand_fns <- c("runif", "rnorm", "rpois", "rbinom", "sample", "sample.int", "rexp",
  "rgamma", "rbeta", "rlnorm", "simulate_data", "simulate_species",
  "simulate_cost", "rtree", "rcoal")
seed_fns <- c("set.seed", "with_seed", "local_seed", "solve_fixed_seed")
shape_fns <- c("expect_inherits", "expect_is", "expect_s3_class",
  "expect_s4_class", "expect_type", "expect_length", "expect_named",
  "expect_silent", "expect_no_error", "expect_no_warning",
  "expect_no_message", "expect_no_condition")

scan_calls <- function(e) {
  fns <- character(0); tol <- character(0)
  walk <- function(x) {
    if (is.call(x)) {
      fn <- x[[1]]
      nm <- if (is.name(fn)) as.character(fn) else
        if (is.call(fn) && identical(fn[[1]], as.name("::"))) as.character(fn[[3]]) else ""
      if (nzchar(nm)) {
        # expect_true(inherits(...)) counts as a shape check
        if (nm == "expect_true" && length(x) >= 2 && is.call(x[[2]]) &&
            identical(x[[2]][[1]], as.name("inherits"))) nm <- "expect_inherits"
        fns <<- c(fns, nm)
      }
      if (!is.null(names(x)) && "tolerance" %in% names(x)) {
        tol <<- c(tol, paste(deparse(x[["tolerance"]]), collapse = ""))
      }
      for (a in as.list(x)[-1]) if (!missing(a)) walk(a)
    }
  }
  walk(e)
  list(fns = fns, tol = tol)
}

rows <- list()
for (f in files) {
  ex <- parse(f, keep.source = TRUE)
  sr <- attr(ex, "srcref")
  for (i in seq_along(ex)) {
    e <- ex[[i]]
    if (is.call(e) && identical(e[[1]], as.name("test_that"))) {
      s <- scan_calls(e[[3]])
      ex_fns <- s$fns[grepl("^expect_", s$fns)]
      rows[[length(rows) + 1]] <- data.frame(
        file = basename(f), line = sr[[i]][1],
        test = paste(eval(e[[2]]), collapse = " "),
        n_expect = length(ex_fns),
        shape_only = length(ex_fns) > 0 && all(ex_fns %in% shape_fns),
        random = any(s$fns %in% rand_fns),
        seeded = any(s$fns %in% seed_fns),
        solves = any(s$fns %in% c("solve", "solve_fixed_seed")),
        tolerance = paste(unique(s$tol), collapse = ";")
      )
    }
  }
}
d <- do.call(rbind, rows)

cat(sprintf("blocks: %d\n", nrow(d)))
cat(sprintf("blocks with no expect_*() call: %d\n", sum(d$n_expect == 0)))
print(d[d$n_expect == 0, c("file", "line", "test")], row.names = FALSE)
cat(sprintf("\nblocks whose expectations are all shape checks: %d\n",
  sum(d$shape_only)))
print(d[d$shape_only, c("file", "line", "test")], row.names = FALSE)
cat(sprintf("\nblocks that draw random numbers: %d; of these unseeded in the block: %d\n",
  sum(d$random), sum(d$random & !d$seeded)))
print(d[d$random & !d$seeded, c("file", "line", "test")], row.names = FALSE)
cat("\nexplicit tolerance values (blocks):\n")
tt <- unlist(strsplit(d$tolerance[nzchar(d$tolerance)], ";"))
print(sort(table(tt), decreasing = TRUE))
cat("\nblocks with tolerance >= 1e-3:\n")
loose <- vapply(strsplit(d$tolerance, ";"), function(v) {
  v <- suppressWarnings(as.numeric(v)); any(!is.na(v) & v >= 1e-3)
}, logical(1))
print(d[loose, c("file", "line", "test", "tolerance")], row.names = FALSE)

k <- paste(d$file, d$test)
cat("\ntest names used more than once in a file:\n")
print(d[k %in% k[duplicated(k)], c("file", "line", "test", "n_expect")],
  row.names = FALSE)

if (length(args) >= 2) write.csv(d, args[[2]], row.names = FALSE)
