# Compiled problem fingerprints and their comparison.
#
# canonical_problem() runs in the child process with the build under test
# loaded. compare_problems() runs in the parent on two cached canonical
# forms and gives the verdict: identical, equivalent or different
# (docs/design/02_bench_harness.md, "Compiled problem identity").

COMPONENTS <- c(
  "dims", "counts", "obj_id", "modelsense", "obj", "rhs", "sense", "lb", "ub", "vtype",
  "row_ids", "col_ids", "A", "compressed_formulation", "multi_obj",
  "multi_modelsense"
)

# Canonical form of an OptimizationProblem (or of a multi_compile() result).
canonical_problem <- function(x) {
  multi_obj <- NULL
  multi_modelsense <- NULL
  if (is.list(x) && !inherits(x, "OptimizationProblem")) {
    multi_obj <- unname(as.matrix(x$obj))
    multi_modelsense <- as.character(x$modelsense)
    x <- x$opt
  }
  A <- methods::as(x$A(), "CsparseMatrix")
  A <- methods::as(A, "generalMatrix")
  A <- methods::as(A, "dMatrix")
  list(
    dims = c(nrow = x$nrow(), ncol = x$ncol()),
    # used to map solutions back to planning units and zones
    counts = c(
      planning_units = x$number_of_planning_units(),
      zones = x$number_of_zones(),
      features = x$number_of_features()
    ),
    obj_id = tryCatch(as.character(x$obj_id()), error = function(e) NULL),
    modelsense = x$modelsense(),
    obj = as.numeric(x$obj()),
    rhs = as.numeric(x$rhs()),
    sense = as.character(x$sense()),
    lb = as.numeric(x$lb()),
    ub = as.numeric(x$ub()),
    vtype = as.character(x$vtype()),
    row_ids = as.character(x$row_ids()),
    col_ids = as.character(x$col_ids()),
    # slots kept as stored: no drop0(), so explicit zeros count
    A = list(i = A@i, p = A@p, x = A@x, Dim = A@Dim),
    compressed_formulation = x$compressed_formulation(),
    multi_obj = multi_obj,
    multi_modelsense = multi_modelsense
  )
}

hash_object <- function(x) {
  digest::digest(x, algo = "sha256", serializeVersion = 3)
}

fingerprint_hashes <- function(canon) {
  comp <- vapply(canon[COMPONENTS], hash_object, character(1))
  list(
    hash = hash_object(canon[COMPONENTS]),
    components = as.list(comp),
    nrow = canon$dims[["nrow"]],
    ncol = canon$dims[["ncol"]],
    nnz = length(canon$A$x)
  )
}

# ---------------------------------------------------------------------------
# Comparison (parent process)

rel_close <- function(a, b, tol = 1e-12) {
  if (length(a) != length(b)) return(FALSE)
  if (!length(a)) return(TRUE)
  # NA matches only NA
  if (!identical(is.na(a), is.na(b))) return(FALSE)
  a <- a[!is.na(a)]
  b <- b[!is.na(b)]
  same_inf <- (is.infinite(a) | is.infinite(b))
  if (any(same_inf & a != b)) return(FALSE)
  a <- a[!same_inf]
  b <- b[!same_inf]
  all(abs(a - b) <= tol * pmax(abs(a), abs(b), 1e-300) | a == b)
}

max_abs_diff <- function(a, b) {
  if (length(a) != length(b) || !length(a)) return(NA_real_)
  d <- abs(a - b)
  d[is.na(d)] <- 0
  d[!is.finite(d)] <- Inf
  max(d)
}

# Triplet view of the canonical A, 1-based.
A_triplet <- function(A) {
  j <- rep(seq_len(A$Dim[2]), diff(A$p))
  data.frame(i = A$i + 1L, j = j, x = A$x)
}

# Assign each row and column a class label by its content, refined a few
# rounds so that labels also reflect the labels of their neighbours
# (Weisfeiler-Lehman style). Values are rounded for labelling only; the final
# check uses the 1e-12 tolerance on the permuted problems.
wl_labels <- function(canon, rounds = 3) {
  t <- A_triplet(canon$A)
  key <- function(...) paste(..., sep = "|")
  r <- function(x) format(signif(x, 10), digits = 10)
  col_lab <- key(r(canon$obj), r(canon$lb), r(canon$ub), canon$vtype)
  row_lab <- key(r(canon$rhs), canon$sense, canon$row_ids)
  for (k in seq_len(rounds)) {
    row_nb <- tapply(paste0(col_lab[t$j], ":", r(t$x)), t$i, function(z) {
      paste(sort(z), collapse = ",")
    })
    row_new <- row_lab
    idx <- as.integer(names(row_nb))
    row_new[idx] <- key(row_lab[idx], row_nb)
    col_nb <- tapply(paste0(row_lab[t$i], ":", r(t$x)), t$j, function(z) {
      paste(sort(z), collapse = ",")
    })
    col_new <- col_lab
    idx <- as.integer(names(col_nb))
    col_new[idx] <- key(col_lab[idx], col_nb)
    row_lab <- vapply(row_new, digest::digest, character(1), algo = "xxhash64")
    col_lab <- vapply(col_new, digest::digest, character(1), algo = "xxhash64")
  }
  list(row = unname(row_lab), col = unname(col_lab))
}

# Permutations that map candidate rows/columns onto baseline positions, or
# NULL if the label multisets differ.
match_by_labels <- function(base_lab, cand_lab) {
  if (!identical(sort(base_lab), sort(cand_lab))) return(NULL)
  # order both by label, ties kept in original order, then pair up
  ob <- order(base_lab, seq_along(base_lab))
  oc <- order(cand_lab, seq_along(cand_lab))
  perm <- integer(length(base_lab))
  perm[ob] <- oc
  perm # perm[k] = candidate index placed at baseline position k
}

permute_canon <- function(canon, row_perm, col_perm) {
  t <- A_triplet(canon$A)
  inv_row <- integer(length(row_perm))
  inv_row[row_perm] <- seq_along(row_perm)
  inv_col <- integer(length(col_perm))
  inv_col[col_perm] <- seq_along(col_perm)
  M <- Matrix::sparseMatrix(
    i = inv_row[t$i], j = inv_col[t$j], x = t$x, dims = canon$A$Dim
  )
  M <- methods::as(M, "generalMatrix")
  out <- canon
  for (v in c("obj", "lb", "ub", "vtype", "col_ids")) {
    if (length(canon[[v]]) == length(col_perm)) out[[v]] <- canon[[v]][col_perm]
  }
  for (v in c("rhs", "sense", "row_ids")) {
    if (length(canon[[v]]) == length(row_perm)) out[[v]] <- canon[[v]][row_perm]
  }
  if (!is.null(canon$multi_obj)) out$multi_obj <- canon$multi_obj[, col_perm, drop = FALSE]
  out$A <- list(i = M@i, p = M@p, x = M@x, Dim = M@Dim)
  out
}

numeric_components <- c("obj", "rhs", "lb", "ub")

# Component-by-component differences between two canonical forms in the same
# row and column order.
component_diffs <- function(base, cand) {
  out <- list()
  for (v in COMPONENTS) {
    b <- base[[v]]
    c <- cand[[v]]
    if (identical(b, c)) next
    if (v %in% numeric_components) {
      ok <- rel_close(b, c)
      out[[v]] <- list(
        within_tol = ok,
        n = if (length(b) == length(c)) sum(b != c, na.rm = TRUE) else NA,
        max_abs = max_abs_diff(b, c)
      )
    } else if (v == "multi_obj") {
      ok <- identical(dim(b), dim(c)) && rel_close(as.numeric(b), as.numeric(c))
      out[[v]] <- list(within_tol = ok, n = NA, max_abs = max_abs_diff(as.numeric(b), as.numeric(c)))
    } else if (v == "A") {
      same_pattern <- identical(b$i, c$i) && identical(b$p, c$p) && identical(b$Dim, c$Dim)
      ok <- same_pattern && rel_close(b$x, c$x)
      out[[v]] <- list(
        within_tol = ok,
        n = if (same_pattern) sum(b$x != c$x) else abs(length(b$x) - length(c$x)),
        max_abs = if (same_pattern) max_abs_diff(b$x, c$x) else NA_real_,
        pattern = if (same_pattern) "same" else "differs"
      )
    } else {
      out[[v]] <- list(
        within_tol = FALSE,
        n = if (length(b) == length(c)) sum(b != c) else NA,
        max_abs = NA_real_
      )
    }
  }
  out
}

# Verdict for one scenario: list(verdict, detail).
compare_problems <- function(base, cand) {
  if (identical(hash_object(base[COMPONENTS]), hash_object(cand[COMPONENTS]))) {
    return(list(verdict = "identical", detail = ""))
  }
  diffs <- component_diffs(base, cand)
  if (length(diffs) && all(vapply(diffs, `[[`, logical(1), "within_tol"))) {
    return(list(
      verdict = "equivalent",
      detail = paste("values within 1e-12 in:", paste(names(diffs), collapse = ", "))
    ))
  }
  describe <- function(d) {
    paste(vapply(names(d), function(v) {
      sprintf("%s (n=%s, max abs %s)", v, format(d[[v]]$n), format(d[[v]]$max_abs, digits = 3))
    }, character(1)), collapse = "; ")
  }
  # try a row and column reordering
  same_shape <- identical(base$dims, cand$dims) &&
    length(base$A$x) == length(cand$A$x) &&
    identical(base$modelsense, cand$modelsense) &&
    identical(base$compressed_formulation, cand$compressed_formulation)
  if (same_shape) {
    lb <- wl_labels(base)
    lc <- wl_labels(cand)
    rp <- match_by_labels(lb$row, lc$row)
    cp <- match_by_labels(lb$col, lc$col)
    if (!is.null(rp) && !is.null(cp)) {
      # planning unit columns map solutions to units, so they may not move:
      # swapping them would pass the objective check yet mislabel solutions
      n_pu_cols <- prod(base$counts[c("planning_units", "zones")])
      if (any(cp[seq_len(n_pu_cols)] != seq_len(n_pu_cols))) {
        return(list(
          verdict = "different",
          detail = paste("same up to reordering, but planning unit columns",
                         "moved:", describe(diffs))
        ))
      }
      moved <- permute_canon(cand, rp, cp)
      d2 <- component_diffs(base, moved)
      if (!length(d2) || all(vapply(d2, `[[`, logical(1), "within_tol"))) {
        return(list(
          verdict = "equivalent",
          detail = sprintf(
            "same up to reordering: %d rows and %d columns moved",
            sum(rp != seq_along(rp)), sum(cp != seq_along(cp))
          )
        ))
      }
    }
  }
  list(verdict = "different", detail = describe(diffs))
}
