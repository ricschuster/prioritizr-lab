suppressMessages({library(prioritizr); library(terra)})
pu <- rast(nrows = 5, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 5, crs = "local"); values(pu) <- 1
f1 <- pu * 0; f1[c(1, 2, 6, 7)] <- 1          # 2x2 block, top-left
f2 <- pu * 0; f2[25] <- 1                     # bottom-right corner
f <- c(f1, f2); names(f) <- c("block", "corner")
p <- problem(pu, f) %>% add_min_set_objective() %>% add_absolute_targets(c(4, 1)) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE) %>%
  add_contiguity_constraints()
s <- solve(p, force = TRUE)
print(matrix(values(s, mat = FALSE), 5, 5, byrow = TRUE))
cl <- patches(classify(s, cbind(0, NA)), directions = 4)
cat("selected:", global(s, "sum", na.rm = TRUE)[[1]], " connected patches:", global(cl, "max", na.rm = TRUE)[[1]], "\n")
