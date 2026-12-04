# eval_*_summary() functions against independent calculations
source("env.R")
set.seed(4)
ok <- function(label, a, b) cat(sprintf("%-60s %s (max diff %.2g)\n", label,
  ifelse(isTRUE(all.equal(unname(a), unname(b), tolerance = 1e-8)), "OK", "DIFF"),
  max(abs(unname(a) - unname(b)))))
## single zone, raster, NA cost cells, binary and proportion
pu <- get_sim_pu_raster(); pu[c(3, 17)] <- NA
f <- get_sim_features()
for (dec in c("binary", "proportion")) {
  p <- problem(pu, f) %>% add_min_set_objective() %>%
    add_relative_targets(0.15) %>% add_boundary_penalties(0.01) %>%
    (if (dec == "binary") add_binary_decisions else add_proportion_decisions) %>%
    add_highs_solver(gap = 0, verbose = FALSE)
  s <- solve(p)
  v <- terra::values(s)[, 1]; cv <- terra::values(pu)[, 1]
  fv <- terra::values(f)
  ok(paste(dec, "cost"), eval_cost_summary(p, s)$cost, sum(cv * v, na.rm = TRUE))
  ok(paste(dec, "n"), eval_n_summary(p, s)$n, sum(v, na.rm = TRUE))
  fr <- eval_feature_representation_summary(p, s)
  ok(paste(dec, "feature held (amount over all cells, NA as 0)"),
    fr$absolute_held, colSums(fv * ifelse(is.na(v), 0, v), na.rm = TRUE))
  ok(paste(dec, "feature total (includes NA-cost cells)"),
    fr$total_amount, colSums(fv, na.rm = TRUE))
  # boundary by walking the four sides of each selected square cell:
  # side to a selected unit 0, to an unselected unit 1, to the edge of the
  # grid or a non planning unit cell edge_factor (0.5)
  bl <- terra::res(pu)[1]
  m <- matrix(ifelse(is.na(v), 0, v), nrow = nrow(pu), byrow = TRUE)
  ispu <- matrix(!is.na(cv), nrow = nrow(pu), byrow = TRUE)
  bnd <- 0
  for (r in seq_len(nrow(m))) for (cc in seq_len(ncol(m))) {
    if (m[r, cc] == 0) next
    for (d in list(c(-1, 0), c(1, 0), c(0, -1), c(0, 1))) {
      rr <- r + d[1]; c2 <- cc + d[2]
      if (rr < 1 || rr > nrow(m) || c2 < 1 || c2 > ncol(m) || !ispu[rr, c2]) {
        bnd <- bnd + 0.5 * bl * m[r, cc]
      } else {
        bnd <- bnd + bl * m[r, cc] * (1 - m[rr, c2])
      }
    }
  }
  inner <- NA
  ok(paste(dec, "boundary (walk of cell sides); DIFF here is M2"),
    eval_boundary_summary(p, s)$boundary, bnd)
  p_np <- problem(pu, f) %>% add_min_set_objective() %>%
    add_relative_targets(0.15) %>% add_binary_decisions()
  ok(paste(dec, "boundary, same solution, problem without penalties"),
    eval_boundary_summary(p_np, s)$boundary, bnd)
  obj <- eval_objective_summary(p, s)$value
  ok(paste(dec, "eval_objective_summary vs solver objective"),
    obj, attr(s, "objective"))
  # the penalty uses the boundary matrix rescaled to a maximum of 1
  # (documented), here a cell perimeter of 0.4 becomes 1
  ok(paste(dec, "objective = cost + 0.01 * boundary / 0.4"), obj,
    sum(cv * v, na.rm = TRUE) + 0.01 * bnd / 0.4)
}
## connectivity: symmetric random matrix
p <- problem(get_sim_pu_raster(), f) %>% add_min_set_objective() %>%
  add_relative_targets(0.1) %>% add_binary_decisions() %>%
  add_highs_solver(gap = 0, verbose = FALSE)
s <- solve(p); v <- terra::values(s)[, 1]; v[is.na(v)] <- 0
n <- length(v)
cm <- matrix(0, n, n); idx <- sample(n * n, 400); cm[idx] <- runif(400)
cm <- cm + t(cm); diag(cm) <- 0
ok("connectivity sum_ij c_ij x_i x_j", eval_connectivity_summary(p, s,
  data = cm)$connectivity, sum(cm * outer(v, v)))
am <- matrix(0, n, n); am[sample(n * n, 400)] <- runif(400); diag(am) <- 0
ok("asym connectivity sum_ij a_ij x_i (1 - x_j) (docs text); see M13",
  eval_asym_connectivity_summary(p, s, data = am)$asym_connectivity,
  sum(am * outer(v, 1 - v)))
ok("asym connectivity sum_ij a_ij x_i x_j (what the C++ computes)",
  eval_asym_connectivity_summary(p, s, data = am)$asym_connectivity,
  sum(am * outer(v, v)))
## multi zone, sf, NA cost in one zone
pz <- get_sim_zones_pu_polygons()[1:30, ]
pz$cost_2[c(2, 5)] <- NA
fz <- get_sim_zones_features()
pzp <- problem(pz, fz, cost_column = c("cost_1", "cost_2", "cost_3")) %>%
  add_min_set_objective() %>%
  add_relative_targets(matrix(0.05, nrow = 5, ncol = 3)) %>%
  add_binary_decisions() %>% add_highs_solver(gap = 0, verbose = FALSE)
sz <- solve(pzp)
options(cli.progress_show_after = Inf)
S <- as.matrix(sf::st_drop_geometry(sz)[, paste0("solution_1_zone_", 1:3)])
C <- as.matrix(sf::st_drop_geometry(pz)[, c("cost_1", "cost_2", "cost_3")])
cs <- eval_cost_summary(pzp, sz[, paste0("solution_1_zone_", 1:3)])
ok("zones cost (overall, per zone)", cs$cost,
  c(sum(C * S, na.rm = TRUE), colSums(C * S, na.rm = TRUE)))
ok("zones n", eval_n_summary(pzp, sz[, paste0("solution_1_zone_", 1:3)])$n,
  c(sum(S, na.rm = TRUE), colSums(S, na.rm = TRUE)))
rij <- lapply(1:3, function(z) exactextractr::exact_extract(fz[[z]], pz, "sum", progress = FALSE))
held <- sapply(1:3, function(z) colSums(rij[[z]] * ifelse(is.na(S[, z]), 0, S[, z])))
fr <- eval_feature_representation_summary(pzp, sz[, paste0("solution_1_zone_", 1:3)])
ok("zones feature held (overall then per zone)", fr$absolute_held,
  c(rowSums(held), c(held)))
ok("zones objective", eval_objective_summary(pzp,
  sz[, paste0("solution_1_zone_", 1:3)])$value, attr(sz, "objective"))
tc <- eval_target_coverage_summary(pzp, sz[, paste0("solution_1_zone_", 1:3)])
cat("zones target coverage: all met =", all(tc$met), "\n")
