# Per-stage memory of solve() at NPLCC (500 m by default) for CBC, HiGHS or Gurobi.
# Run from the repo root.
# Usage: Rscript bench/probes/solve_memory/solver_stages.R <lib> <min_set|boundary> <cbc|highs|gurobi> <stages|solve> [size_m, default 500]
# Peak per stage: VmHWM reset via /proc/self/clear_refs before each stage.
# All solvers: 5% gap, one thread, prioritizr's other defaults.
args <- commandArgs(TRUE)
lib <- args[1]; scen <- args[2]; solver <- args[3]; mode <- args[4]
size <- if (length(args) >= 5) args[5] else "500"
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
  r <- data.frame(solver = solver, scenario = scen, size_m = size, stage = name,
    rss_before = rss0, peak = st("VmHWM"), rss_after = st("VmRSS"), sec = t)
  r$added <- r$peak - r$rss_before
  out[[length(out) + 1]] <<- r
  message(sprintf("%-22s before %6.0f  peak %6.0f (+%5.0f)  after %6.0f MiB  %7.1f s",
    name, r$rss_before, r$peak, r$added, r$rss_after, t))
  invisible(v)
}

d <- local({
  pu <- readRDS(sprintf("bench/data/nplcc/pu_%s.rds", size))
  names(pu)[names(pu) == "pu"] <- "id"
  list(pu = pu, species = setdiff(names(pu), c("id", "cost")),
    bd = readRDS(sprintf("bench/data/nplcc/bd_%s.rds", size)))
})
p <- problem(d$pu, d$species, cost_column = "cost") %>%
  add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions()
p <- switch(solver,
  cbc = add_cbc_solver(p, gap = 0.05, threads = 1, verbose = FALSE),
  highs = add_highs_solver(p, gap = 0.05, threads = 1, verbose = FALSE),
  gurobi = add_gurobi_solver(p, gap = 0.05, threads = 1, verbose = FALSE))
if (scen == "boundary") p <- add_boundary_penalties(p, 1e-3, data = d$bd)
invisible(gc())
message("baseline RSS ", round(st("VmRSS")), " MiB")

if (mode == "solve") {
  s <- stage("solve()", solve(p, force = TRUE))
  message(sprintf("objective %.4f", attr(s, "objective")))
  out[[1]]$objective <- attr(s, "objective")
} else {
  opt <- stage("compile", compile(p))
  stage("presolve check", prioritizr:::run_presolve_check(opt))
  invisible(gc())
  stage("solver$calculate", p$solver$calculate(opt))
  invisible(gc())
  r <- stage("solver$run", p$solver$run())
  message(sprintf("objective %.4f  status %s", r$objective, r$status))
  out[[length(out)]]$objective <- r$objective
}
o <- do.call(rbind, lapply(out, function(x) {
  if (is.null(x$objective)) x$objective <- NA
  x
}))
write.csv(o, sprintf(
  file.path(Sys.getenv("PROBE_OUT", tempdir()), "mem_%s_%s_%s_%s%s.csv"),
  basename(lib), solver, scen, mode,
  if (size == "500") "" else paste0("_", size)), row.names = FALSE)
