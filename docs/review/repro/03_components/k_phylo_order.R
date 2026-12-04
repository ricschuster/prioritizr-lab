# max phylo div/end objectives: tree tips in a different order to the features
source("env.R")
suppressMessages(library(ape))
# 3 planning units, each holds exactly one feature; equal costs; budget = 1 unit
pu <- data.frame(id = 1:3, cost = 1, a = c(1, 0, 0), b = c(0, 1, 0), c = c(0, 0, 1))
tr <- read.tree(text = "((b:1,c:1):1,a:10);")
cat("tip order:", tr$tip.label, "\n")
# brute force: phylogenetic diversity of each single-unit selection
pd <- function(sel_feats) {
  bm <- as.matrix(prioritizr:::branch_matrix(tr))
  rownames(bm) <- tr$tip.label
  sum(tr$edge.length[colSums(bm[sel_feats, , drop = FALSE]) > 0])
}
cat("PD if unit 1 (a) selected:", pd("a"), " unit 2 (b):", pd("b"), " unit 3 (c):", pd("c"), "\n")
for (obj in c("div", "end")) {
  p <- problem(pu, c("a", "b", "c"), cost_column = "cost")
  p <- if (obj == "div") add_max_phylo_div_objective(p, budget = 1, tree = tr) else
    add_max_phylo_end_objective(p, budget = 1, tree = tr)
  p <- p %>% add_absolute_targets(1) %>% add_binary_decisions() %>%
    add_highs_solver(gap = 0, verbose = FALSE)
  s <- solve(p)
  cat(obj, ": selected unit", which(s$solution_1 == 1), " objective", attr(s, "objective"), "\n")
}
# control: same tree with tips listed in feature order
tr2 <- read.tree(text = "(a:10,(b:1,c:1):1);")
cat("control tip order:", tr2$tip.label, "\n")
p <- problem(pu, c("a", "b", "c"), cost_column = "cost") %>%
  add_max_phylo_div_objective(budget = 1, tree = tr2) %>% add_absolute_targets(1) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
s <- solve(p); cat("div (control): selected unit", which(s$solution_1 == 1), " objective", attr(s, "objective"), "\n")
# a 2-cycle (swap) is its own inverse, so it is not affected
tr3 <- read.tree(text = "(b:1,(a:10,c:1):1);")
cat("swap tip order:", tr3$tip.label, "\n")
p <- problem(pu, c("a", "b", "c"), cost_column = "cost") %>%
  add_max_phylo_div_objective(budget = 1, tree = tr3) %>% add_absolute_targets(1) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
s <- solve(p); cat("div (swap a,b): selected unit", which(s$solution_1 == 1), " objective", attr(s, "objective"), "\n")
