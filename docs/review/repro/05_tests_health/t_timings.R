# Per-file and per-test timings from a saved testthat ListReporter result.
#
# Usage: Rscript t_timings.R path/to/test_results.rds [n_top]
# The rds holds as.data.frame() of the ListReporter result
# (one row per test_that block).

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 1)
d <- readRDS(args[[1]])
n_top <- if (length(args) >= 2) as.integer(args[[2]]) else 15L

total <- sum(d$real)
cat(sprintf(
  "test_that blocks: %d, files: %d, sum of block real time: %.1f s\n",
  nrow(d), length(unique(d$file)), total
))
cat(sprintf(
  "expectations passed: %d, failed: %d, skipped blocks: %d, errors: %d, warnings: %d\n\n",
  sum(d$passed), sum(d$failed), sum(d$skipped), sum(d$error), sum(d$warning)
))

# per file
f <- do.call(rbind, lapply(split(d, d$file), function(x) {
  data.frame(
    file = x$file[1], blocks = nrow(x), real = sum(x$real),
    max_block = max(x$real), expectations = sum(x$passed),
    skipped = sum(x$skipped)
  )
}))
f <- f[order(-f$real), ]
f$share <- f$real / total
f$cum_share <- cumsum(f$share)
rownames(f) <- NULL

cat(sprintf("Slowest %d files\n", n_top))
cat("| rank | file | blocks | real (s) | share | cumulative |\n")
cat("| --- | --- | --- | --- | --- | --- |\n")
for (i in seq_len(min(n_top, nrow(f)))) {
  cat(sprintf(
    "| %d | `%s` | %d | %.1f | %.1f%% | %.1f%% |\n", i,
    sub("^test_", "", sub("\\.R$", "", f$file[i])), f$blocks[i], f$real[i],
    100 * f$share[i], 100 * f$cum_share[i]
  ))
}

cat("\nFiles needed for 50% / 80% of time: ",
  which(f$cum_share >= 0.5)[1], " / ", which(f$cum_share >= 0.8)[1],
  " of ", nrow(f), "\n", sep = "")
cat(sprintf("Files under 1 s: %d; under 5 s: %d\n\n",
  sum(f$real < 1), sum(f$real < 5)))

# per test
d <- d[order(-d$real), ]
cat(sprintf("Slowest %d test_that blocks\n", n_top))
cat("| rank | file | test | real (s) |\n| --- | --- | --- | --- |\n")
for (i in seq_len(n_top)) {
  cat(sprintf("| %d | `%s` | %s | %.1f |\n", i,
    sub("^test_", "", sub("\\.R$", "", d$file[i])), d$test[i], d$real[i]))
}
cat(sprintf("\nBlocks over 10 s: %d (%.1f s); over 5 s: %d (%.1f s)\n",
  sum(d$real > 10), sum(d$real[d$real > 10]),
  sum(d$real > 5), sum(d$real[d$real > 5])))

if (length(args) >= 3) {
  write.csv(f, args[[3]], row.names = FALSE)
}
