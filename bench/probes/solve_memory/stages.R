# Per-stage memory of solve() at NPLCC 500 m, CBC. Run from the repo root.
# Usage: Rscript bench/probes/solve_memory/stages.R <lib> <min_set|boundary> <stages|solve>
# Peak per stage: VmHWM reset via /proc/self/clear_refs before each stage.
args <- commandArgs(TRUE)
lib <- args[1]; scen <- args[2]; mode <- args[3]
.libPaths(c(lib, .libPaths()))
suppressPackageStartupMessages(library(prioritizr))
stopifnot(normalizePath(find.package("prioritizr")) ==
  normalizePath(file.path(lib, "prioritizr")))

st <- function(k) {
  x <- grep(paste0("^", k, ":"), readLines("/proc/self/status"), value = TRUE)
  as.numeric(gsub("[^0-9]", "", x)) / 1024
}
reset <- function() writeLines("5", "/proc/self/clear_refs")
out <- list()
stage <- function(name, expr) {
  rss0 <- st("VmRSS"); reset()
  t0 <- proc.time()[[3]]
  v <- force(expr)
  t <- proc.time()[[3]] - t0
  r <- data.frame(stage = name, rss_before = rss0, peak = st("VmHWM"),
    rss_after = st("VmRSS"), sec = t)
  r$added <- r$peak - r$rss_before
  out[[length(out) + 1]] <<- r
  message(sprintf("%-28s before %6.0f  peak %6.0f (+%5.0f)  after %6.0f MiB  %6.1f s",
    name, r$rss_before, r$peak, r$added, r$rss_after, t))
  invisible(v)
}

d <- local({
  pu <- readRDS("bench/data/nplcc/pu_500.rds")
  names(pu)[names(pu) == "pu"] <- "id"
  list(pu = pu, species = setdiff(names(pu), c("id", "cost")),
    bd = readRDS("bench/data/nplcc/bd_500.rds"))
})
p <- problem(d$pu, d$species, cost_column = "cost") %>%
  add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions() %>% add_cbc_solver(gap = 0.05, verbose = FALSE)
if (scen == "boundary") p <- add_boundary_penalties(p, 1e-3, data = d$bd)
invisible(gc())
message("baseline RSS ", round(st("VmRSS")), " MiB")

if (mode == "solve") {
  stage("solve()", s <- solve(p, force = TRUE))
} else {
  opt <- stage("compile", compile(p))
  message(sprintf("A: %d x %d, nnz %d", opt$nrow(), opt$ncol(), opt$ncell()))
  stage("presolve check", prioritizr:::run_presolve_check(opt))
  invisible(gc())
  A <- stage("opt$A()", opt$A())
  message("A dgC object.size ", format(object.size(A), units = "MiB"))
  AT <- stage("as dgTMatrix", prioritizr:::as_Matrix(A, "dgTMatrix"))
  message("A dgT object.size ", format(object.size(AT), units = "MiB"))
  rm(A, AT); invisible(gc())
  stage("solver$calculate", p$solver$calculate(opt))
  m <- p$solver$get_internal("model")
  stage("rcbc R checks", {
    stopifnot(all(is.finite(m$mat@x)), all(m$row_ub >= m$row_lb))
  })
  stage("solver$run (rcbc+CBC)", r <- p$solver$run())
  p$solver$internal <- list(); rm(m); invisible(gc())
  stage("format solution", prioritizr:::planning_unit_solution_format(
    p, list(prioritizr:::convert_raw_solution_to_solution_status(p, r)),
    prefix = "solution_1", append = TRUE))
}
write.csv(do.call(rbind, out), sprintf(
  file.path(Sys.getenv("PROBE_OUT", tempdir()), "mem_%s_%s_%s.csv"),
  basename(lib), scen, mode), row.names = FALSE)
