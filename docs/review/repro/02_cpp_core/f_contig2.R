suppressMessages({library(prioritizr); library(terra)})
pu <- rast(nrows = 5, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 5, crs = "local"); values(pu) <- 10
pu[c(1, 2, 3, 6, 11)] <- 1                    # cheap L: top row cells 1-3 and left column cells 6, 11
f1 <- pu * 0; f1[3] <- 1; f2 <- pu * 0; f2[11] <- 1
f <- c(f1, f2); names(f) <- c("a", "b")
p <- problem(pu, f) %>% add_min_set_objective() %>% add_absolute_targets(c(1, 1)) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE) %>% add_contiguity_constraints()
s <- solve(p, force = TRUE)
print(matrix(values(s, mat = FALSE), 5, 5, byrow = TRUE))
cat("solution cost:", global(s * pu, "sum", na.rm = TRUE)[[1]], "  cost of the L (connected):", 5, "\n")
# check the L is feasible as a fixed solution under the compiled constraints
L <- pu * 0; L[c(1, 2, 3, 6, 11)] <- 1
s2 <- tryCatch(solve(p %>% add_locked_in_constraints(L), force = TRUE), error = function(e) conditionMessage(e))
cat("forcing the L:", if (is.character(s2)) s2[1] else "solved", "\n")
cat("free solution:\n"); print(matrix(values(s, mat = FALSE), 5, 5, byrow = TRUE))
if (!is.character(s2)) { cat("L locked in:\n"); print(matrix(values(s2, mat = FALSE), 5, 5, byrow = TRUE));
  cat("cost with L locked in:", global(s2 * pu, "sum", na.rm = TRUE)[[1]], "\n") }
p0 <- problem(pu, f) %>% add_min_set_objective() %>% add_absolute_targets(c(1, 1)) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
cat("is the L connected (rook)?", global(patches(classify(L, cbind(0, NA)), directions = 4), "max", na.rm = TRUE)[[1]] == 1, "\n")
