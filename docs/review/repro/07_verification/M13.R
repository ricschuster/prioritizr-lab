suppressPackageStartupMessages({library(prioritizr); library(Matrix)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(1)
## --- 1. eval_asym_connectivity_summary ---
pu <- data.frame(id = 1:4, cost = 1, spp = 1)
p <- problem(pu, features = data.frame(id = 1, name = "spp"), cost_column = "cost",
             rij = data.frame(pu = 1:4, species = 1, amount = 1))
cm <- matrix(0, 4, 4)
cm[1,2] <- 10   # selected -> selected
cm[1,3] <- 100  # selected -> not selected
cm[3,1] <- 1000 # not selected -> selected
cm[1,1] <- 5    # diagonal
sol <- data.frame(solution_1 = c(1, 1, 0, 0))
x <- sol$solution_1
v <- eval_asym_connectivity_summary(p, sol, data = cm)$asym_connectivity
cat("1. eval_asym_connectivity_summary =", v, "\n")
cat("   both selected (offdiag) =", sum(cm * outer(x, x)) - sum(diag(cm) * x),
    "; diag*x =", sum(diag(cm) * x), "\n")
cat("   doc reading: i sel, j not =", sum(cm * outer(x, 1 - x)),
    "; one sel other not (either dir) =", sum(cm * (outer(x, 1 - x) + outer(1 - x, x))), "\n")
cat("   penalty formula sum X_i D_ij - X_i X_j D_ij =",
    sum(x * rowSums(cm)) - sum(cm * outer(x, x)), "\n")
## --- 3. eval_rare_richness_importance with NA cost PUs ---
pu3 <- data.frame(id = 1:4, cost = c(1, 1, 1, NA), spp = c(1, 2, 0, 10))
p3 <- problem(pu3, "spp", cost_column = "cost") %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions()
s3 <- data.frame(solution_1 = c(1, 1, 0, NA))
r3 <- eval_rare_richness_importance(p3, s3, rescale = FALSE)
cat("3. feature_abundances_in_total_units =", p3$feature_abundances_in_total_units(),
    "; sum over non-NA PUs =", sum(p3$data$rij_matrix[[1]]),
    "; max in rij (non-NA PUs) =", max(p3$data$rij_matrix[[1]]), "\n")
cat("   rwr from code =", r3$rwr, "\n")
cat("   doc (I = non-NA PUs): ", c(1, 2) / 2 / 3, "\n")
cat("   doc (I = all PUs):    ", c(1, 2) / 10 / 13, "\n")
## raster case
r <- terra::rast(matrix(c(1, 1, 1, NA), 2)); f <- terra::rast(matrix(c(1, 2, 0, 10), 2))
p3r <- problem(r, f)
cat("   raster: total units =", p3r$feature_abundances_in_total_units(),
    "; rij sum =", sum(p3r$data$rij_matrix[[1]]), "\n")
## --- 2. ref_points <= 0 accepted? ---
cr <- get_sim_pu_raster(); fs <- get_sim_features()
b <- terra::global(cr, "sum", na.rm = TRUE)[[1]] * 0.3
p1 <- problem(cr, fs[[1:3]]) %>% add_min_shortfall_objective(b) %>%
  add_relative_targets(0.4) %>% add_binary_decisions()
p2 <- problem(cr, fs[[4:5]]) %>% add_min_shortfall_objective(b) %>%
  add_relative_targets(0.45) %>% add_binary_decisions()
for (rp in list(c(0, 0), c(-5, -5))) {
  res <- tryCatch({
    mp <- multi_problem(a = p1, b = p2) %>% add_ref_point_approach(ref_points = rp, weights = c(1, 1)) %>%
      add_highs_solver(verbose = FALSE)
    s <- solve(mp); paste("accepted; objectives =", paste(round(attr(s, "objective"), 4), collapse = ","))
  }, error = function(e) paste("error:", conditionMessage(e)))
  cat("2. ref_points =", rp, "->", res, "\n")
}
mp <- multi_problem(a = p1, b = p2) %>% add_ref_point_approach() %>% add_highs_solver(verbose = FALSE)
s <- solve(mp)
cat("   default run objectives =", round(attr(s, "objective"), 4), "\n")
