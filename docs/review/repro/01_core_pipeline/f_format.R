suppressMessages({library(prioritizr); library(sf)})
# (a) planning units that already have a solution_1 column
pu <- get_sim_pu_polygons(); f <- get_sim_features()
p <- problem(pu, f, cost_column = "cost") %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
s <- solve(p)
cat("(a) first solve ok, columns:", paste(setdiff(names(s), "geometry"), collapse = ", "), "\n")
p2 <- problem(s, f, cost_column = "cost") %>% add_min_set_objective() %>%
  add_relative_targets(0.2) %>% add_binary_decisions() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
r <- try(solve(p2), silent = TRUE)
cat("(a) re-solve on the output:", if (inherits(r, "try-error")) gsub("\n", " ", conditionMessage(attr(r, "condition"))) else "ok", "\n")
# (b) numeric planning units with a missing cost, then an importance score
set.seed(1)
cost <- c(1, NA, 3, 2, 5, 4)
feats <- data.frame(id = 1:2, name = c("a", "b"))
rij <- matrix(c(1, 1, 0, 1, 0, 1,
                0, 1, 1, 0, 1, 1), nrow = 2, byrow = TRUE)
q <- problem(cost, feats, rij_matrix = rij) %>% add_min_set_objective() %>%
  add_absolute_targets(c(1, 1)) %>% add_binary_decisions() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
sq <- solve(q)
cat("(b) solution:", sq, "\n")
for (fn in c("eval_replacement_importance", "eval_rare_richness_importance")) {
  r <- try(get(fn)(q, sq), silent = TRUE)
  if (inherits(r, "try-error")) cat("(b)", fn, "error:", conditionMessage(attr(r, "condition")), "\n")
  else cat("(b)", fn, ": length", length(r), " values", format(round(c(r), 3)), "\n")
}
r <- eval_rank_importance(q, sq, n = 2)
cat("(b) eval_rank_importance: length", length(r), " values", format(round(c(r), 3)), "\n")
