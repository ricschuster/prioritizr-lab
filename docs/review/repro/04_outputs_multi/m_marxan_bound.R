# Marxan boundary data conversion
source("env.R")
pu <- data.frame(id = c(10, 20, 30), cost = c(1, 2, 3), status = 0L)
# a) bound data with one shared edge (plus self boundaries)
b1 <- data.frame(id1 = c(10, 10, 20, 30), id2 = c(10, 20, 20, 30),
  boundary = c(3, 1, 3, 4))
spec <- data.frame(id = 1, name = "a", amount = 1)
puvspr <- data.frame(species = 1, pu = c(10, 20), amount = 1)
p <- marxan_problem(pu, spec, puvspr, bound = NULL)
r <- tryCatch(as.matrix(marxan_boundary_data_to_matrix(p, b1)),
  error = function(e) paste("ERROR:", conditionMessage(e)))
cat("a) one shared edge:\n"); print(r)
# b) two shared edges: works
b2 <- rbind(b1, data.frame(id1 = 20, id2 = 30, boundary = 2))
cat("b) two shared edges:\n")
print(as.matrix(marxan_boundary_data_to_matrix(p, b2)))
# c) same data, columns in a different order (names are checked, positions
# are used)
b3 <- b2[, c("boundary", "id1", "id2")]
r <- tryCatch(as.matrix(marxan_boundary_data_to_matrix(p, b3)),
  error = function(e) paste("ERROR:", gsub("\n", " ", conditionMessage(e))))
cat("c) columns boundary, id1, id2:\n"); print(r)
b4 <- b2[, c("id2", "id1", "boundary")]
cat("   columns id2, id1, boundary (symmetric, so harmless):\n")
print(as.matrix(marxan_boundary_data_to_matrix(p, b4)))
# d) marxan_problem with a one-edge bound file
r <- tryCatch({
  p2 <- marxan_problem(pu, spec, puvspr, bound = b1, blm = 1)
  s <- solve(p2 %>% add_highs_solver(verbose = FALSE))
  paste("solved, cost", attr(s, "objective"))
}, error = function(e) paste("ERROR:", gsub("\n", " ", conditionMessage(e))))
cat("d) marxan_problem(bound = one shared edge):", r, "\n")
