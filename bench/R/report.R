# Verdicts and the Markdown summary (parent process).

OBJ_REL_TOL <- 1e-6
OBJ_ABS_TOL <- 1e-9

obj_close <- function(a, b) {
  if (length(a) != length(b) || !length(a)) return(FALSE)
  if (!identical(is.na(a), is.na(b))) return(FALSE)
  a <- a[!is.na(a)]
  b <- b[!is.na(b)]
  # infinities (for example the replacement importance of a unit whose
  # removal makes the problem infeasible) must match exactly: Inf - Inf is
  # NaN, and Inf against a finite value would pass the relative tolerance
  inf <- is.infinite(a) | is.infinite(b)
  if (any(inf & a != b)) return(FALSE)
  a <- a[!inf]
  b <- b[!inf]
  isTRUE(all(abs(a - b) <= pmax(OBJ_REL_TOL * pmax(abs(a), abs(b)), OBJ_ABS_TOL)))
}

# Check solutions against a compiled problem (the baseline's), so a solution
# written back to the wrong planning units fails even when its objective
# matches. Planning unit variables are the first units x zones columns, zone
# by zone. Checks each constraint row that involves only those variables,
# their bounds, and the objective when there are no other variables.
# Returns "ok", "n/a (...)" or a description of the failure.
solution_check <- function(canon, sol, objective) {
  if (is.null(sol) || !length(sol)) return("no solution")
  if (anyNA(sol)) return("solution has NA values")
  npu <- canon$counts[["planning_units"]]
  nz <- canon$counts[["zones"]]
  if (nrow(sol) != npu) {
    return(sprintf("n/a (%d solution rows, %d planning units)", nrow(sol), npu))
  }
  if (ncol(sol) %% nz != 0) return("n/a (solution columns do not match zones)")
  n_pu_cols <- npu * nz
  t <- A_triplet(canon$A)
  pu_only_rows <- setdiff(seq_len(canon$A$Dim[1]), unique(t$i[t$j > n_pu_cols]))
  t <- t[t$i %in% pu_only_rows, ]
  objective_checked <- canon$A$Dim[2] == n_pu_cols && is.null(canon$multi_obj)
  n_sol <- ncol(sol) / nz
  for (k in seq_len(n_sol)) {
    x <- as.numeric(sol[, (k - 1) * nz + seq_len(nz)])
    if (any(x < canon$lb[seq_len(n_pu_cols)] - 1e-6) ||
        any(x > canon$ub[seq_len(n_pu_cols)] + 1e-6)) {
      return(sprintf("solution %d outside variable bounds", k))
    }
    ax <- numeric(canon$A$Dim[1])
    if (nrow(t)) {
      v <- tapply(t$x * x[t$j], t$i, sum)
      ax[as.integer(names(v))] <- v
    }
    r <- pu_only_rows
    tol <- 1e-6 * pmax(1, abs(canon$rhs[r]))
    bad <- (canon$sense[r] == "<=" & ax[r] > canon$rhs[r] + tol) |
      (canon$sense[r] == ">=" & ax[r] < canon$rhs[r] - tol) |
      (canon$sense[r] == "=" & abs(ax[r] - canon$rhs[r]) > tol)
    if (any(bad)) {
      return(sprintf("solution %d breaks %d constraint rows", k, sum(bad)))
    }
    if (objective_checked && k <= length(objective) &&
        !obj_close(sum(canon$obj * x), objective[k])) {
      return(sprintf("solution %d gives objective %s, solver reported %s", k,
                     fmt_num(sum(canon$obj * x)), fmt_num(objective[k])))
    }
  }
  sprintf("ok (%d rows%s)", length(pu_only_rows),
          if (objective_checked) ", objective" else "")
}

is_optimal <- function(status) {
  length(status) > 0 && all(grepl("optimal", tolower(status))) &&
    !any(grepl("sub|not|non", tolower(status)))
}

fmt_num <- function(x) {
  if (is.null(x) || !length(x)) return("")
  paste(format(x, digits = 10), collapse = "; ")
}

# One row of the checks table.
check_verdict <- function(scenario, solver, base, cand) {
  row <- list(
    scenario = scenario, solver = solver, problem = "", problem_detail = "",
    objective_baseline = "", objective_candidate = "", objective = "",
    oracle = "", solution = "", values = "", result = "fail", note = ""
  )
  pv <- compare_problems(base$canon, cand$canon)
  row$problem <- pv$verdict
  row$problem_detail <- pv$detail
  optional <- solver != "cbc"
  if (!is.null(base$error) || !is.null(cand$error)) {
    same_error <- identical(base$error, cand$error)
    row$objective <- "error"
    row$note <- substr(paste(unique(c(base$error, cand$error)), collapse = " | "), 1, 200)
    # an optional solver failing the same way in both is skipped, but only
    # if the compiled problems still match
    if (same_error && optional && pv$verdict != "different") row$result <- "skipped"
    return(row)
  }
  row$objective_baseline <- fmt_num(base$objective)
  row$objective_candidate <- fmt_num(cand$objective)
  # the first (or only) solution must be optimal; later portfolio solutions
  # may be suboptimal by design (gap and pool portfolios), but both versions
  # must report the same statuses
  ok_status <- is_optimal(base$status[1]) && is_optimal(cand$status[1]) &&
    identical(unname(base$status), unname(cand$status))
  ok_obj <- obj_close(base$objective, cand$objective)
  # with a gap, the same compiled problem on one thread still gives the same
  # objective; a reordered one may take another path, so it only has to be
  # within the gap
  gap <- max(c(0, base$gap, cand$gap))
  within_gap <- !ok_obj && gap > 0 && pv$verdict == "equivalent" &&
    length(base$objective) == length(cand$objective) &&
    isTRUE(all(abs(base$objective - cand$objective) <=
                 gap * pmax(abs(base$objective), abs(cand$objective))))
  ok_obj <- ok_obj || within_gap
  row$objective <- if (!ok_status) {
    sprintf("not optimal (%s / %s)", paste(base$status, collapse = ","),
            paste(cand$status, collapse = ","))
  } else if (within_gap) sprintf("within gap %s", format(gap))
  else if (ok_obj) "match" else "differs"
  ok_oracle <- TRUE
  if (!is.null(base$oracle)) {
    ok_oracle <- obj_close(base$objective[1], base$oracle) &&
      obj_close(cand$objective[1], cand$oracle)
    row$oracle <- if (ok_oracle) "match" else sprintf("differs (optimum %s)", fmt_num(base$oracle))
  }
  same_shape <- identical(dim(base$solution), dim(cand$solution))
  same_solution <- same_shape && !anyNA(cand$solution) &&
    isTRUE(all(abs(base$solution - cand$solution) < 1e-6))
  base_sol_check <- solution_check(base$canon, base$solution, base$objective)
  cand_sol_check <- solution_check(base$canon, cand$solution, cand$objective)
  ok_solution <- same_shape && !anyNA(cand$solution) &&
    !grepl("^(no |solution )", cand_sol_check)
  row$solution <- paste0(
    if (same_solution) "same" else if (!same_shape) "shape differs"
    else if (anyNA(cand$solution)) "candidate has NA values"
    else sprintf("%d values differ", sum(abs(base$solution - cand$solution) >= 1e-6)),
    "; candidate on baseline problem: ", cand_sol_check
  )
  if (!identical(base_sol_check, cand_sol_check) && !grepl("^ok", base_sol_check)) {
    row$note <- paste("baseline solution check:", base_sol_check)
  }
  ok_values <- TRUE
  if (!is.null(base$values) || !is.null(cand$values)) {
    if (!is.null(attr(base$values, "error")) || !is.null(attr(cand$values, "error"))) {
      ok_values <- FALSE
      row$values <- "error"
      row$note <- substr(paste(c(attr(base$values, "error"), attr(cand$values, "error")),
                               collapse = " | "), 1, 200)
    } else if (obj_close(base$values, cand$values)) {
      row$values <- "match"
    } else if (!same_solution) {
      row$values <- "differ (solutions differ)"
    } else {
      ok_values <- FALSE
      row$values <- "differ"
    }
  }
  pass <- pv$verdict != "different" && ok_status && ok_obj && ok_oracle &&
    ok_values && ok_solution
  row$result <- if (!pass) "fail" else if (pv$verdict == "equivalent") "pass (equivalent)" else "pass"
  row
}

TIMED_STAGES <- c("load", "build", "compile", "solve", "solver_runtime")

# runs: data.frame with version, rep, scenario, stage, seconds, peak_mib.
timing_table <- function(runs, n_repeats) {
  if (is.null(runs) || !nrow(runs)) return(NULL)
  peak <- stats::aggregate(peak_mib ~ version + rep + scenario, runs, max)
  peak$stage <- "peak_mib"
  peak$seconds <- peak$peak_mib
  x <- rbind(
    runs[runs$stage %in% TIMED_STAGES, c("version", "rep", "scenario", "stage", "seconds")],
    peak[, c("version", "rep", "scenario", "stage", "seconds")]
  )
  out <- list()
  for (sc in unique(x$scenario)) for (st in c(TIMED_STAGES, "peak_mib")) {
    b <- x$seconds[x$scenario == sc & x$stage == st & x$version == "baseline"]
    c <- x$seconds[x$scenario == sc & x$stage == st & x$version == "candidate"]
    if (!length(b) || !length(c)) next
    verdict <- if (max(c) < min(b)) "faster" else if (min(c) > max(b)) "slower" else "within noise"
    if (st == "peak_mib") verdict <- sub("faster", "less", sub("slower", "more", verdict))
    # the bar is 5 finished runs per version, not 5 requested
    if (min(length(b), length(c)) < 5 && verdict != "within noise") {
      verdict <- paste(verdict, "(indicative)")
    }
    if (st == "load") verdict <- "reported only"
    out[[length(out) + 1]] <- data.frame(
      scenario = sc, stage = st,
      baseline_median = stats::median(b), baseline_min = min(b), baseline_max = max(b),
      candidate_median = stats::median(c), candidate_min = min(c), candidate_max = max(c),
      ratio = stats::median(c) / stats::median(b),
      runs = sprintf("%d / %d", length(b), length(c)),
      verdict = verdict
    )
  }
  do.call(rbind, out)
}

md_table <- function(df) {
  if (is.null(df) || !nrow(df)) return("(none)")
  # one space inside each pipe and no empty cells (markdownlint MD060);
  # as.matrix() inside apply() pads numbers, hence trimws()
  esc <- function(x) {
    x <- trimws(gsub("\\|", "\\\\|", gsub("\\s*\n\\s*", " ", as.character(x))))
    x[is.na(x) | !nzchar(x)] <- "-"
    x
  }
  c(
    paste0("| ", paste(names(df), collapse = " | "), " |"),
    paste0("|", paste(rep(" --- ", ncol(df)), collapse = "|"), "|"),
    apply(df, 1, function(r) paste0("| ", paste(esc(r), collapse = " | "), " |"))
  )
}

fmt_t <- function(med, lo, hi, stage) {
  d <- if (stage == "peak_mib") 0 else 2
  sprintf("%s (%s to %s)", formatC(med, format = "f", digits = d),
          formatC(lo, format = "f", digits = d), formatC(hi, format = "f", digits = d))
}

write_summary <- function(path, meta, checks, timing, timing_failures = NULL) {
  n_fail <- sum(checks$result == "fail")
  n_tfail <- if (is.null(timing_failures)) 0 else nrow(timing_failures)
  verdict <- if (n_fail == 0 && n_tfail == 0) "PASS" else sprintf(
    "FAIL (%d of %d checks, %d failed timing runs)", n_fail, nrow(checks), n_tfail
  )
  lines <- c(
    sprintf("# Bench run: %s against %s, level %s", meta$candidate_short,
            meta$baseline_short, meta$level),
    "",
    sprintf("Verdict: **%s**", verdict),
    "",
    sprintf("- Baseline: `%s` (%s)", meta$baseline_sha, meta$baseline_ref),
    sprintf("- Candidate: `%s` (%s)", meta$candidate_sha, meta$candidate_ref),
    sprintf("- Date: %s; machine: %s, %s cores, %s GiB RAM; %s",
            meta$date, meta$cpu, meta$cores, meta$ram_gib, meta$r_version),
    sprintf("- Timing repeats per version: %s (alternating baseline and candidate)",
            meta$repeats),
    sprintf("- Environment and package versions: `env.json`"),
    "",
    "## Checks",
    "",
    "Compiled problem: identical (hash match), equivalent (same up to row and",
    "column order or within 1e-12) or different. Objective: optimal in both and",
    "within 1e-6 relative. Oracle: brute-force optimum. Solution: each candidate",
    "solution is also checked against the baseline's compiled problem (bounds,",
    "constraints on planning unit variables, objective value); a different",
    "solution with the same objective is not a failure.",
    "",
    md_table(checks[, c("scenario", "solver", "problem", "objective", "oracle",
                        "solution", "values", "result")])
  )
  notes <- checks[nzchar(checks$problem_detail) | nzchar(checks$note),
                  c("scenario", "solver", "problem_detail", "note")]
  if (nrow(notes)) lines <- c(lines, "", "### Details", "", md_table(notes))
  if (n_tfail) {
    lines <- c(lines, "", "## Failed timing runs", "", md_table(timing_failures))
  }
  if (!is.null(timing) && nrow(timing)) {
    tt <- data.frame(
      scenario = timing$scenario, stage = timing$stage,
      baseline = mapply(fmt_t, timing$baseline_median, timing$baseline_min,
                        timing$baseline_max, timing$stage),
      candidate = mapply(fmt_t, timing$candidate_median, timing$candidate_min,
                         timing$candidate_max, timing$stage),
      ratio = sprintf("%.3f", timing$ratio),
      runs = timing$runs,
      verdict = timing$verdict
    )
    lines <- c(
      lines, "", "## Timing", "",
      "Seconds (peak_mib: MiB), median (min to max). A stage is faster or slower",
      "only when the two sets of runs do not overlap; with 5 runs each that",
      "happens by chance under 1% of the time when nothing changed. Fewer than",
      "5 finished runs on either side are marked indicative. `runs` is",
      "baseline / candidate runs finished. `load` is reported, not compared.",
      "`solve` is the wall time of `solve()`, which compiles again;",
      "`solver_runtime` is the `runtime` attribute.",
      "",
      md_table(tt)
    )
  }
  writeLines(lines, path)
  invisible(verdict)
}
