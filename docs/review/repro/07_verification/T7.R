files <- list.files(file.path(normalizePath("../../../../../prioritizr"), "tests", "testthat"), pattern = "\\.R$", full.names = TRUE)
for (f in files) {
  ex <- tryCatch(parse(f, keep.source = TRUE), error = function(e) NULL)
  if (is.null(ex)) { cat("PARSE FAIL", f, "\n"); next }
  pd <- getParseData(ex)
  calls <- pd[pd$token == "SYMBOL_FUNCTION_CALL" & pd$text == "test_that", ]
  descs <- c(); lines <- c()
  for (i in seq_len(nrow(calls))) {
    # find the expr parent of call, then first STR_CONST after
    ln <- calls$line1[i]
    strs <- pd[pd$token == "STR_CONST" & (pd$line1 > ln | (pd$line1 == ln & pd$col1 > calls$col1[i])), ]
    strs <- strs[order(strs$line1, strs$col1), ]
    descs <- c(descs, strs$text[1]); lines <- c(lines, ln)
  }
  d <- descs[duplicated(descs)]
  for (x in unique(d)) cat(basename(f), ":", paste(lines[descs == x], collapse = ","), " ", x, "\n")
}
