# 03 Problem components review

Area 3 of `docs/design/01_code_review_plan.md`. Target: prioritizr `main` at
commit `e128ed9f`. All `file:line` references are at that commit.

Wording: no finding is called a bug until a prioritizr maintainer agrees.
"Suspected bug" means the behaviour looks wrong to us against the
documentation or the formulation; "reproduced" means the behaviour was
shown by running code, not that it is wrong. See
`docs/decisions/0002-no-bug-label-without-maintainer.md`.

Environment: R 4.6.1 on WSL2 (Ubuntu), 16 cores, 15 GB RAM. Clean install
of `e128ed9f`. highs 1.14.0.2 for every solve; terra 1.9.50, sf 1.1.3,
exactextractr 0.10.1, Matrix 1.7.6, ape 5.8.1, igraph 2.3.3.

Reproduction scripts are in `repro/03_components/` (index in its README).
Unless a script says otherwise they use the highs solver with `gap = 0`.

Status: first pass complete as of 2026-12-04. The area is large; see "Not
finished" and "Coverage" at the end for what was not read.

Related findings from other areas are cited by ID and not repeated: C6 (cost
constraints dropped when costs sum to zero or less), C7 (knapsack boundary
penalty validation sits inside `if (!is.null(data))`), C8 (`clamp = TRUE`
and locked-in units), C9 (contiguity arc orientation), C10 (non-`>=`
targets reach budget-limited objectives; nothing on the R side restricts
`sense`), C11 (asymmetric connectivity diagonal), C13 (min penalties dummy
row), P7 (highs drops coefficients below 1e-6), P13 (`feature_units` with
`zones()`), T1 (`add_loglinear_targets()` stub), T3 (test oracles share
formulas with the code).

## Findings

### K1. Phylogenetic objectives appear to match each feature to another tip unless the tree lists tips in feature order

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced
- **Where**: `R/add_max_phylo_div_objective.R:262`, `:265`;
  `R/add_max_phylo_end_objective.R:266`, `:268`, `:298`, `:300`

Both objectives reorder the branch matrix with

```r
pos <- match(tr$tip.label, y$feature_names())
bm <- branch_matrix(tr)[pos, , drop = FALSE]
```

`rcpp_branch_matrix()` returns one row per tip in `tip.label` order, and
the C++ objective reads row `i` as feature `i`. Row `i` of the result
should therefore be the tip named `feature_names()[i]`, that is
`match(y$feature_names(), tr$tip.label)`. `match(tip.label,
feature_names)` is the inverse permutation. The two agree only when the
permutation is its own inverse: tips already in feature order, or a single
swap. Any other order (a 3-cycle is enough) silently gives each feature
another species' branches. Trees read from Newick files are rarely in the
same order as the feature layers, so this is the common case, not a corner
case. The R checks (`:226-227`) only make sure the tip labels and feature
names are the same set.

**Reproduction** (`k_phylo_order.R`): three planning units, each holding
one of features `a`, `b`, `c`, equal costs, budget of one unit, absolute
targets of 1. Tree `((b:1,c:1):1,a:10);` (tips `b c a`). Brute force:
selecting `a` gives phylogenetic diversity 10, `b` or `c` give 2.

| tree | objective | unit selected | reported objective | true PD of that unit |
| --- | --- | --- | --- | --- |
| tips `b c a` | div | 2 (`b`) | 10 | 2 |
| tips `b c a` | end | 2 (`b`) | 20 | (wrong unit) |
| tips `a b c` (control) | div | 1 (`a`) | 10 | 10 |
| tips `b a c` (a swap) | div | 1 (`a`) | 11 | 11 |

The reported objective is the value of the right answer, so nothing in the
output looks wrong. Every test builds trees whose tips are in feature order
(`tests/testthat/test_add_max_phylo_div_objective.R:84`, `:360` and so on),
which is why this passed (a T3 case).

**Fix direction**: `pos <- match(y$feature_names(), tr$tip.label)` in the
three places. Add a test with a tree whose tips are a 3-cycle of the
feature order and a brute-force check.

### K2. A zero penalty in one zone switches off linear and cost penalties in every zone

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced (compiled objective)
- **Where**: `R/add_linear_penalties.R:410`; `R/add_cost_penalties.R:178`

Both penalties apply only `if (min(abs(p)) > 1e-50)`. With multiple zones
`p` has one value per zone, so a 0 for any zone (a natural way to say "no
penalty in this zone") skips the penalty for all zones. The C++
(`src/rcpp_apply_linear_penalties.cpp`) handles a zero entry fine; the
guard was presumably meant as `max(abs(p))` or `any(abs(p) > 1e-50)`.

**Reproduction** (`k_penalty_zero_zone.R`): `get_sim_zones_pu_raster()`,
three zones, linear penalty data of 1 for every unit and zone. Mean change
of the compiled objective coefficients per zone:

| call | zone 1 | zone 2 | zone 3 |
| --- | --- | --- | --- |
| `add_linear_penalties(c(5, 5, 5), d)` | 5 | 5 | 5 |
| `add_linear_penalties(c(0, 5, 5), d)` | 0 | 0 | 0 |
| `add_linear_penalties(c(1e-12, 5, 5), d)` | 0 | 5 | 5 |
| `add_cost_penalties(c(2, 2, 2))` | 410.1 | 402.3 | 431.2 |
| `add_cost_penalties(c(0, 2, 2))` | 0 | 0 | 0 |

No message is given. `add_boundary_penalties()` (`:493`) has a scalar
penalty, so it is not affected.

**Fix direction**: `if (any(abs(p) > 1e-50))`. Add a zones test with one
zero penalty.

### K3. Manual locked and bounded constraints accept status values outside the decision bounds

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced
- **Where**: `R/add_manual_locked_constraints.R:213-215`,
  `:302-304`; `R/add_manual_bounded_constraints.R:213-221`;
  `src/rcpp_apply_locked_constraints.cpp:13-24`

`status` (and `lower`, `upper`) only have to be finite numbers. The C++
writes them straight into the variable bounds, overwriting the bounds set
by the decision type. So a status of 2 or -1 becomes a variable fixed at 2
or -1, whatever the decisions are, and duplicate rows for the same unit are
resolved silently by the last one.

**Reproduction** (`k_locked.R`): sim data, min set, relative targets 0.1,
highs.

| decisions | constraint on cell 1 | result |
| --- | --- | --- |
| binary | `status = 2` | solved, cell 1 has value 2 in the solution |
| proportion | `status = -1` | solved, cell 1 has value -1 |
| binary | `status = 0.5` | "Can't find a solution!" with the generic infeasibility hint |
| binary | rows `(1, 1)` then `(1, 0)` | solved with cell 1 = 0, no message |
| semicontinuous(0.5) | `add_locked_in_constraints(1)` | presolve check says the unit is "both locked in and locked out" |

A value of 2 counts the unit's cost and features twice, so targets can be
met by "selecting" one unit twice. The last row shows a related wording
problem: lb 1 above ub 0.5 is reported as a locked in/out clash.

**Fix direction**: check `status`, `lower` and `upper` against `[0, 1]`
(or `[0, upper_limit]`) at compile time, when the decision type is known;
reject non-integer status with binary decisions; reject duplicated
`pu`/`zone` pairs. For locked-in units with semicontinuous decisions,
decide whether "locked in" should mean `upper_limit` rather than 1.

### K4. `adjacency_matrix()` on a multi-layer raster drops planning units that are `NA` in any layer

- **Severity**: suspected bug (unexpected constraints; can make feasible problems
  infeasible)
- **Status**: reproduced
- **Where**: `R/adjacency_matrix.R:95-102` (`:97`); used by default in
  `R/add_contiguity_constraints.R:309`,
  `R/add_feature_contiguity_constraints.R:400`,
  `R/add_neighbor_constraints.R:387`, `R/add_neighbor_penalties.R:315`,
  `R/add_separation_constraints.R:290`

For several layers the cells kept are `min(is.finite(x))`, that is cells
finite in every layer. In a multi-zone raster problem a planning unit is a
cell with a non-`NA` cost in at least one zone (`boundary_matrix()` and
`proximity_matrix()` use that rule, via `terra::allNA()`). The comment at
`:98-99` describes the second rule too. So a cell that is `NA` in one zone
(a common way to forbid one action somewhere) gets no neighbours at all,
in every zone.

**Reproduction** (`k_adjacency_zones.R`): a 1 x 5 raster with two zones,
cell 3 `NA` in zone 2 only. All five cells are planning units.
`adjacency_matrix()` gives cell 3 no neighbours. A min set problem whose
feature sits in cells 1 and 5, with contiguity required in zone 1 only
(`zones = diag(c(1, 0))`):

| adjacency used | result |
| --- | --- |
| default (`adjacency_matrix(cost)`) | infeasible |
| `adjacency_matrix(cost[[1]])` passed as `data` | cells 1 to 5 in zone 1, cost 5 |

For neighbour constraints and penalties the same cell silently has no
neighbours, so its constraint or penalty is wrong rather than infeasible.

**Fix direction**: use `terra::allNA()` as the other matrix builders do.
Add a zones test where one zone has an `NA` cell that the other does not.

### K5. Raster `boundary_matrix()` swaps horizontal and vertical edge lengths for non-square cells

- **Severity**: suspected bug (unexpected result, no warning for non-square cells)
- **Status**: reproduced
- **Where**: `R/boundary_matrix.R:109-129` (`:113-119`)

The `lr` direction matrix finds left and right neighbours, which share a
vertical edge of length `yres`; `ud` finds neighbours above and below,
which share an edge of length `xres`. For terra >= 1.8-10 the code assigns
`xres` to `lr` and `yres` to `ud`, the other way round (the older branch
had them right). `terra::adjacent()` with these matrices was checked
directly in terra 1.9.50: `lr` returns cells 4 and 6 for cell 5 of a 3 x 3
grid.

**Reproduction** (`k_boundary.R`): a 2 x 2 grid with cells 1 wide and 10
tall, compared with `boundary_matrix()` of the same cells as polygons.

| version | cell 1 to cell 2 (side by side) | cell 1 to cell 3 (above/below) |
| --- | --- | --- |
| raster | 1 | 10 |
| polygons (`sf`) | 10 | 1 |

Square cells are unaffected, which covers the bundled data and the tests.
Unprojected (degree) rasters often have non-square cells, so boundary
penalties, `connectivity_matrix()` on rasters and anything else built on
the raster boundary matrix are wrong there.

**Fix direction**: `lr` gets `yres` and `ud` gets `xres`. Check which terra
version, if any, really needs the other branch; if none, drop the version
switch. Add a test with non-square cells against the `sf` version.

### K6. Raster `boundary_matrix()` fails on single-row or single-column rasters

- **Severity**: suspected bug (error)
- **Status**: reproduced
- **Where**: `R/boundary_matrix.R:120-129`

When one direction has no neighbour pairs, `terra::adjacent()` returns a
0-row matrix and `data.frame(<0-row matrix>, boundary = <scalar>)` fails:
"arguments imply differing number of rows: 0, 1". A single-row or
single-column raster (a transect, a river reach) or a single cell cannot
use boundary penalties or `connectivity_matrix()`.

**Reproduction** (`k_adjacency_zones.R` part b): `boundary_matrix()` of a
1 x 5 and of a 3 x 1 raster.

**Fix direction**: build the data frames with `boundary = rep(res,
nrow(pairs))`.

### K7. Contiguity constraints force at least one selected unit in every constrained zone

- **Severity**: suspected bug or intended behaviour (ask Jeff which)
- **Status**: reproduced
- **Where**: `src/rcpp_apply_contiguity_constraints.cpp:182-203`
  (`:201`); `src/rcpp_apply_feature_contiguity_constraints.cpp:244`

The connectivity row is `sum(arcs) - sum(x) = -1` for each zone cluster,
so with nothing selected it reads `0 = -1`. Every cluster in `zones`
(with the default `diag()`, every zone) must therefore hold at least one
selected unit. The docs only say selected units must form one contiguous
unit. This is the C++ formulation, so it is related to C9 but separate:
C9 is about which connected sets are allowed, this is about the empty set.

**Reproduction** (`k_contiguity_empty.R`, `k_adjacency_zones.R` parts e
and f): max cover with a budget of 5 and every unit costing 10 selects
nothing without contiguity and is infeasible with
`add_contiguity_constraints()` or `add_feature_contiguity_constraints()`.
In the two-zone example of K4 (correct adjacency), default `zones` is
infeasible when zone 2 needs nothing, and solves as soon as zone 2 must
hold some of the feature.

**Fix direction**: make the row `sum(arcs) = sum(x) - y` with a binary
`y` that is 1 when any unit in the cluster is selected (`y <= sum(x)`,
`x_i <= y`), or document that every constrained zone must be used. To be
settled together with C9.

### K8. `spec_interp_absolute_targets()`: an `NA` cap drops the common absolute target (numeric `NA`) or errors (logical `NA`)

- **Severity**: suspected bug (unexpected targets with a numeric `NA` cap; internal error with a logical `NA`, the form the docs suggest)
- **Status**: reproduced
- **Where**: `R/spec_interp_absolute_targets.R:351-361` (`:360`);
  `:434`

The `else` branch for a missing `cap_absolute_target` sets
`common_absolute_target <- NA_real_` (copy and paste from the branch
above) instead of `cap_absolute_target`. Two consequences, both on the
documented way to disable the cap:

- `cap_absolute_target = NA_real_`: the user's `common_absolute_target`
  is dropped.
- `cap_absolute_target = NA` (logical): the cap is never converted, and
  `calc_interp_targets()` fails its internal `is.number()` check with
  "This is an internal error ... Please report it".

**Reproduction** (`k_targets.R`): sim complex data, five features with
totals 464 to 7653 (all "common" here), common relative target 10% and
common absolute target 500 with `common_method = "max"`.

| cap | targets |
| --- | --- |
| `1e9` | 464, 694.7, 500, 500, 765.3 |
| `NA_real_` | 46.4, 694.7, 195.3, 376.8, 765.3 |
| `NA` | internal error |

`spec_interp_area_targets()` (`:323-333`) has the right variable. The
`# nocov` on the line shows it was never run by the tests.

**Fix direction**: `cap_absolute_target <- NA_real_`. Add tests that pass
`NA` to each optional argument of each `spec_*` method.

### K9. `spec_rl_ecosystem_targets()` rejects `criterion_a = "A2b"`

- **Severity**: suspected bug (documented option unusable)
- **Status**: reproduced
- **Where**: `R/spec_rl_ecosystem_targets.R:240-242`

After `toupper()`, `"A2b"` is `"A2B"`. The next line is
`gsub("2b", "2b", ...)`, a no-op; it should replace `"2B"`. So `"A2b"` and
`"a2b"` both fail with "`criterion_a` must be "A1", "A2a", "A2b" or "A3"",
naming the exact value given. `"A2a"` works.

**Reproduction** (`k_targets.R`).

**Fix direction**: `gsub("2B", "2b", ...)`; add a test per documented
value.

### K10. `spec_rule_targets()` cannot disable the cap as documented

- **Severity**: suspected bug (documented option unusable)
- **Status**: reproduced
- **Where**: `R/spec_rule_targets.R:293-303`

`cap_area_target` is documented (inherited from `spec_rodrigues_targets()`)
as "To avoid setting a target cap, a missing (`NA`) value can be
specified." The check is `if (!is.null(cap_area_target))`, so `NA` goes to
`is.number()` and `all_finite()` and is rejected: `NA` with "is not a
number", `NA_real_` with "must not have missing or non-finite values".
The other area-based methods accept `NA` (`k_targets.R` controls).

**Fix direction**: `if (assertthat::noNA(cap_area_target))`, as in the
other methods.

### K11. `spec_wilson_targets()` accepts growth rates for which the formula has no meaning

- **Severity**: risk (near-zero targets without a warning)
- **Status**: reproduced
- **Where**: `R/spec_wilson_targets.R:243-265`, `:302-303`

The carrying capacity is `k = (1e5 * s2 * b^2 / 2)^(1 / b)` with
`b = 2 r / s2 - 1` (Lande's diffusion approximation). It only gives a
finite required population when `b > 0`, that is `r > s2 / 2`; below that
the population declines in the long run whatever its size. The checks
only require both values to be positive.

**Reproduction** (`k_targets.R`), `s2 = 0.1`, density 1 per km^2:

| `r` | `b` | target (feature units) |
| --- | --- | --- |
| 0.5 | 9 | 0.168 |
| 0.05 | 0 | 0 |
| 0.01 | -0.8 | 1.7e-06 |

So the most threatened populations get a target of zero, silently.

**Fix direction**: require `mean_growth_rates > var_growth_rates / 2`
with a message that explains why.

### K12. Target method documentation disagrees with the code

- **Severity**: suspected bug (documentation), one suspected threshold error
- **Status**: reproduced; the A3 threshold checked against the IUCN RLE
  criteria summary sheet v2.2
- **Where**: as listed

**Verification** (`07_verification.md`, 2026-12-04): holds. The A3
threshold is confirmed against the IUCN RLE criteria summary sheet v2.2
("A3 Historical (since approximately 1750) ≥ 90% ≥ 70% ≥ 50%"); the code
uses 30% for VU. All other RLE and species thresholds match.

- **Jung**: `R/spec_jung_targets.R:75-78` says the default (VU, 10%
  uplift) is "2,200 km^2 or 80%". The code
  (`R/spec_rl_species_targets.R:413-414`) multiplies the uplift: `(1 -
  0.3) * 1.1 = 77%` (`k_targets.R` prints 0.77). The 2,200 km^2 is also
  multiplicative (`2000 * 1.1`), so either the text should say 77% or the
  uplift on criterion A is meant to be additive. Ask Jeff which follows
  Jung *et al.* (2021).
- **Ward**: `R/spec_ward_targets.R:56-57` says "100,000 km^2 (per
  subcriterion B1)". The code uses the CR B1 threshold of 100 km^2, which
  matches the IUCN criteria; with the documented value, features 1, 3 and
  4 of the example would get 100% instead of 20%.
- **Population size and Wilson**: `R/spec_pop_size_targets.R:101-104`
  gives `t = min(f, j, n * d)` and `R/spec_wilson_targets.R:88-96` gives
  `d * k`. The code (`calc_n_individuals_targets()`, `:368`) divides,
  `n / d`, which is the right unit (individuals divided by individuals per
  km^2). `k_targets.R`: 1,000 individuals at 10 per km^2 gives 100 km^2.
- **Red List of Ecosystems A3** (suspected): `R/spec_rl_ecosystem_targets.R:313`
  and the docs (`:90`) use 30% for VU under A3. The IUCN RLE criteria (v2)
  use 90/70/50% for CR/EN/VU under A3 (decline since about 1750), with 30%
  only under A1 and A2. Check against the RLE guidelines.
- Minor: the internal messages "Failed to find Criterion A/B threshold"
  are swapped (`R/spec_rl_species_targets.R:365-376`,
  `R/spec_rl_ecosystem_targets.R:333-344`).

**Fix direction**: correct the text (and the A3 value if confirmed), and
write tests from the published thresholds rather than from the code (T3).

### K13. Line planning units get zero for a feature if they cross a single `NA` cell

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced
- **Where**: `R/fast_extract.R:98-110` (`na.rm = FALSE` at `:107`);
  `NA` set to 0 at `R/rij_matrix.R:191`

Lines are summarised with `terra::extract(..., fun, na.rm = FALSE)`, so
one `NA` cell along a line makes the result `NA`, which `rij_matrix()`
turns into 0. Polygons go through `exactextractr`, which ignores `NA`.
Feature rasters commonly use `NA` for absence, so a river reach that
crosses one `NA` cell loses the feature entirely.

**Reproduction** (`k_rij.R` part c): a 1 x 4 raster with values `1, 1, NA,
1`.

| geometry | covers | `fast_extract(fun = "sum")` | `rij_matrix()` |
| --- | --- | --- | --- |
| line | cells 1 to 4 | `NaN` | 0 |
| line | cells 1 and 2 | 2 | 2 |
| polygon | cells 1 to 4 | 3 | |

Lines also count each touched cell once, whatever the length inside it;
that is a modelling choice but is not documented in `rij_matrix()`.

**Fix direction**: `na.rm = TRUE` for lines (and points need no change),
and say in the docs how lines are summarised.

### K14. `rij_matrix()`'s `memory` argument appears reversed for rasters, and has a different default for `sf`

- **Severity**: perf / documentation
- **Status**: reproduced
- **Where**: `R/rij_matrix.R:113-118`; `:164`

The docs say `memory = TRUE` "prioritizes reduced memory consumption over
speed". For `SpatRaster` planning units `memory = TRUE` takes the branch
that reads the whole feature raster into memory with `terra::values()`,
and `memory = FALSE` takes the chunked branch (`k_rij.R` part b traces
`terra::values()`: called for `TRUE` and `NA`, not for `FALSE`). The `sf`
method follows the docs, but its default is `memory = FALSE` while the
docs and the generic say `NA`.

**Fix direction**: swap the condition for rasters (or reword the docs) and
use `memory = NA` in the `sf` method signature.

### K15. `add_linear_constraints()` rejects feasible constraints with negative data

- **Severity**: suspected bug (false rejection)
- **Status**: reproduced
- **Where**: `R/add_linear_constraints.R:385-394`

For `sense = ">="` the "even remotely possible" check is
`any(Matrix::colSums(data) >= threshold)`. With mixed-sign data the
signed column sum is not the largest achievable value (that is the sum of
the positive entries), so feasible constraints are rejected. It also
counts units with `NA` cost, which can never be selected, so it can let
impossible ones through.

**Reproduction** (`k_linear_constraints.R`): three units, data `5, -10, 0`,
`threshold = 4`, `">="`: error "The linear constraint cannot be meet
`threshold` ...". The same constraint written as `-data <= -4` solves
with unit 1 selected.

**Fix direction**: compare against the sum of positive entries over
planning units only (per zone, taking the largest zone per unit); fix the
typo "meet".

### K16. Target functions: error paths and a missing range check

- **Severity**: risk (confusing errors, late infeasibility)
- **Status**: reproduced
- **Where**: as listed

**Verification** (`07_verification.md`, 2026-12-04): holds, item 2
understated. Without `library(prioritizr)`, every character method name
fails, valid ones included: `prioritizr::add_auto_targets(p, "jung")`
gives `no item called "package:prioritizr" on the search list`. This
affects downstream packages and scripts that use `prioritizr::`.

- `add_auto_targets()` on a multi-zone problem fails inside
  `TargetMethod$calculate_targets()` (`R/TargetMethod-class.R:86`) with
  "number_of_zones(x) not identical to 1L ... This is an internal error
  ... Please report it" (`k_targets.R`). The docs say these methods do not
  support zones; `add_auto_targets()` (`R/add_auto_targets.R:320-360`,
  `:450-461`) should say so itself.
- `get_target_method()` builds its error message with
  `utils::ls.str("package:prioritizr")` (`R/get_target_method.R:58-66`).
  Without `library(prioritizr)`, `prioritizr::add_auto_targets(p, "foo")`
  fails with `no item called "package:prioritizr" on the search list`
  (`k_target_misc.R`). Use `exists(method_name, asNamespace("prioritizr"))`.
- `add_manual_targets()` checks `type` but not that relative targets lie
  in `[0, 1]` (`R/add_manual_targets.R:297-300`). A relative target of 1.5
  becomes an absolute target of 150% of the total (9 for a total of 6,
  `k_target_misc.R`), and the user only learns of it as an infeasible
  solve. `add_relative_targets()` does check (`:157`).

### K17. Zero-value checks in `problem()` use an absolute tolerance and only look per feature for some inputs (handed over from area 1)

- **Severity**: risk (false warnings, missed warnings)
- **Status**: reproduced
- **Where**: `R/standalone-any_nonzero.R:47-50`, `:63-67`;
  `R/problem.R:566-569`, `:694-697`, `:803-805`, `:977-986`

Two problems:

1. **Absolute tolerance.** A value counts as zero below 1e-6 in absolute
   terms, so a layer measured in coarse units (all values tiny but
   nonzero) is reported as "a layer with only zero values". With highs
   this happens to be right, because P7 drops those coefficients, but with
   every other solver the feature is fine. A relative test (for example
   against the largest absolute value in the input, or simply `!= 0`)
   would avoid the false alarm; the highs case is better handled by fixing
   P7.
2. **Whole object, not per feature.** For raster features and planning
   unit data frames with feature columns the check is per layer or per
   column. For `rij_matrix` inputs (matrix, numeric and `sf`/`data.frame`
   with `rij_matrix`, `:983`) and the long `rij` data frame (`:805`) it is
   on the whole matrix or the whole `amount` column, so one all-zero
   feature among others goes unnoticed. An all-zero targeted feature is
   then only found as an infeasible solve, or, with
   `add_min_penalties_objective()`, triggers C13.

**Reproduction** (`k_any_nonzero.R`):

| input | feature 5 | message |
| --- | --- | --- |
| raster features | multiplied by 1e-7 (max 6.7e-8) | "has a layer with only zero values" |
| raster features | set to 0 | same |
| `rij_matrix` | set to 0 | none |
| `rij` data frame | set to 0 | none |
| data frame with feature columns | set to 0 | "`x[, unlist(features), drop = FALSE]` has a column with only zero values" |
| `rij_matrix` | multiplied by 1e-7 | none (whole matrix is checked) |

The message in the data frame case also shows the internal expression
instead of the argument name.

**Fix direction**: one helper that checks each feature (row of the rij
matrix, layer, or column) with an exact or relative zero test, used by
every `problem()` method, and that names the features.

### K18. Maintainability: copied validation and dead code across the components

- **Severity**: maintainability
- **Status**: read in the code
- **Where**: as listed

**Verification** (`07_verification.md`, 2026-12-04): 6 of 8 items hold.
The `add_absolute_targets()` item (integer columns rejected) does not
hold: integer columns are accepted, so it is removed. The rounding item is
a deliberate precision choice.

- The budget check block (`is.numeric`, `all_finite`, `all_positive`,
  `is_budget_length`) is copied into eight objectives
  (`add_max_cover_objective.R:164-171` and the same lines in max n
  targets, min shortfall, min largest shortfall, max utility, both phylo
  and min penalties). The "replace `NULL` budget with `NA`" step is copied
  into each `apply()`. One `assert_budget()` helper would do.
- The "`NA` of a different class" handling for optional caps is copied
  into eight `spec_*` methods, each with `# nocov`; K8 and K10 are two
  copies that went wrong. A single `normalize_optional_number()` helper
  plus one test would cover them all.
- `spec_rule_targets()` repeats the same assertion twice
  (`R/spec_rule_targets.R:360-377`).
- `add_max_phylo_end_objective()` computes and caches the rescaled tree in
  `calculate()` (`:255-286`), then recomputes it in `apply()`
  (`:295-311`) without using the cache.
- `add_manual_targets()` decides whether it was called from
  `add_absolute_targets()` by searching three levels of
  `rlang::caller_call()` (`R/add_manual_targets.R:334-348`), to avoid a
  duplicate warning. Passing a flag through an internal function would be
  robust to refactoring.
- `add_manual_bounded_constraints()`'s `apply()` reads `data$pu` from the
  enclosing function's argument rather than from `self$get_data("data")`
  (`R/add_manual_bounded_constraints.R:261`). It works because the R6
  class is created inside the method, but a deep clone or a refactor that
  moves the class out would break it.
- `add_boundary_penalties()` rounds user `data` to 6 decimal places
  before use (`R/add_boundary_penalties.R:357`). Matrices already rescaled
  to a maximum of 1 lose edges shorter than 5e-7 of the largest
  perimeter. Low risk, but rounding to a relative precision would be
  safer.

## Checked and found no problem

- **`connectivity_matrix()`** (`k_connectivity.R`): the raster/raster,
  `sf`/raster and `sf`/column methods on a 3 x 3 grid with conductance 1
  to 9 all equal the independent value (rook adjacency times shared edge
  times mean conductance), and all three are symmetric. (Non-square
  raster cells inherit K5.)
- **Polygon `boundary_matrix()`** (`k_boundary.R`): corner contact gives
  0, half an edge gives 0.5, a square with a hole and the island in it
  share the inner ring (4) and the outer square's diagonal includes the
  hole (16), a multipolygon sharing two edges with a square sums both (2).
  Overlapping squares get the length of their collinear shared edges (2),
  which `add_boundary_penalties()` only flags for user-supplied `data` (`:391-409`).
- **Feature by zone ordering of targets**: `add_relative_targets()` and
  `add_absolute_targets()` build the target table with `expand.grid()`
  (feature fastest) and fill it with `as.numeric(matrix)` (column major,
  so also feature fastest); `target_optimization_format()` maps names to
  indices with `match()`. Consistent by reading.
- **Locked in and out on the same unit** is caught by the presolve check
  (`k_locked.R` row a), and the `logical` method rejects `NA`.
- **IUCN Red List of species thresholds** in
  `R/spec_rl_species_targets.R:332-352` (A1 90/70/50%, A2 to A4
  80/50/30%, B1 100/5,000/20,000 km^2, B2 10/500/2,000 km^2) match the
  criteria; RLE B1 and B2 thresholds also match (B2 as 10 x 10 km cells).
- **Duran and Wilson formulas** in the code match their stated sources
  (persistence `p = (A / h)^0.25`; Lande's carrying capacity), apart from
  the documentation slip in K12 and the range in K11.
- **Area-based `spec_*` methods with `cap_area_target = NA`**
  (`spec_rodrigues_targets()`, `spec_polak_targets()`,
  `spec_sreekar_targets()`, `spec_watson_targets()`,
  `spec_jung_targets()`, `spec_rl_species_targets()`,
  `spec_pop_size_targets()`, `spec_wilson_targets()`) all accept it and
  return uncapped targets.
- **Locked constraints are applied after decisions** (`R/compile.R:290-328`),
  so they override decision bounds as intended (which is also why K3
  matters).

## Handed to area 4

- `eval_*` summaries for line planning units inherit K13 through
  `rij_matrix()`; worth a sentence in the area 4 notes.
- K1 affects any output that reports phylogenetic diversity from a solved
  problem only through the objective value; area 4 might check whether any
  `eval_*` function rebuilds the branch matrix the same way.

## Not finished

- **Not read** (only skimmed for how they get their data):
  `add_feature_contiguity_constraints.R`, `add_neighbor_constraints.R`,
  `add_neighbor_penalties.R`, `add_xor_constraints.R`,
  `add_separation_constraints.R` past its validation,
  `add_asym_connectivity_penalties.R`, `add_connectivity_penalties.R`
  past the core method, `marxan_boundary_data_to_matrix.R`,
  `marxan_connectivity_data_to_matrix.R`, `zones.R`, and most of the
  `standalone-assertions_*.R` helpers (only `any_nonzero`, `is_match_of`
  and those called in the findings).
- **Decisions with constraints**: proportion decisions with contiguity or
  neighbour constraints were not run.
- **`fast_extract()` against `exactextractr`** directly, terra vs sf
  disagreement for points, and CRS mismatch paths: not run beyond the
  assertions read.
- **Performance**: nothing measured. Candidates noted while reading: the
  4-D dense `array` path of `add_connectivity_penalties()` and
  `add_separation_constraints()` (n^2 x z^2 doubles), the per-row R loop
  in `target_optimization_format()` (`:107-127`), repeated
  `branch_matrix()` construction in the phylo objectives, and
  `boundary_matrix.sf()` via `terra::sharedPaths()` on large polygon sets.
- The Jung uplift question and the RLE A3 threshold (K12) need the
  original papers or Jeff; no network lookup was done.

## Coverage

Read in full (prioritizr `R/` at `e128ed9f`, roxygen skimmed except where a
formula is documented):

- Targets: `Target-class.R`, `TargetMethod-class.R`, `targets.R`,
  `get_target_method.R`, `target_optimization_format.R`,
  `add_relative_targets.R`, `add_absolute_targets.R`,
  `add_manual_targets.R`, `add_auto_targets.R`, `add_group_targets.R`.
- Target methods: every `spec_*_targets.R` (21 files, roxygen
  "Mathematical formulation" sections included), `linear_interpolation.R`,
  `loglinear_interpolation.R`.
- Objectives: all ten `add_*_objective.R` files.
- Constraints: `add_locked_in_constraints.R`, `add_locked_out_constraints.R`
  (by comparison with locked in), `add_manual_locked_constraints.R`,
  `add_manual_bounded_constraints.R`, `add_cost_constraints.R`,
  `add_linear_constraints.R`, `add_mandatory_allocation_constraints.R`,
  `add_contiguity_constraints.R`.
- Penalties: `add_boundary_penalties.R`, `add_linear_penalties.R`,
  `add_cost_penalties.R`; `add_connectivity_penalties.R:480-600`.
- Decisions: `add_binary_decisions.R`, `add_proportion_decisions.R`,
  `add_semicontinuous_decisions.R`.
- Data prep: `boundary_matrix.R`, `adjacency_matrix.R`,
  `proximity_matrix.R`, `connectivity_matrix.R`, `rij_matrix.R`,
  `fast_extract.R`, `intersecting_units.R`, `rescale_matrix.R`,
  `branch_matrix.R`.
- Helpers: `standalone-any_nonzero.R`, `is_match_of()` in
  `standalone-assertions_vector.R`; `problem.R` zero-value checks
  (`:555-570`, `:690-700`, `:798-806`, `:970-990`, `:1085-1097`);
  `compile.R:150-340` for the order components are applied;
  `ConservationProblem-class.R` `add_targets()`, `add_constraint()`,
  `add_penalty()`.

C++ read to judge R behaviour: `rcpp_apply_locked_constraints.cpp`,
`rcpp_apply_linear_penalties.cpp`, `rcpp_add_linear_constraints.cpp`,
`rcpp_apply_min_shortfall_objective.cpp:1-80`,
`rcpp_apply_contiguity_constraints.cpp:135-205`,
`rcpp_branch_matrix.cpp:1-40`.
