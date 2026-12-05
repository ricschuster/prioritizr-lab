# Calls CBC three times in one process on a saved model, with malloc_trim()
# after each call, to tell a leak from memory glibc keeps for reuse.
# Usage: R CMD SHLIB trim.c; Rscript repeat_trim.R <model.rds> <path/to/trim.so>
model <- readRDS(commandArgs(TRUE)[1]); p <- model$p; model$p <- NULL
st <- function(k) as.numeric(gsub("[^0-9]", "", grep(paste0("^", k, ":"),
  readLines("/proc/self/status"), value = TRUE))) / 1024
dyn.load(commandArgs(TRUE)[2])
for (i in 1:3) {
  r <- do.call(rcbc::cbc_solve, c(model, list(cbc_args = p))); rm(r); invisible(gc()); a0 <- st("VmRSS"); invisible(.Call("do_trim"))
  cat(sprintf("call %d: RSS after %5.0f, after trim %5.0f  HWM %5.0f MiB\n", i, a0, st("VmRSS"), st("VmHWM")))
}
