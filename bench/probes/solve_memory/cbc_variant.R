# Usage: Rscript cbc_variant.R <model.rds> <default | key=value[,key=value...]>
# key=value pairs are CBC command line options, added to the ones prioritizr sets.
# Runs rcbc::cbc_solve on a saved prioritizr CBC model with one change to
# the CBC arguments; reports the peak RSS added by the call.
a <- commandArgs(TRUE); model <- readRDS(a[1]); v <- a[2]
st <- function(k) as.numeric(gsub("[^0-9]", "", grep(paste0("^", k, ":"),
  readLines("/proc/self/status"), value = TRUE))) / 1024
p <- model$p; model$p <- NULL
kv <- if (v == "default") list() else strsplit(strsplit(v, ",")[[1]], "=")
extra <- setNames(lapply(kv, `[`, 2), vapply(kv, `[`, "", 1))
p[names(extra)] <- extra
invisible(gc()); rss0 <- st("VmRSS"); writeLines("5", "/proc/self/clear_refs")
t <- system.time(r <- do.call(rcbc::cbc_solve, c(model, list(cbc_args = p))))[[3]]
cat(sprintf("%-45s base %5.0f  peak +%5.0f  after +%5.0f MiB  %5.1f s  obj %.4f  %s\n",
  v, rss0, st("VmHWM") - rss0, st("VmRSS") - rss0, t, r$objective_value,
  rcbc::solution_status(r)))
