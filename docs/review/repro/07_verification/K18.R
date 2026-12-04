suppressPackageStartupMessages({library(prioritizr); library(Matrix)})
stopifnot(packageVersion("prioritizr") == "9.0.1.2")
set.seed(500)
# ---- item 7: integer target columns in add_absolute_targets
pu <- data.frame(id = 1:4, cost = c(1, 2, 3, 4))
spp <- data.frame(id = 1:2, name = c("a", "b"),
  tint = c(1L, 2L), tdbl = c(1, 2), trel = c(0.1, 0.2))
rij <- data.frame(pu = rep(1:4, 2), species = rep(1:2, each = 4), amount = 1)
p <- problem(pu, spp, cost_column = "cost", rij = rij)
cat("class tint:", class(spp$tint), "\n")
r1 <- tryCatch({q <- add_absolute_targets(p, "tint"); q$feature_targets()}, error = function(e) conditionMessage(e))
print(r1)
r2 <- tryCatch({q <- add_relative_targets(p, "trel"); "ok"}, error = function(e) conditionMessage(e))
print(r2)
spp$rint <- c(0L, 1L)
p2 <- problem(pu, spp, cost_column = "cost", rij = rij)
r3 <- tryCatch({q <- add_relative_targets(p2, "rint"); "ok"}, error = function(e) conditionMessage(e))
print(r3)
# ---- item 8: rounding boundary data
b <- Matrix::sparseMatrix(i = c(1,2,2,3,3,4,1,2,3,4), j = c(2,1,3,2,4,3,1,2,3,4),
  x = c(4e-7, 4e-7, 1, 1, 0.5, 0.5, 1, 2, 2, 1), dims = c(4,4))
b <- as(b, "dsCMatrix"); b <- as(b, "dgCMatrix")
q <- p %>% add_min_set_objective() %>% add_absolute_targets(c(1, 1)) %>%
  add_binary_decisions() %>% add_boundary_penalties(penalty = 1, data = b)
stored <- q$penalties[[1]]$get_data("data")
cat("stored [1,2] after rounding:", stored[1, 2], " original:", b[1, 2], "\n")
o <- compile(q)
cat("compiled ncol:", o$ncol(), " obj:", paste(round(o$obj(), 8), collapse = " "), "\n")
b0 <- b; b0[1,2] <- 0; b0[2,1] <- 0
o0 <- compile(p %>% add_min_set_objective() %>% add_absolute_targets(c(1, 1)) %>%
  add_binary_decisions() %>% add_boundary_penalties(penalty = 1, data = drop0(b0)))
cat("compiled ncol with edge set to 0:", o0$ncol(), "\n")
cat("identical obj:", identical(o$obj(), o0$obj()), " identical A:", identical(o$A(), o0$A()), "\n")
# scaled realistic case: edges 1e-3 .. 1000 units scaled by max
# ---- lead: spec_interp_absolute_targets cap NA
print(args(spec_interp_absolute_targets))
