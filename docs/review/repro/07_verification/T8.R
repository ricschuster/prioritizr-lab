setwd(file.path(normalizePath("../../../../../prioritizr"), "tests", "testthat"))
rng_base <- c("runif","rnorm","rbinom","rpois","rexp","rgamma","rbeta","rlnorm","rgeom","rnbinom","rmultinom","sample","sample.int")
rng_sim <- c("simulate_data","simulate_species","simulate_cost")
seed_fns <- c("set.seed","with_seed","local_seed","with_preserve_seed","solve_fixed_seed")
calls_in <- function(e) {
  pd <- getParseData(parse(text = deparse(e), keep.source = TRUE))
  pd$text[pd$token == "SYMBOL_FUNCTION_CALL"]
}
files <- list.files(pattern = "^test.*\\.R$")
res <- list(); toplevel_seed <- character()
for (f in files) {
  ex <- parse(f, keep.source = TRUE)
  sr <- attr(ex, "srcref")
  for (k in seq_along(ex)) {
    e <- ex[[k]]
    cs <- calls_in(e)
    is_tt <- is.call(e) && is.name(e[[1]]) && as.character(e[[1]]) == "test_that"
    if (!is_tt) { if (any(cs %in% seed_fns)) toplevel_seed <- c(toplevel_seed, f); next }
    res[[length(res)+1]] <- data.frame(file = f, line = sr[[k]][1],
      base = any(cs %in% rng_base), sim = any(cs %in% rng_sim),
      seed = any(cs %in% seed_fns), shuffle = any(cs == "add_shuffle_portfolio"))
  }
}
d <- do.call(rbind, res)
cat("test_that blocks:", nrow(d), "\n")
cat("top-level seed calls in files:", unique(toplevel_seed), "\n")
for (nm in c("base only", "base or sim")) {
  r <- if (nm == "base only") d$base else d$base | d$sim
  cat(nm, ": draw =", sum(r), " unseeded =", sum(r & !d$seed), "\n")
}
cat("blocks with any seed fn:", sum(d$seed), "\n")
print(d[d$file == "test_eval_ferrier_importance.R", ])
u <- d[(d$base | d$sim) & !d$seed, ]
print(sort(table(u$file), decreasing = TRUE)[1:12])
cat("distinct files:", length(unique(u$file)), "\n")
