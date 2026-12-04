suppressMessages({library(prioritizr); library(terra)})
pu <- get_sim_pu_raster(); f <- get_sim_features()[[1:2]]
f[[1]] <- f[[1]] * 0  # first feature has no amount anywhere (problem() only warns)
# targets only on the all-zero feature: absolute 0.05, which no solution can reach
tg <- data.frame(feature = names(f)[1], type = "absolute", sense = ">=", target = 0.05)
p <- suppressWarnings(problem(pu, f)) %>% add_min_penalties_objective(budget = NULL) %>%
  add_manual_targets(tg) %>% add_boundary_penalties(penalty = 1) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
o <- compile(p)
A <- o$A()
cat("rows:", length(o$rhs()), " row ids:", paste(unique(o$row_ids()), collapse = ", "), "\n")
cat("row 1 (spp_target): nonzeros =", sum(A[1, ] != 0), ", coefficient on column 1 =", A[1, 1],
    ", sense", o$sense()[1], ", rhs", o$rhs()[1], "\n")
dm <- which(o$row_ids() == "dum_mp")
cat("dum_mp row", dm, ": nonzeros =", sum(A[dm, ] != 0), ", rhs", o$rhs()[dm], "\n")
s <- tryCatch(suppressWarnings(solve(p, force = TRUE)), error = function(e) conditionMessage(e))
if (is.character(s)) cat("solve:", s, "\n") else {
  v <- values(s, mat = FALSE); v <- v[!is.na(v)]
  cat("solve returned a solution; units selected:", sum(v), "; first planning unit selected:", v[1],
      "; amount of feature 1 held:", eval_feature_representation_summary(p, s)$absolute_held[1], "\n")
}
