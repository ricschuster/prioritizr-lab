# Line coverage of the prioritizr test suite with covr.
# Usage: R_LIBS=<lib> Rscript t_coverage.R <clean source of e128ed9f> <out.rds>
# The source should be a fresh `git archive` (no compiled objects in src/),
# so covr can rebuild the C++ with coverage flags. Takes about 30 minutes.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 2)
Sys.setenv(NOT_CRAN = "true")
t0 <- Sys.time()
cov <- covr::package_coverage(args[[1]], type = "tests", quiet = TRUE)
saveRDS(cov, args[[2]])
cat("seconds", as.numeric(difftime(Sys.time(), t0, units = "secs")), "\n")
print(cov, group = "filename")
# coverage by language and the files with the most uncovered lines
df <- covr::tally_coverage(cov, by = "line")
df$lang <- ifelse(grepl("^src/", df$filename), "C++", "R")
print(aggregate(value > 0 ~ lang, df, mean))
print(head(sort(table(df$filename[df$value == 0]), decreasing = TRUE), 15))
