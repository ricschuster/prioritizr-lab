# K1 spot check: phylogenetic objectives and tree tip order.
#
# Shows: add_max_phylo_div_objective() and add_max_phylo_end_objective()
# reorder the branch matrix with bm[match(tip.label, feature_names), ],
# which is the inverse of the permutation needed. When tips are a cyclic
# (non self-inverse) permutation of the feature order, features get the
# wrong tips' branches and the solver picks the wrong planning unit.
#
# Setup: 3 planning units (cost 1), each holding 1 unit of one feature
# (pu i holds layer.i), absolute target 1, budget 1. Tree
# ((layer.2:1,layer.3:1):1,layer.1:10); so layer.1 sits on a branch of
# length 10 and the optimal pick is pu 1 (PD 10 vs 2 for the others).
# The same tree written with tips in feature order is the control.
#
# Run: R_LIBS=<lib with prioritizr e128ed9f> Rscript K1.R
suppressPackageStartupMessages({library(prioritizr); library(ape)})
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")

pu <- data.frame(id = 1:3, cost = 1)
feat <- data.frame(id = 1:3, name = paste0("layer.", 1:3))
rij <- data.frame(pu = 1:3, species = 1:3, amount = 1)

tr_cyc <- read.tree(text = "((layer.2:1,layer.3:1):1,layer.1:10);")
tr_ord <- read.tree(text = "(layer.1:10,(layer.2:1,layer.3:1):1);")
# confirm both trees are the same tree, only tip order differs
cat("cyclic tip order :", tr_cyc$tip.label, "\n")
cat("feature tip order:", tr_ord$tip.label, "\n")
cat("same tree (all.equal, ignoring order):",
    isTRUE(all.equal(tr_cyc, tr_ord, use.tip.label = TRUE)), "\n\n")

run <- function(fun, tree) {
  p <- problem(pu, feat, rij, cost_column = "cost") %>%
    fun(budget = 1, tree = tree) %>%
    add_absolute_targets(1) %>%
    add_binary_decisions() %>%
    add_highs_solver(verbose = FALSE)
  s <- solve(p)
  which(s$solution_1 == 1)
}

for (nm in c("add_max_phylo_div_objective", "add_max_phylo_end_objective")) {
  f <- get(nm)
  cat(nm, "\n")
  cat("  selected pu, tips in feature order:", run(f, tr_ord), "(expected 1)\n")
  cat("  selected pu, tips cyclic order    :", run(f, tr_cyc), "\n")
}

# direct look at the reordering: which tip's branches does each feature get?
bm <- prioritizr:::branch_matrix(tr_cyc)
pos <- match(tr_cyc$tip.label, feat$name)
used <- tr_cyc$tip.label[pos]
cat("\nrow k of reordered matrix (meant for feature k) is tip:\n")
print(data.frame(feature = feat$name, tip_used = used,
                 correct_index = match(feat$name, tr_cyc$tip.label)))
