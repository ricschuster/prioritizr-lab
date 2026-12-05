# Shared helpers for the bench/ harness.
#
# Sourced by the parent (bench/run.R) and by every child process. Keep this
# file free of prioritizr calls: the parent never loads prioritizr, and the
# child loads the build under test.

bench_root <- function() {
  root <- Sys.getenv("BENCH_ROOT", "")
  if (!nzchar(root)) {
    stop("BENCH_ROOT is not set; run the harness through bench/run.R")
  }
  normalizePath(root, mustWork = TRUE)
}

bench_path <- function(...) file.path(bench_root(), ...)

prioritizr_repo <- function() {
  repo <- Sys.getenv(
    "PRIORITIZR_REPO",
    file.path(dirname(bench_root()), "..", "prioritizr")
  )
  normalizePath(repo, mustWork = TRUE)
}

short_sha <- function(sha) substr(sha, 1, 8)

sha256_file <- function(path) digest::digest(file = path, algo = "sha256")

# Peak resident memory of this process so far, in MiB (Linux only).
vm_hwm_mib <- function() {
  f <- "/proc/self/status"
  if (!file.exists(f)) return(NA_real_)
  x <- grep("^VmHWM:", readLines(f), value = TRUE)
  if (length(x) != 1) return(NA_real_)
  as.numeric(gsub("[^0-9]", "", x)) / 1024
}

# Wall time of an expression, without the gc() that system.time() runs first,
# so the harness never adds its own collection to a stage.
timed <- function(expr) {
  t0 <- proc.time()[[3]]
  value <- force(expr)
  list(value = value, seconds = proc.time()[[3]] - t0)
}

write_json <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(
    x, path, auto_unbox = TRUE, pretty = TRUE, digits = NA, null = "null"
  )
}

read_json <- function(path) {
  jsonlite::read_json(path, simplifyVector = TRUE)
}
