# any_nonzero(): absolute 1e-6 tolerance, and per-feature vs whole-object checks
source("env.R")
pu <- get_sim_pu_raster(); f <- get_sim_features()
w <- function(expr) { m <- character(0); withCallingHandlers(expr, warning = function(w) { m <<- c(m, conditionMessage(w)); invokeRestart("muffleWarning") }); if (length(m)) m else "(no warning)" }
cat("a) raster, feature 5 scaled by 1e-7 (max", terra::global(f[[5]] * 1e-7, "max", na.rm = TRUE)[[1]], "):\n")
f2 <- f; f2[[5]] <- f2[[5]] * 1e-7
print(w(problem(pu, f2)))
cat("b) raster, feature 5 set to 0:\n")
f3 <- f; f3[[5]] <- f3[[5]] * 0
print(w(problem(pu, f3)))
# matrix inputs
cost <- terra::values(pu)[, 1]; idx <- which(!is.na(cost)); cost <- cost[idx]
rij <- t(terra::values(f)[idx, ]); rij[is.na(rij)] <- 0
rij0 <- rij; rij0[5, ] <- 0
cat("c) matrix rij, feature 5 all zero:\n")
print(w(problem(cost, data.frame(id = 1:5, name = names(f)), rij_matrix = rij0)))
cat("d) data.frame pu + rij data.frame, feature 5 all zero:\n")
pu_df <- data.frame(id = seq_along(cost), cost = cost)
rij_df <- as.data.frame(as.table(rij0)); names(rij_df) <- c("species", "pu", "amount")
rij_df$species <- as.integer(rij_df$species); rij_df$pu <- as.integer(rij_df$pu)
print(w(problem(pu_df, data.frame(id = 1:5, name = names(f)), rij = rij_df, cost_column = "cost")))
cat("e) data.frame pu with feature columns, feature 5 all zero:\n")
pu_df2 <- cbind(pu_df, as.data.frame(t(rij0)))
names(pu_df2)[3:7] <- names(f)
print(w(problem(pu_df2, names(f), cost_column = "cost")))
cat("f) matrix rij, feature 5 scaled by 1e-7 (others normal):\n")
rij7 <- rij; rij7[5, ] <- rij7[5, ] * 1e-7
print(w(problem(cost, data.frame(id = 1:5, name = names(f)), rij_matrix = rij7)))
