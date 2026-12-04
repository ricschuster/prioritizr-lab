suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()
msg <- function(r) if (inherits(r, "try-error")) paste("ERROR:", strsplit(conditionMessage(attr(r, "condition")), "\n")[[1]][1]) else "ok"
q <- problem(pu, f) %>% add_min_set_objective() %>% add_relative_targets(0.1) %>%
  add_binary_decisions() %>% add_feature_contiguity_constraints() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
o1 <- compile(q)
cat("default compile: compressed", o1$compressed_formulation(), ",", o1$nrow(), "rows,", o1$ncol(), "cols\n")
r <- try(o2 <- compile(q, compressed_formulation = TRUE), silent = TRUE)
cat("compile(compressed_formulation = TRUE):", msg(r), "\n")
if (!inherits(r, "try-error")) {
  cat("  compressed", o2$compressed_formulation(), ",", o2$nrow(), "rows,", o2$ncol(), "cols\n")
  cat("  row ids:", paste(names(table(o2$row_ids())), table(o2$row_ids()), sep = "=", collapse = " "), "\n")
}
