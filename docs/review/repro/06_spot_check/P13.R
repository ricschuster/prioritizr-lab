# P13 spot check: a single feature_units string with zones() inputs.
# In problem() for data.frame/sf x with ZonesCharacter features
# (R/problem.R:651 and :1180 at e128ed9f), a single string is recycled with
# rep(feature_units, length(features)). length() of a zones object is the
# number of zones, but the following check needs number_of_features().
# Shows: 3 features x 2 zones -> error; 2 features x 2 zones -> works
# (lengths happen to match); a full-length vector works.
suppressPackageStartupMessages({library(prioritizr); library(sf)})
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")

pu_df <- data.frame(
  id = 1:4, cost_1 = c(1, 2, 3, 4), cost_2 = c(2, 2, 2, 2),
  a_1 = c(1, 0, 1, 0), b_1 = c(0, 1, 1, 0), c_1 = c(1, 1, 0, 0),
  a_2 = c(0, 1, 0, 1), b_2 = c(1, 0, 0, 1), c_2 = c(0, 0, 1, 1)
)
z3 <- zones(z1 = c("a_1", "b_1", "c_1"), z2 = c("a_2", "b_2", "c_2"),
            feature_names = c("a", "b", "c"))
cat("length(z3) =", length(z3), "; number_of_features(z3) =",
    number_of_features(z3), "; number_of_zones(z3) =", number_of_zones(z3), "\n")

try_it <- function(label, expr) {
  r <- tryCatch({ p <- expr; paste("OK, feature units:",
    paste(p$feature_units(), collapse = ", ")) },
    error = function(e) paste("ERROR:", conditionMessage(e)))
  cat("\n[", label, "]\n", r, "\n", sep = "")
}

## data.frame, 3 features, 2 zones, single string
try_it("data.frame, 3 feat x 2 zones, feature_units = 'ha'",
  problem(pu_df, z3, c("cost_1", "cost_2"), feature_units = "ha"))
## same, full-length vector
try_it("data.frame, 3 feat x 2 zones, feature_units = rep('ha', 3)",
  problem(pu_df, z3, c("cost_1", "cost_2"), feature_units = rep("ha", 3)))
## data.frame with no zones: single string fine
try_it("data.frame, 3 feat no zones, feature_units = 'ha'",
  problem(pu_df, c("a_1", "b_1", "c_1"), "cost_1", feature_units = "ha"))
## 2 features x 2 zones: lengths coincide, so it works
z2 <- zones(z1 = c("a_1", "b_1"), z2 = c("a_2", "b_2"),
            feature_names = c("a", "b"))
try_it("data.frame, 2 feat x 2 zones, feature_units = 'ha'",
  problem(pu_df, z2, c("cost_1", "cost_2"), feature_units = "ha"))

## sf, 3 features, 2 zones, single string
pu_sf <- st_sf(pu_df, geometry = st_sfc(lapply(0:3, function(i)
  st_polygon(list(rbind(c(i, 0), c(i + 1, 0), c(i + 1, 1), c(i, 1), c(i, 0)))))))
try_it("sf, 3 feat x 2 zones, feature_units = 'ha'",
  problem(pu_sf, z3, c("cost_1", "cost_2"), feature_units = "ha"))
try_it("sf, 3 feat x 2 zones, feature_units = rep('ha', 3)",
  problem(pu_sf, z3, c("cost_1", "cost_2"), feature_units = rep("ha", 3)))
