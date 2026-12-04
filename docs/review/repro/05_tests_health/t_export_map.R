# Map exported functions to the test files and test_that() blocks that
# mention them.
#
# Usage: Rscript t_export_map.R path/to/prioritizr [out.csv]
#
# First pass only: a function counts as "mentioned" by a block if its name
# appears as a call (`name(`) or a bare word in the block's source text.
# S4/S3 method exports are folded into their generic.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 1)
pkg <- args[[1]]
ns <- readLines(file.path(pkg, "NAMESPACE"))
ex <- sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", ns, value = TRUE))
ex <- gsub("^\"|\"$", "", ex)
gen <- sub("^exportMethods\\((.*)\\)$", "\\1",
  grep("^exportMethods\\(", ns, value = TRUE))
s3 <- sub("^S3method\\(([^,]+),.*$", "\\1", grep("^S3method\\(", ns, value = TRUE))
fns <- sort(unique(c(ex, gen, s3)))
fns <- fns[!grepl("^%", fns)]

files <- sort(list.files(file.path(pkg, "tests", "testthat"),
  pattern = "^test_.*\\.R$", full.names = TRUE))
blocks <- list()
for (f in files) {
  e <- parse(f, keep.source = TRUE)
  sr <- attr(e, "srcref")
  for (i in seq_along(e)) {
    if (is.call(e[[i]]) && identical(e[[i]][[1]], as.name("test_that"))) {
      blocks[[length(blocks) + 1]] <- list(
        file = basename(f), text = paste(as.character(sr[[i]]), collapse = "\n")
      )
    }
  }
}
btext <- vapply(blocks, `[[`, "", "text")
bfile <- vapply(blocks, `[[`, "", "file")

esc <- function(x) gsub("([.|()\\^{}+$*?\\[\\]\\\\])", "\\\\\\1", x)
out <- do.call(rbind, lapply(fns, function(fn) {
  hit <- grepl(paste0("(^|[^A-Za-z0-9_.$@])", esc(fn), "($|[^A-Za-z0-9_.])"),
    btext, perl = TRUE)
  own <- paste0("test_", fn, ".R")
  data.frame(
    fn = fn, own_file = own %in% basename(files),
    files = length(unique(bfile[hit])), blocks = sum(hit)
  )
}))
out <- out[order(out$blocks, out$fn), ]
cat(sprintf("exported names: %d; with own test file: %d\n",
  nrow(out), sum(out$own_file)))
cat(sprintf("mentioned in 0 blocks: %d; in 1 to 2 blocks: %d\n\n",
  sum(out$blocks == 0), sum(out$blocks %in% 1:2)))
cat("| export | own test file | files | blocks |\n| --- | --- | --- | --- |\n")
for (i in which(out$blocks <= 3)) {
  cat(sprintf("| `%s` | %s | %d | %d |\n", out$fn[i],
    ifelse(out$own_file[i], "yes", "no"), out$files[i], out$blocks[i]))
}
if (length(args) >= 2) write.csv(out, args[[2]], row.names = FALSE)
