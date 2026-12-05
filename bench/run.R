# bench/ harness entry point. Run from prioritizr-lab:
#
#   Rscript bench/run.R --level 2 --baseline e128ed9f --candidate perf/t4-gcfirst
#
# Options:
#   --level N            1 to 4 (3 and 4 need bench/R/prepare_nplcc.R)
#   --baseline REF       prioritizr commit, branch or tag (in ../prioritizr)
#   --candidate REF      as above; may equal the baseline (noise floor run)
#   --repeats N          timing runs per version (default: 0 at level 1, 5 at
#                        2 and 3, 3 at 4)
#   --scenarios REGEX    only scenarios whose name matches
#   --solvers LIST       only these solvers, comma separated (cbc,highs,gurobi)
#   --no-cache           recheck the baseline even if cached results exist
#   --time-limit SEC     solver time limit per solve (default 600)
#   --timeout SEC        wall limit per check or timing run (default 1800)
#   --jobs N             check workers per version, run in parallel
#                        (default 4 at level 1, 2 at level 2, 1 at 3 and 4);
#                        at levels 3 and 4 the baseline's checks finish
#                        before the candidate's start, to bound memory;
#                        timing runs are always one at a time
#   --out DIR            results directory (default bench/results/<date>_...)

local({
  args <- commandArgs(trailingOnly = FALSE)
  self <- sub("^--file=", "", grep("^--file=", args, value = TRUE))
  Sys.setenv(BENCH_ROOT = normalizePath(dirname(self)))
})
for (f in c("common.R", "build.R", "data.R", "fingerprint.R", "report.R")) {
  source(file.path(Sys.getenv("BENCH_ROOT"), "R", f))
}

# --- arguments ----------------------------------------------------------------

parse_args <- function(argv) {
  opts <- list(no_cache = FALSE)
  i <- 1
  while (i <= length(argv)) {
    key <- sub("^--", "", argv[[i]])
    key <- gsub("-", "_", key)
    if (key == "no_cache") {
      opts$no_cache <- TRUE
      i <- i + 1
    } else {
      if (i == length(argv)) stop("missing value for --", key)
      opts[[key]] <- argv[[i + 1]]
      i <- i + 2
    }
  }
  opts
}

opts <- parse_args(commandArgs(trailingOnly = TRUE))
for (k in c("level", "baseline", "candidate")) {
  if (is.null(opts[[k]])) stop("--", k, " is required")
}
level <- as.integer(opts$level)
if (!level %in% 1:4) stop("--level must be 1, 2, 3 or 4")
repeats <- as.integer(if (is.null(opts$repeats)) c(0, 5, 5, 3)[level] else opts$repeats)
time_limit <- as.numeric(if (is.null(opts$time_limit)) 600 else opts$time_limit)
timeout <- as.numeric(if (is.null(opts$timeout)) 1800 else opts$timeout)
jobs <- as.integer(if (is.null(opts$jobs)) c(4, 2, 1, 1)[level] else opts$jobs)

# --- builds and data ------------------------------------------------------------

base_sha <- resolve_ref(opts$baseline)
cand_sha <- resolve_ref(opts$candidate)
self_run <- identical(base_sha, cand_sha)
use_cache <- !opts$no_cache && !self_run
libs <- list(
  baseline = install_build(base_sha),
  candidate = install_build(cand_sha)
)
shas <- list(baseline = base_sha, candidate = cand_sha)
check_data_manifest(level)

scen_env <- new.env()
sys.source(bench_path("scenarios", sprintf("level_%d.R", level)), envir = scen_env)
scenarios <- scen_env$scenarios
if (!is.null(opts$scenarios)) {
  scenarios <- scenarios[grepl(opts$scenarios, names(scenarios))]
}
if (!length(scenarios)) stop("no scenarios selected")
solver_filter <- if (is.null(opts$solvers)) NULL else strsplit(opts$solvers, ",")[[1]]

# --- environment --------------------------------------------------------------

dep_pkgs <- c("Matrix", "Rcpp", "RcppArmadillo", "terra", "sf", "exactextractr",
              "rcbc", "highs", "gurobi", "ape", "prioritizrdata", "digest", "callr")
pkg_version <- function(p) {
  tryCatch(as.character(utils::packageVersion(p)), error = function(e) NA_character_)
}
cpu <- tryCatch({
  x <- grep("^model name", readLines("/proc/cpuinfo"), value = TRUE)[1]
  trimws(sub("^.*:", "", x))
}, error = function(e) NA_character_)
ram_gib <- tryCatch({
  x <- grep("^MemTotal:", readLines("/proc/meminfo"), value = TRUE)
  round(as.numeric(gsub("[^0-9]", "", x)) / 1024^2, 1)
}, error = function(e) NA_real_)
env <- list(
  date = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
  r_version = R.version.string,
  platform = R.version$platform,
  cpu = cpu, cores = parallel::detectCores(), ram_gib = ram_gib,
  baseline_ref = opts$baseline, baseline_sha = base_sha,
  candidate_ref = opts$candidate, candidate_sha = cand_sha,
  level = level, repeats = repeats, time_limit = time_limit,
  packages = as.list(stats::setNames(vapply(dep_pkgs, pkg_version, ""), dep_pkgs)),
  data_manifest_sha256 = sha256_file(bench_path(data_manifest_file(level)))
)
# cached check results are only reused under the same R, dependencies,
# data, bench code (helpers and this level's scenarios) and time limit
bench_code <- c(
  sort(list.files(bench_path("R"), "\\.R$", full.names = TRUE)),
  bench_path("scenarios", sprintf("level_%d.R", level))
)
env$bench_code_sha256 <- digest::digest(
  vapply(bench_code, sha256_file, character(1), USE.NAMES = FALSE),
  algo = "sha256"
)
env_key <- substr(digest::digest(
  list(env$r_version, env$packages, env$data_manifest_sha256,
       env$bench_code_sha256, time_limit),
  algo = "sha256"
), 1, 12)

out_dir <- if (!is.null(opts$out)) opts$out else bench_path(
  "results", sprintf("%s_%s_%s_L%d", format(Sys.Date(), "%Y-%m-%d"),
                     short_sha(base_sha), short_sha(cand_sha), level)
)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# --- child processes ------------------------------------------------------------

child_fun <- function(root, fun, arg) {
  Sys.setenv(BENCH_ROOT = root)
  for (f in c("common.R", "data.R", "fingerprint.R", "worker.R")) {
    source(file.path(root, "R", f))
  }
  get(fun)(arg)
}

# One timing run in a fresh process.
run_child <- function(version, task) {
  task$lib <- libs[[version]]
  task$sha <- shas[[version]]
  task$time_limit <- time_limit
  callr::r(
    child_fun,
    args = list(root = bench_root(), fun = "run_task", arg = task),
    libpath = c(task$lib, .libPaths()),
    timeout = timeout,
    show = FALSE
  )
}

check_cache_path <- function(sha, scenario, solver) {
  bench_path("cache", "checks", short_sha(sha), env_key,
             sprintf("L%d_%s@%s.rds", level, scenario, solver))
}

# Checks for both versions run in parallel worker processes (--jobs per
# version; checks are not timed, so this is safe). Each worker loads the
# packages once and runs a chunk of checks. Results are written to a
# directory of this run; good ones are then copied to the cache.
check_todo <- function(version, pairs) {
  sha <- shas[[version]]
  run_dir <- file.path(tempdir(), "checks", version)
  cached <- list()
  todo <- list()
  for (k in seq_len(nrow(pairs))) {
    key <- paste(pairs$scenario[k], pairs$solver[k], sep = "@")
    path <- check_cache_path(sha, pairs$scenario[k], pairs$solver[k])
    if (use_cache && file.exists(path)) {
      cached[[key]] <- readRDS(path)
      cached[[key]]$cached <- TRUE
    } else {
      todo[[length(todo) + 1]] <- list(
        scenario = pairs$scenario[k], solver = pairs$solver[k],
        out = file.path(run_dir, paste0(key, ".rds"))
      )
    }
  }
  message(sprintf("checks for %s (%s): %d to run, %d cached", version,
                  short_sha(sha), length(todo), length(cached)))
  list(version = version, cached = cached, todo = todo)
}

start_workers <- function(plan) {
  if (!length(plan$todo)) return(list())
  n <- min(jobs, length(plan$todo))
  # deal tasks round-robin so slow scenarios spread across workers
  chunks <- split(plan$todo, rep_len(seq_len(n), length(plan$todo)))
  lapply(chunks, function(tasks) {
    batch <- list(lib = libs[[plan$version]], sha = shas[[plan$version]],
                  level = level, time_limit = time_limit, tasks = tasks)
    callr::r_bg(
      child_fun,
      args = list(root = bench_root(), fun = "run_check_batch", arg = batch),
      libpath = c(batch$lib, .libPaths()),
      stdout = "|", stderr = "2>&1"
    )
  })
}

collect_results <- function(plan, err) {
  sha <- shas[[plan$version]]
  results <- plan$cached
  for (task in plan$todo) {
    key <- paste(task$scenario, task$solver, sep = "@")
    if (file.exists(task$out)) {
      res <- readRDS(task$out)
      # only clean results are cached: an error may be transient
      if (!is.null(res$canon) && is.null(res$error)) {
        cached <- check_cache_path(sha, task$scenario, task$solver)
        dir.create(dirname(cached), recursive = TRUE, showWarnings = FALSE)
        file.copy(task$out, cached, overwrite = TRUE)
      }
    } else {
      res <- list(error = paste("worker stopped before this check:", err))
    }
    if (!is.null(res$fingerprint)) {
      write_json(
        c(list(prioritizr_sha = sha, scenario = task$scenario, level = level),
          res$fingerprint),
        bench_path("results", "fingerprints", short_sha(sha),
                   sprintf("L%d_%s.json", level, task$scenario))
      )
    }
    results[[key]] <- res
  }
  results
}

# Start workers, stream their output and wait; returns the error text of any
# worker that exited badly (or "timeout").
wait_workers <- function(procs, n_tasks) {
  if (!length(procs)) return(NULL)
  deadline <- Sys.time() + timeout * max(1, ceiling(n_tasks / max(1, length(procs))))
  while (any(vapply(procs, function(p) p$is_alive(), logical(1)))) {
    for (p in procs) {
      out <- tryCatch(p$read_output_lines(), error = function(e) character())
      if (length(out)) cat(out, sep = "\n")
    }
    if (Sys.time() > deadline) {
      for (p in procs) p$kill()
      message("checks hit the timeout; unfinished checks are reported as errors")
      break
    }
    Sys.sleep(0.5)
  }
  for (p in procs) {
    out <- tryCatch(p$read_all_output_lines(), error = function(e) character())
    if (length(out)) cat(out, sep = "\n")
  }
  err <- paste(unique(unlist(lapply(procs, function(p) {
    if (!p$is_alive() && !identical(p$get_exit_status(), 0L)) {
      sprintf("exit status %s", format(p$get_exit_status()))
    }
  }))), collapse = "; ")
  if (nzchar(err)) err else "timeout"
}

run_all_checks <- function(pairs) {
  plans <- list(baseline = check_todo("baseline", pairs),
                candidate = check_todo("candidate", pairs))
  n_todo <- function(p) length(p$todo)
  if (level >= 3) {
    # NPLCC problems are large: one version's workers at a time
    errs <- lapply(plans, function(p) wait_workers(start_workers(p), n_todo(p)))
  } else {
    workers <- lapply(plans, start_workers)
    err <- wait_workers(unlist(workers, recursive = FALSE),
                        sum(vapply(plans, n_todo, integer(1))))
    errs <- list(baseline = err, candidate = err)
  }
  mapply(function(p, e) collect_results(p, err = if (is.null(e)) "timeout" else e),
         plans, errs, SIMPLIFY = FALSE)
}

# --- checks -----------------------------------------------------------------------

pairs <- do.call(rbind, lapply(names(scenarios), function(n) {
  s <- scenarios[[n]]$solvers
  if (is.null(s)) s <- "cbc"
  if (!is.null(solver_filter)) s <- intersect(s, solver_filter)
  if (!length(s)) return(NULL)
  data.frame(scenario = n, solver = s, stringsAsFactors = FALSE)
}))
if (is.null(pairs)) stop("no scenario and solver pairs selected")
message(sprintf("checks: %d scenario and solver pairs, baseline %s, candidate %s%s",
                nrow(pairs), short_sha(base_sha), short_sha(cand_sha),
                if (self_run) " (self run, no cache)" else ""))
all_res <- run_all_checks(pairs)
base_res <- all_res$baseline
cand_res <- all_res$candidate

check_rows <- list()
for (k in seq_len(nrow(pairs))) {
  sc_name <- pairs$scenario[k]
  solver <- pairs$solver[k]
  key <- paste(sc_name, solver, sep = "@")
  base <- base_res[[key]]
  cand <- cand_res[[key]]
  if (is.null(base$canon) || is.null(cand$canon)) {
    row <- list(scenario = sc_name, solver = solver, problem = "error",
                problem_detail = "", objective_baseline = "",
                objective_candidate = "", objective = "", oracle = "",
                solution = "", values = "", result = "fail",
                note = substr(paste(c(base$error, cand$error), collapse = " | "), 1, 300))
  } else {
    row <- tryCatch(
      check_verdict(sc_name, solver, base, cand),
      error = function(e) list(
        scenario = sc_name, solver = solver, problem = "error",
        problem_detail = "", objective_baseline = "", objective_candidate = "",
        objective = "", oracle = "", solution = "", values = "",
        result = "fail",
        note = substr(paste("verdict failed:", conditionMessage(e)), 1, 300)
      )
    )
  }
  row$wall_baseline <- round(if (is.null(base$wall)) NA else base$wall, 1)
  row$wall_candidate <- round(if (is.null(cand$wall)) NA else cand$wall, 1)
  check_rows[[length(check_rows) + 1]] <- as.data.frame(row)
  message(sprintf("  %-34s %-7s %s (problem %s, objective %s)", sc_name, solver,
                  row$result, row$problem, row$objective))
}
checks <- do.call(rbind, check_rows)
utils::write.csv(checks, file.path(out_dir, "checks.csv"), row.names = FALSE)

# --- timing -----------------------------------------------------------------------

runs <- NULL
timing_failures <- NULL
timed_names <- names(scenarios)[vapply(scenarios, function(s) !isFALSE(s$timing), logical(1))]
if (repeats > 0 && length(timed_names)) {
  message(sprintf("timing: %d scenarios x %d repeats x 2 versions",
                  length(timed_names), repeats))
  run_rows <- list()
  fail_rows <- list()
  for (sc_name in timed_names) {
    for (k in seq_len(repeats)) {
      for (version in c("baseline", "candidate")) {
        message(sprintf("  %s rep %d %s", sc_name, k, version))
        r <- tryCatch(
          run_child(version, list(mode = "time", level = level,
                                  scenario = sc_name, solver = "cbc")),
          error = function(e) {
            msg <- conditionMessage(e)
            message("    failed: ", msg)
            fail_rows[[length(fail_rows) + 1]] <<- data.frame(
              scenario = sc_name, version = version, rep = k,
              error = substr(gsub("\\s+", " ", msg), 1, 300)
            )
            NULL
          }
        )
        if (is.null(r)) next
        r$version <- version
        r$rep <- k
        r$scenario <- sc_name
        run_rows[[length(run_rows) + 1]] <- r
      }
    }
  }
  runs <- do.call(rbind, run_rows)
  if (!is.null(runs)) {
    utils::write.csv(runs, file.path(out_dir, "runs.csv"), row.names = FALSE)
  }
  if (length(fail_rows)) {
    timing_failures <- do.call(rbind, fail_rows)
    utils::write.csv(timing_failures, file.path(out_dir, "timing_failures.csv"),
                     row.names = FALSE)
  }
}
timing <- timing_table(runs, repeats)
if (!is.null(timing)) {
  utils::write.csv(timing, file.path(out_dir, "timing.csv"), row.names = FALSE)
}

# --- report -----------------------------------------------------------------------

write_json(env, file.path(out_dir, "env.json"))
meta <- c(env, list(baseline_short = short_sha(base_sha),
                    candidate_short = short_sha(cand_sha)))
verdict <- write_summary(file.path(out_dir, "summary.md"), meta, checks, timing,
                         timing_failures)
message(sprintf("%s; results in %s", verdict, out_dir))
quit(status = if (startsWith(verdict, "PASS")) 0 else 1)
