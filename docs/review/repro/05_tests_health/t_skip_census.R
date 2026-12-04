# Census of skip helpers used inside test_that() blocks.
#
# Usage: Rscript t_skip_census.R path/to/prioritizr/tests/testthat [out.csv]
#
# Parses every test_*.R file, finds each test_that() block and records which
# skip_*() helpers its body calls (directly, at any depth). Then estimates
# which blocks would run on CRAN (NOT_CRAN unset) and with no solver
# installed.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 1)
dir <- args[[1]]
files <- sort(list.files(dir, pattern = "^test_.*\\.R$", full.names = TRUE))

calls_in <- function(e) {
  out <- character(0)
  walk <- function(x) {
    if (is.call(x)) {
      fn <- x[[1]]
      if (is.name(fn)) {
        nm <- as.character(fn)
        if (grepl("^skip", nm)) {
          arg <- if (length(x) >= 2 && is.character(x[[2]])) x[[2]] else ""
          out <<- c(out, if (nzchar(arg)) paste0(nm, "(", arg, ")") else nm)
        }
      }
      for (a in as.list(x)[-1]) if (!missing(a)) walk(a)
    }
  }
  walk(e)
  out
}

rows <- list()
for (f in files) {
  ex <- parse(f, keep.source = TRUE)
  srcref <- attr(ex, "srcref")
  for (i in seq_along(ex)) {
    e <- ex[[i]]
    if (is.call(e) && identical(e[[1]], as.name("test_that"))) {
      sk <- calls_in(e[[3]])
      rows[[length(rows) + 1]] <- data.frame(
        file = basename(f), line = srcref[[i]][1], test = paste(eval(e[[2]]), collapse = " "),
        skips = paste(unique(sk), collapse = ";")
      )
    }
  }
}
d <- do.call(rbind, rows)

has <- function(p) grepl(p, d$skips, fixed = FALSE)
solver_skip <- has("skip_if_no_(fast_|commercial_)?solvers_installed") |
  has("skip_if_not_installed\\((gurobi|highs|rcbc|cplexAPI|lpsymphony|Rsymphony|scip)\\)")
cran_skip <- has("skip_on_cran")

cat(sprintf("test files: %d; test_that blocks: %d\n", length(files), nrow(d)))
cat(sprintf("blocks with skip_on_cran(): %d\n", sum(cran_skip)))
cat(sprintf("blocks with a solver skip helper or skip_if_not_installed(<solver>): %d\n",
  sum(solver_skip)))
cat(sprintf("blocks with neither (run on CRAN even with no solver): %d (%.0f%%)\n",
  sum(!cran_skip & !solver_skip), 100 * mean(!cran_skip & !solver_skip)))
cat(sprintf("blocks with no skip at all: %d\n\n", sum(d$skips == "")))

all_sk <- unlist(strsplit(d$skips[nzchar(d$skips)], ";"))
tab <- sort(table(all_sk), decreasing = TRUE)
cat("| helper call | blocks |\n| --- | --- |\n")
for (n in names(tab)) cat(sprintf("| `%s` | %d |\n", n, tab[[n]]))

if (length(args) >= 2) write.csv(d, args[[2]], row.names = FALSE)
