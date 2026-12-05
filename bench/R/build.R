# Install a prioritizr commit into its own library under bench/lib/.
#
# Uses `git archive` rather than `git worktree`, so ../prioritizr is only
# read: no worktree metadata is written into its .git. The archive skips the
# generated pkgdown docs/ folder, whose case-colliding names break on /mnt/c.

resolve_ref <- function(ref) {
  out <- system2(
    "git", c("-C", shQuote(prioritizr_repo()), "rev-parse", "--verify",
             shQuote(paste0(ref, "^{commit}"))),
    stdout = TRUE, stderr = TRUE
  )
  status <- attr(out, "status")
  if (!is.null(status) && status != 0) {
    stop("cannot resolve prioritizr ref '", ref, "': ", paste(out, collapse = " "))
  }
  out[[1]]
}

build_lib <- function(sha) bench_path("lib", short_sha(sha))

install_build <- function(sha, quiet = TRUE) {
  lib <- build_lib(sha)
  stamp <- file.path(lib, "prioritizr", "BENCH_SHA")
  if (file.exists(stamp) && identical(readLines(stamp), sha)) {
    return(invisible(lib))
  }
  message("installing prioritizr ", short_sha(sha), " into ", lib)
  src <- tempfile("prioritizr-src-")
  dir.create(src)
  on.exit(unlink(src, recursive = TRUE, force = TRUE), add = TRUE)
  tarball <- file.path(src, "src.tar")
  status <- system2(
    "git", c("-C", shQuote(prioritizr_repo()), "archive", "--format=tar",
             "-o", shQuote(tarball), sha, "--", ".", shQuote(":(exclude)docs"))
  )
  if (status != 0) stop("git archive failed for ", sha)
  utils::untar(tarball, exdir = file.path(src, "prioritizr"))
  unlink(lib, recursive = TRUE, force = TRUE)
  dir.create(lib, recursive = TRUE)
  log <- file.path(src, "install.log")
  status <- system2(
    file.path(R.home("bin"), "R"),
    c("CMD", "INSTALL", "--no-docs", "--no-html", "--no-test-load",
      paste0("--library=", shQuote(lib)), shQuote(file.path(src, "prioritizr"))),
    stdout = log, stderr = log
  )
  if (status != 0) {
    cat(utils::tail(readLines(log), 40), sep = "\n")
    stop("R CMD INSTALL failed for ", sha)
  }
  writeLines(sha, stamp)
  invisible(lib)
}
