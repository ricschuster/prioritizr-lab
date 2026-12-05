# One-time check of the prepared NPLCC data against the published 2022
# benchmark (prioritizr/benchmark release v0.0.5).
#
# Run from prioritizr-lab, after bench/R/prepare_nplcc.R:
#   Rscript bench/R/check_nplcc_reference.R [REF] [--sizes 5000,1500,500,200]
#
# REF is a prioritizr build already in bench/lib/ (default e128ed9f, built by
# bench/run.R). Solves the published min set problems (10% relative targets,
# binary decisions, CBC, one thread, 5% gap) with and without boundary
# penalties, and compares each objective with the published values of every
# solver. At a 5% gap two runs can differ by up to about 5% and still both be
# right, so the bar is: within the gap of the published CBC value where CBC
# finished, otherwise of the published HiGHS value (which equals CBC's
# wherever both finished), otherwise of the best published value.
#
# Writes bench/results/<date>_nplcc_reference_<ref>/reference.csv and
# summary.md.

local({
  args <- commandArgs(trailingOnly = FALSE)
  self <- sub("^--file=", "", grep("^--file=", args, value = TRUE))
  Sys.setenv(BENCH_ROOT = normalizePath(file.path(dirname(self), "..")))
})
source(file.path(Sys.getenv("BENCH_ROOT"), "R", "common.R"))
source(file.path(Sys.getenv("BENCH_ROOT"), "R", "data.R"))

argv <- commandArgs(trailingOnly = TRUE)
sizes <- c(5000, 1500, 500, 200)
k <- match("--sizes", argv)
if (!is.na(k)) {
  sizes <- as.numeric(strsplit(argv[k + 1], ",")[[1]])
  argv <- argv[-c(k, k + 1)]
}
ref <- if (length(argv)) argv[[1]] else "e128ed9f"
lib <- bench_path("lib", ref)
if (!dir.exists(file.path(lib, "prioritizr"))) {
  stop("no build in ", lib, "; run bench/run.R with this ref first")
}
.libPaths(c(lib, .libPaths()))
suppressPackageStartupMessages(library(prioritizr))
stopifnot(normalizePath(find.package("prioritizr")) ==
            normalizePath(file.path(lib, "prioritizr")))
check_data_manifest(4)

published <- utils::read.csv(bench_path("data", "nplcc", "reference_2022.csv"))
published <- published[published$objective == "add_min_set_objective" &
                         published$relative_target == 0.1, ]

GAP <- 0.05
TIME_LIMIT <- 1800
penalties <- c(0, 1e-5, 1e-3)

rows <- list()
for (s in sizes) {
  d <- load_dataset(sprintf("nplcc_%d", s))
  for (bp in penalties) {
    p <- problem(d$pu, d$species, cost_column = "cost") %>%
      add_min_set_objective() %>%
      add_relative_targets(0.1) %>%
      add_binary_decisions() %>%
      add_cbc_solver(gap = GAP, threads = 1, time_limit = TIME_LIMIT,
                     verbose = FALSE)
    if (bp > 0) p <- add_boundary_penalties(p, penalty = bp, data = d$boundary)
    message(sprintf("%d m, penalty %g", s, bp))
    t <- system.time(sol <- tryCatch(solve(p, force = TRUE, run_checks = FALSE),
                                     error = function(e) e))[[3]]
    pub <- published[published$number_of_planning_units == nrow(d$pu) &
                       abs(published$boundary_penalty - bp) < 1e-12, ]
    pv <- function(solver) {
      x <- pub$objective_value[pub$solver == solver]
      if (length(x) && is.finite(x)) x else NA_real_
    }
    pub_cbc <- pv("add_cbc_solver")
    pub_best <- suppressWarnings(min(pub$objective_value[is.finite(pub$objective_value)]))
    if (inherits(sol, "error")) {
      obj <- NA_real_; status <- paste("error:", conditionMessage(sol)); rt <- NA_real_
    } else {
      obj <- attr(sol, "objective")[[1]]
      status <- attr(sol, "status")[[1]]
      rt <- attr(sol, "runtime")[[1]]
    }
    pub_highs <- pv("add_highs_solver")
    compared_with <- if (is.finite(pub_cbc)) "cbc" else if (is.finite(pub_highs)) "highs" else "best"
    target <- switch(compared_with, cbc = pub_cbc, highs = pub_highs, best = pub_best)
    rel <- (obj - target) / target
    rows[[length(rows) + 1]] <- data.frame(
      size_m = s, planning_units = nrow(d$pu), boundary_penalty = bp,
      objective = obj, status = status, solver_runtime = rt, wall = t,
      published_cbc = pub_cbc, published_highs = pv("add_highs_solver"),
      published_gurobi = pv("add_gurobi_solver"),
      published_cbc_status = paste(pub$status[pub$solver == "add_cbc_solver"], collapse = ""),
      compared_with = compared_with,
      rel_diff = rel,
      within_gap = is.finite(rel) && abs(rel) <= GAP
    )
    message(sprintf("  objective %.6g (published cbc %.6g), %.1f s, %s",
                    obj, pub_cbc, t, status))
    rm(p, sol)
    invisible(gc())
  }
  rm(d)
  invisible(gc())
}
res <- do.call(rbind, rows)

out_dir <- bench_path("results", sprintf("%s_nplcc_reference_%s",
                                         format(Sys.Date(), "%Y-%m-%d"), ref))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
utils::write.csv(res, file.path(out_dir, "reference.csv"), row.names = FALSE)

fmt <- function(x) ifelse(is.finite(x), format(round(x), big.mark = ",", scientific = FALSE, trim = TRUE), "-")
lines <- c(
  sprintf("# NPLCC against the published 2022 benchmark, prioritizr %s", ref),
  "",
  sprintf("- Date: %s; R %s; prioritizr %s (build %s); rcbc %s",
          format(Sys.time(), "%Y-%m-%d %H:%M %Z"), getRversion(),
          utils::packageVersion("prioritizr"), ref,
          utils::packageVersion("rcbc")),
  "- Problem: min set, 10% relative targets, binary decisions, CBC on one thread,",
  sprintf("  5%% gap, %d s time limit; boundary data unscaled.", TIME_LIMIT),
  "- Published: prioritizr/benchmark release v0.0.5 (prioritizr 7.0.1, 5% gap).",
  "- Pass: within 5% of the published CBC objective; where CBC did not finish",
  "  in 2022, of the published HiGHS objective (equal to CBC's wherever both",
  "  finished), else of the best published objective.",
  "",
  "| size (m) | units | penalty | objective | status | runtime (s) | published CBC | published HiGHS | published Gurobi | difference | within gap |",
  "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
  sprintf("| %d | %s | %g | %s | %s | %.1f | %s | %s | %s | %s | %s |",
          res$size_m, fmt(res$planning_units), res$boundary_penalty,
          fmt(res$objective), res$status, res$solver_runtime,
          fmt(res$published_cbc), fmt(res$published_highs),
          fmt(res$published_gurobi),
          ifelse(is.finite(res$rel_diff),
                 sprintf("%+.4f%% (vs %s)", 100 * res$rel_diff, res$compared_with), "-"),
          ifelse(res$within_gap, "yes", "no"))
)
writeLines(lines, file.path(out_dir, "summary.md"))
writeLines(lines)
