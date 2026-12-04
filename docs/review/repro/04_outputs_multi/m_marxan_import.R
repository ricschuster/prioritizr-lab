# marxan_problem(): spec.dat target columns, puvspr ordering and duplicates
source("env.R")
src <- system.file("extdata/marxan", package = "prioritizr")
d <- file.path(tempdir(), "mx"); dir.create(d, showWarnings = FALSE)
file.copy(file.path(src, "input"), d, recursive = TRUE)
file.copy(file.path(src, "input.dat"), d)
spec <- read.csv(file.path(d, "input/spec.dat"))
puvspr <- read.csv(file.path(d, "input/puvspr.dat"))
digest_rij <- function(m) paste(round(sum(m %*% seq_len(ncol(m))), 4), round(sum(seq_len(nrow(m)) %*% m), 4))
tot <- tapply(puvspr$amount, puvspr$species, sum)
run <- function(label, spec_df, puvspr_df = puvspr) {
  write.csv(spec_df, file.path(d, "input/spec.dat"), row.names = FALSE,
    quote = FALSE)
  write.csv(puvspr_df, file.path(d, "input/puvspr.dat"), row.names = FALSE,
    quote = FALSE)
  r <- tryCatch({
    p <- marxan_problem(file.path(d, "input.dat"))
    tg <- p$feature_targets()
    rij <- p$data$rij_matrix[[1]]
    sprintf("targets of features 1 to 3: %s; rij sum %.3f, nnz %d, rij[1,] hash %s",
      paste(round(tg$value[1:3], 1), collapse = ", "), sum(rij),
      length(rij@x), substr(digest_rij(rij), 1, 12))
  }, error = function(e) paste("ERROR:", gsub("\n", " ", conditionMessage(e))))
  cat(label, "\n   ", r, "\n")
}
# a) the bundled file (prop only)
run("a) bundled spec.dat (prop)", spec)
# b) the Marxan column name for absolute targets is `target`
s_b <- data.frame(id = spec$id, target = round(0.3 * tot[as.character(spec$id)], 3),
  spf = 1, name = spec$name)
run("b) spec.dat with `target` (Marxan convention)", s_b)
# c) both prop and target, as Marxan allows; feature 1 uses target only
s_c <- data.frame(id = spec$id, prop = c(0, rep(0.3, nrow(spec) - 1)),
  target = c(round(0.5 * tot[as.character(spec$id[1])], 3),
    rep(0, nrow(spec) - 1)),
  spf = 1, name = spec$name)
cat("   (feature 1 total", round(tot[as.character(spec$id[1])], 1),
  "; Marxan reads its target column as", s_c$target[1], ")\n")
run("c) spec.dat with prop and target", s_c)
# d) puvspr rows in random order (Marxan requires sorting by pu; prioritizr
# should not care)
set.seed(1)
run("d) puvspr shuffled", spec, puvspr[sample(nrow(puvspr)), ])
# e) puvspr with a duplicated (species, pu) row
run("e) puvspr with first row duplicated", spec, rbind(puvspr[1, ], puvspr))
