# Child-process side: one task per fresh R process (callr::r()), with the
# build under test first on .libPaths().
#
# task$mode is
#   "check": build, compile and fingerprint, solve, evaluate, run the oracle;
#            saves the canonical problem and solutions to the cache
#   "time":  build, compile and solve with stage timings and peak memory;
#            no fingerprinting, so nothing extra lands inside a stage

load_build <- function(task) {
  suppressPackageStartupMessages(library(prioritizr))
  path <- normalizePath(find.package("prioritizr"))
  want <- normalizePath(file.path(task$lib, "prioritizr"))
  if (!identical(path, want)) {
    stop("prioritizr loaded from ", path, ", expected ", want)
  }
  sha <- readLines(file.path(path, "BENCH_SHA"))
  if (!identical(sha, task$sha)) stop("build is ", sha, ", expected ", task$sha)
  invisible(TRUE)
}

load_scenarios <- function(level) {
  env <- new.env(parent = globalenv())
  sys.source(bench_path("scenarios", sprintf("level_%d.R", level)), envir = env)
  env$scenarios
}

# Relative gap for a scenario: 0 unless the scenario sets one (Washington
# uses 1%, as no solver proves it optimal at 0 within the time limit).
scenario_gap <- function(sc) if (is.null(sc$gap)) 0 else sc$gap

add_solver <- function(p, solver, time_limit, gap = 0) {
  switch(solver,
    cbc = add_cbc_solver(p, gap = gap, threads = 1, time_limit = time_limit,
                         verbose = FALSE),
    highs = add_highs_solver(p, gap = gap, threads = 1, time_limit = time_limit,
                             verbose = FALSE),
    gurobi = add_gurobi_solver(p, gap = gap, threads = 1,
                               time_limit = time_limit, verbose = FALSE),
    stop("unknown solver: ", solver)
  )
}

compile_any <- function(p) {
  if (inherits(p, "MultiConservationProblem")) multi_compile(p) else compile(p)
}

# Solution values as a numeric matrix, one column per solution.
solution_matrix <- function(s) {
  # portfolios on raster data return a list of SpatRasters
  if (is.list(s) && !is.data.frame(s)) {
    return(do.call(cbind, lapply(s, solution_matrix)))
  }
  if (inherits(s, "SpatRaster")) {
    v <- terra::values(s)
    return(v[stats::complete.cases(v), , drop = FALSE])
  }
  if (inherits(s, "sf")) s <- sf::st_drop_geometry(s)
  if (is.data.frame(s)) {
    cols <- grep("^solution_", names(s), value = TRUE)
    return(as.matrix(s[, cols, drop = FALSE]))
  }
  m <- as.matrix(s)
  m[stats::complete.cases(m), , drop = FALSE]
}

bench_seed <- function() {
  set.seed(500, kind = "Mersenne-Twister", normal.kind = "Inversion",
           sample.kind = "Rejection")
}

# Datasets loaded once per check batch (timing runs always load afresh).
.bench_data <- new.env()
load_dataset_once <- function(name) {
  if (is.null(.bench_data[[name]])) .bench_data[[name]] <- load_dataset(name)
  .bench_data[[name]]
}

run_check <- function(task) {
  sc <- load_scenarios(task$level)[[task$scenario]]
  d <- load_dataset_once(sc$data)
  bench_seed()
  p <- sc$build(d)
  # solver copy made before compile(), as in run_time()
  ps <- add_solver(p, task$solver, task$time_limit, scenario_gap(sc))
  canon <- canonical_problem(compile_any(p))
  fp <- fingerprint_hashes(canon)
  bench_seed()
  s <- tryCatch(solve(ps, force = TRUE), error = function(e) e)
  if (inherits(s, "error")) {
    return(list(fingerprint = fp, canon = canon, gap = scenario_gap(sc),
                error = conditionMessage(s)))
  }
  sol <- solution_matrix(s)
  values <- NULL
  if (!is.null(sc$evaluate)) {
    bench_seed()
    values <- tryCatch(
      as.numeric(sc$evaluate(ps, s, d)),
      error = function(e) structure(NA_real_, error = conditionMessage(e))
    )
  }
  list(
    fingerprint = fp,
    canon = canon,
    objective = as.numeric(attr(s, "objective")),
    status = as.character(attr(s, "status")),
    runtime = as.numeric(attr(s, "runtime")),
    solution = sol,
    values = values,
    oracle = if (!is.null(sc$oracle)) sc$oracle(d) else NULL,
    gap = scenario_gap(sc),
    error = NULL
  )
}

run_time <- function(task) {
  sc <- load_scenarios(task$level)[[task$scenario]]
  stages <- list()
  mark <- function(stage, t) {
    stages[[length(stages) + 1]] <<- data.frame(
      stage = stage, seconds = t, peak_mib = vm_hwm_mib()
    )
  }
  mark("start", 0)
  t <- timed(load_dataset(sc$data)); d <- t$value; mark("load", t$seconds)
  bench_seed()
  t <- timed(sc$build(d)); p <- t$value; mark("build", t$seconds)
  # compile() caches data (boundary matrix, costs) on the problem it is given
  # via set_data(), so the solver copy is made first (add_*() clones deeply)
  # and compile() runs on p: solve(ps) then does all the work a user's
  # solve() does. The compiled problem is dropped
  ps <- add_solver(p, task$solver, task$time_limit, scenario_gap(sc))
  t <- timed(compile_any(p)); t$value <- NULL; mark("compile", t$seconds)
  rm(t)
  # no gc() here: it would shrink the collection solve() itself runs (T4)
  bench_seed()
  t <- timed(solve(ps, force = TRUE)); s <- t$value
  mark("solve", t$seconds)
  mark("solver_runtime", sum(as.numeric(attr(s, "runtime"))))
  out <- do.call(rbind, stages)
  out$objective <- paste(format(as.numeric(attr(s, "objective")), digits = 15),
                         collapse = ";")
  out
}

run_task <- function(task) {
  load_build(task)
  if (identical(task$mode, "check")) run_check(task) else run_time(task)
}

# All checks for one version in one process (package loading alone takes
# about 7 s). Each result is saved to task$out as soon as it is done, so a
# crash loses only the scenario that caused it.
run_check_batch <- function(batch) {
  load_build(batch)
  for (task in batch$tasks) {
    task$level <- batch$level
    task$time_limit <- batch$time_limit
    t0 <- proc.time()[[3]]
    res <- tryCatch(run_check(task), error = function(e) {
      list(error = paste("check failed:", conditionMessage(e)))
    })
    res$wall <- proc.time()[[3]] - t0
    dir.create(dirname(task$out), recursive = TRUE, showWarnings = FALSE)
    saveRDS(res, task$out)
    cat(sprintf("    %s@%s %.1fs%s\n", task$scenario, task$solver, res$wall,
                if (is.null(res$error)) "" else paste0(" (", res$error, ")")))
  }
  invisible(TRUE)
}
