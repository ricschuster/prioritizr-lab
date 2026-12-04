# T5: rerun the body of the first calibrate_cohon_penalty() test
# (tests/testthat/test_calibrate_cohon_method.R:1-70) and print the two
# values that its final expect_equal(..., tolerance = 300) compares.
#
# Usage: Rscript t_cohon_tolerance.R path/to/prioritizr/tests/testthat
args <- commandArgs(trailingOnly = TRUE)
src <- readLines(file.path(args[[1]], "test_calibrate_cohon_method.R"))[1:69]
src[1] <- "local({"
src <- src[!grepl("^\\s*skip", src)]
src[length(src)] <- paste(
  "cat(sprintf('x = %.1f, y = %.1f, relative difference = %.2f\\n',",
  "x[[1]], y, abs(x[[1]] - y) / abs(y)))"
)
src <- c(src, "})")
Sys.setenv(TESTTHAT_EDITION = "3") # prioritizr uses testthat edition 3
suppressPackageStartupMessages({library(prioritizr); library(testthat)})
eval(parse(text = src))
# what tolerance = 300 accepts under edition 3
cat("testthat edition:", testthat::edition_get(), "\n")
for (v in c(2, 250, -5, 1000)) {
  ok <- tryCatch({expect_equal(v, 1, tolerance = 300); TRUE},
    expectation_failure = function(e) FALSE)
  cat(sprintf("expect_equal(%g, 1, tolerance = 300) passes: %s\n", v, ok))
}
