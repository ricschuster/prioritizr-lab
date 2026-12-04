# T3 spot check: do test oracles share formulas with the code, and are
# there brute-force optimality tests?
#
# Shows, for prioritizr at e128ed9f:
#  1. a tally over the 31 tests/testthat/test_add_*{objective,constraints,
#     penalties}.R files: compile vs solve test blocks, expectations whose
#     expected value is a hand-written literal vector (independent oracle),
#     and penalty solve blocks that only check shape properties;
#  2. that no test enumerates all solutions to check optimality;
#  3. one concrete shared formula (boundary compile test vs package code);
#  4. where independent oracles do exist (terra::perim, r_*_given_* helpers).
#
# Run: Rscript T3.R  (reads the sibling prioritizr clone; no solver needed)

pkg <- normalizePath("../../../../../prioritizr")
td <- file.path(pkg, "tests", "testthat")
cat("prioritizr HEAD:", system2("git", c("-C", pkg, "rev-parse", "--short",
  "HEAD"), stdout = TRUE), "\n\n")

files <- list.files(td, "^test_add_.*(objective|constraints|penalties).*\\.R$")
tally <- do.call(rbind, lapply(files, function(f) {
  x <- readLines(file.path(td, f))
  data.frame(
    file = sub("^test_add_", "", sub("\\.R$", "", f)),
    compile = sum(grepl('test_that\\(".*compile', x)),
    solve = sum(grepl('test_that\\(".*solve', x)),
    literal_expect = sum(grepl(
      "expect_(equal|identical)\\(.*,\\s*c\\(\\s*-?[0-9NA]", x)),
    shape_only = sum(grepl("is_single_patch|is_checkerboard|is_distinct_zones",
      x)),
    independent_obj = sum(grepl("terra::perim|r_(boundary|connectivity|asym)",
      x))
  )
}))
print(tally, row.names = FALSE)
cat("\nTotals:\n")
print(colSums(tally[, -1]))
cat("\nFiles with zero literal expected-solution checks:",
  sum(tally$literal_expect == 0), "of", nrow(tally), "\n")
cat("  ", paste(tally$file[tally$literal_expect == 0], collapse = ", "), "\n")

cat("\n2. Brute-force / enumeration search across all tests:\n")
all_tests <- list.files(td, "\\.R$", full.names = TRUE)
hits <- unlist(lapply(all_tests, function(f) {
  x <- readLines(f)
  i <- grep("brute|exhaust|combn\\(|intToBits|all possible", x)
  if (length(i)) paste0(basename(f), ":", i, ": ", trimws(x[i]))
}))
cat(if (length(hits)) hits else "  none", sep = "\n")

cat("\n3. Shared formula: exposed boundary\n")
show <- function(f, l) cat(sprintf("  %s:%d: %s\n", f, l,
  trimws(readLines(file.path(pkg, f))[l])))
show("tests/testthat/test_add_boundary_penalties_simple.R", 25)
show("R/add_boundary_penalties.R", 488)
show("tests/testthat/test_add_boundary_penalties_simple.R", 29)
show("src/rcpp_apply_boundary_penalties.cpp", 83)
show("src/rcpp_apply_boundary_penalties.cpp", 84)

cat("\n4. Independent R reference implementations (helper_*.R) used in:\n")
u <- unlist(lapply(all_tests, function(f)
  if (any(grepl("r_(boundary|connectivity|asym_connectivity)_given_",
    readLines(f)))) basename(f)))
cat(" ", u[!grepl("^helper", u)], sep = "\n  ")
