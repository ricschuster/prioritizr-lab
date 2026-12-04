suppressMessages({library(prioritizr); library(ape)})
# time rcpp_branch_matrix() (used by branch_matrix() and the phylo objectives)
# on random trees and on caterpillar (maximally unbalanced) trees
set.seed(1)
for (n in c(1000, 2000, 4000)) {
  for (shape in c("random", "caterpillar")) {
    tr <- if (shape == "random") rtree(n) else stree(n, "left")
    t <- system.time(m <- prioritizr:::rcpp_branch_matrix(tr))[["elapsed"]]
    cat(sprintf("%-11s tips %5d edges %5d: %.2fs (nnz %d)\n",
      shape, n, nrow(tr$edge), t, length(m@x)))
  }
}
