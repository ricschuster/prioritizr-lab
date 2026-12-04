# 04 Outputs and multi-objective review

Area 4 of `docs/design/01_code_review_plan.md`. Target: prioritizr `main` at
commit `e128ed9f`. All `file:line` references are at that commit.

Wording: no finding is called a bug until a prioritizr maintainer agrees.
"Suspected bug" means the behaviour looks wrong to us against the
documentation or the formulation; "reproduced" means the behaviour was
shown by running code, not that it is wrong. See
`docs/decisions/0002-no-bug-label-without-maintainer.md`.

Environment: R 4.6.1 on WSL2 (Ubuntu), 16 cores, 15 GB RAM. Clean install
of `e128ed9f` (package version 9.0.1.2). highs for every solve unless a
script says otherwise; cbc in one script. Matrix 1.7.6, terra 1.9.50,
sf 1.1.3, exactextractr 0.10.1.

Reproduction scripts are in `repro/04_outputs_multi/` (index in its
README).

Status: first pass complete as of 2026-12-04. See "Not finished" and
"Coverage" at the end.

Related findings from other areas are cited by ID and not repeated: P4
(gurobi hierarchical `rel_tol` order), P5 (hierarchical tolerance with
negative objective values), P10 (numeric planning units in importance
output), P11 (`solve()` without an approach), P16 and P17 (repeated work and
shared solver state), C1 (appending and removing rows, used by the
hierarchical approach and Cohon calibration), C5 (multi-objective compiler
`int` seed), C11 (asymmetric connectivity diagonal), C12 (Ferrier standard
deviation), C14 (`rcpp_connectivity()` is quadratic), K1 (phylogenetic tip
order), K13 (line planning units), T5 (loose Cohon test tolerances).

## Findings

### M1. Reference point approach: the minimax stage has no effect

- **Severity**: suspected bug (unexpected result, no warning)
- **Status**: reproduced
- **Where**: `src/rcpp_convert_ref_point_method.cpp:80-97` (`:84`, `:87`,
  `:93`); called from `R/add_ref_point_approach.R:446-456`; documented
  formula `R/add_ref_point_approach.R:92-96`

The documented approach first minimizes the largest weighted shortfall,
`max_o w_o s_o max(r_o - v_o, 0)`, then the sum. The conversion adds a
variable `mobj` (lower bound 0) and, for each objective, the row
`mobj - w_o * sh_o <= 0`, that is `mobj <= w_o sh_o`. Minimizing `mobj`
under upper bounds always gives 0, so the first stage is satisfied by
every solution and only the second stage (the weighted sum of shortfalls)
decides the result. The rows should read `mobj - w_o * sh_o >= 0`.

**Reproduction** (`m_ref_point_minimax.R`): three planning units of cost 1,
budget 1, two max utility objectives on features `a` and `b`; unit amounts
`a = (10, 0, 4)`, `b = (0, 10, 4)`. Default settings, so `best = (10, 10)`,
`worst = (0, 0)`, `s_o = 1/10`, `r_o = best`.

| unit | largest weighted shortfall | sum |
| --- | --- | --- |
| 1 | 1.00 | 1.00 |
| 2 | 1.00 | 1.00 |
| 3 | 0.60 | 1.20 |

The documented formula selects unit 3. `solve()` returns unit 2
(objectives 0 and 10), a sum-optimal but minimax-worst solution. The
compiled `max` rows have sense `<=`. The package tests use examples where
the minimax and sum optima coincide (`tests/testthat/test_add_ref_point_approach.R:6-33`),
which is why this passed (a T3 case).

**Fix direction**: sense `">="` for the `max` rows (or coefficients
negated). Add a test like the one above where the two stages disagree.

### M2. `eval_boundary_summary()` and `add_boundary_penalties()` cache different matrices under the same key

- **Severity**: suspected bug (unexpected result, no warning, both in the summary and in the
  solution)
- **Status**: reproduced
- **Where**: `R/add_boundary_penalties.R:453-461` (stores the rescaled
  matrix), `:476-479` (reads it); `R/eval_boundary_summary.R:208-214`
  (stores and reads the raw matrix)

Both functions cache their default boundary matrix in the problem with
`x$set_data("boundary", ...)`. The penalty stores
`rescale_matrix(boundary_matrix(cost))` (maximum value 1, as documented
for the penalty); the summary stores `boundary_matrix(cost)` in map
units. Whichever runs first decides what the other uses:

- After `solve()` of a problem with boundary penalties (no `data`),
  `eval_boundary_summary()` on the same object reports the rescaled length,
  off by the factor `1 / max(boundary_matrix)`. With real planning units
  in metres this is off by orders of magnitude.
- If `eval_boundary_summary()` was called first on the object (or on an
  object it was later derived from, since `data` is copied on clone), the
  penalty uses the raw matrix and the effective penalty changes, so
  `solve()` returns a different solution.

**Reproduction** (`m_boundary_cache.R`, `m_eval_checks.R`): simulated
raster (cells 0.1 x 0.1, so the largest perimeter is 0.4), min set,
relative targets 0.15, `add_boundary_penalties(10)`, highs `gap = 0`.

| case | boundary reported | objective | units |
| --- | --- | --- | --- |
| solve, then `eval_boundary_summary()` on the same object | 5.375 | 3033.03 | 15 |
| same solution, problem without penalties | 2.15 | | |
| `eval_boundary_summary()` first, then solve the same object | 2.4 (true) | 2999.42 | 15 |

`m_eval_checks.R` shows the same factor of 2.5 against an independent walk
of cell sides (7.25 against 2.9). Calibrating with
`calibrate_cohon_penalty()` after a summary call is affected the same way.

**Fix direction**: use separate keys (for example `"boundary"` for the raw
matrix and let the penalty rescale its own copy at `apply()` time), and add
a test that calls the two in both orders.

### M3. `eval_target_coverage_summary()` reports unmet `=` targets as met

- **Severity**: suspected bug (unexpected output)
- **Status**: reproduced
- **Where**: `R/eval_target_coverage_summary.R:448-453` (`:450`)

For sense `"="` the shortfall is set to 0 when
`(absolute_held - absolute_target) < 1e-10`, without `abs()`. Any amount
below the target satisfies that test, so the feature is reported with
`met = TRUE` and a shortfall of 0, however far below the target it is.

**Reproduction** (`m_target_coverage.R`): absolute target `a = 10` with
sense `"="`; a solution holding 2 is reported `met = TRUE`,
`absolute_shortfall = 0`; one holding 17 is reported correctly (shortfall
7). The package test only has an `=` target that is exceeded
(`tests/testthat/test_eval_target_coverage_summary.R:244`, target 1%).

**Fix direction**: `abs(d$absolute_held - d$absolute_target) < 1e-10`
(ideally a relative tolerance, since amounts can be large). Add a test with
an `=` target that is not reached.

### M4. `calibrate_cohon_penalty()` sets the user's penalty to 1

- **Severity**: suspected bug (side effect changes later solves)
- **Status**: reproduced
- **Where**: `R/calibrate_cohon_penalty.R:209`, `:212`

The function clones the problem "to ensure no changes made" and then sets
`x$penalties[[penalty_idx]]$data$penalty <- 1`. R6 deep clones do not
copy R6 objects held in list fields (noted in area 1, "Checked"), so the
penalty object is shared with the user's problem, which now has a penalty
of 1.

**Reproduction** (`m_cohon_side_effect.R`): sim data, min set, relative
targets 0.2, `add_boundary_penalties(0.005)`, highs `gap = 0`.

```text
penalty before: 0.005        objective before: 3976.791
calibrated penalty: 374.876
penalty after: 1             objective after: 3985.78
```

`print(p)` also shows `penalty = 1`. The documented example uses
`penalty = 1` as a placeholder, which hides the problem.

**Fix direction**: replace the penalty with a modified copy
(`x$penalties[[i]] <- x$penalties[[i]]$clone(deep = TRUE)` first), or give
`ConservationProblem` a `deep_clone()` method that clones list elements.
The second would also fix M5 for the multi-objective case and the P17
shared state.

### M5. `eval_objective_summary()` changes the solver of the objects it is given

- **Severity**: suspected bug (side effect changes later solves)
- **Status**: reproduced
- **Where**: `R/eval_objective_summary.R:153-162`; `:131-136`

Two side effects:

1. `internal_eval_objective_summary()` sets `x$solver$data$gap <- 1e-6` on
   the caller's problem and registers `on.exit()` to restore it on `x`.
   With `include_penalties = FALSE`, `x` is then replaced by a deep clone
   (`remove_all_penalties()`), so the clone is restored and the user's
   problem keeps a gap of 1e-6.
2. For a `multi_problem()`, each constituent problem gets
   `y$solver <- x$solver`. The problems list is shared with the user's
   objects (`multi_problem()` does not clone them), so the user's `p1` and
   `p2` now carry the multi-objective solver while `defaults$solver` stays
   `TRUE`.

**Reproduction** (`m_objective_side_effects.R`): highs with `gap = 0.2`;
the gap reads 0.2 after `include_penalties = TRUE` and 1e-06 after
`include_penalties = FALSE`. For a weighted sum problem with
`add_cbc_solver()`, `p1$solver` changes from the default solver to the cbc
solver after `eval_objective_summary(mp, s)`, and a later `solve(p1)` uses
cbc. Related to P17 (shared `start_solution` state), but a different path.

**Fix direction**: clone first, then change the clone (`x <-
x$clone(deep = TRUE)` before touching the solver, and `y <-
y$clone(deep = TRUE)` in the multi-objective method).

### M6. `add_ref_point_approach()` rejects argument combinations that its documentation allows

- **Severity**: suspected bug (documented options unusable, internal errors)
- **Status**: reproduced
- **Where**: `R/add_ref_point_approach.R:246-252`, `:313`, `:384-393`,
  `:414-426`

- `ref_points` as a vector without `weights`: `matrix(ref_points, nrow =
  nrow(weights))` with `weights = NULL` fails with "non-numeric matrix
  extent".
- `ref_points` as a matrix with several rows and no `weights`: `run()`
  creates a one-row `weights` matrix and fails its own check with "This is
  an internal error ... Please report it".
- `rescale = FALSE` without both `best` and `worst`: `calculate()` only
  computes `worst` when `rescale = TRUE`, and `run()` then indexes
  `worst[[i]]` (`:419`, `:423`), failing with "subscript out of bounds".
  So `rescale = FALSE` only works when the user supplies `best` and
  `worst`, which is what the one test does
  (`tests/testthat/test_add_ref_point_approach.R:143-147`). The docs say
  both default to automatic computation.
- `internal$number_solutions` is `nrow(NULL)` when `weights` is `NULL`
  (`:313`), which silently disables the "Found n out of m solutions"
  message.

**Reproduction** (`m_ref_point_args.R`): the multi-objective example from
the roxygen (two min shortfall problems). Defaults solve; cases b to e fail
with the messages above; giving `best` and `worst` with `rescale = FALSE`
solves.

**Fix direction**: derive the number of rows from whichever of `weights`
and `ref_points` is given (recycling the other); compute `worst` whenever
it is used for clamping, or skip the clamp when it is not available.

### M7. Marxan import: `spec.dat` `target` column not recognised, and `prop` plus `target` drops targets without a message

- **Severity**: suspected bug (Marxan compatibility)
- **Status**: reproduced in prioritizr; the Marxan
  convention is from the Marxan manual (Serra *et al.* 2020, cited in the
  docs), not from Marxan's source
- **Where**: `R/validate_marxan_data.R:160-166`;
  `R/marxan_problem.R:519-523`; `R/read_marxan_data.R:102-108`

**Verification** (`07_verification.md`, 2026-12-04): holds, overstated. A
`spec.dat` with `target` fails with a clear error (`amount` is required),
not a silent result. With both `prop` and `target`, dropping `target`
follows the Marxan manual: "if both are set then the variable 'prop' will
take precedence". What remains is Marxan compatibility.

prioritizr reads the absolute target from a `spec.dat` column called
`amount`. In Marxan's `spec.dat` the absolute target column is `target`
(`amount` is the `puvspr.dat` column), and files often hold both `prop`
and `target`, with `prop` 0 for features that use `target`. So:

- A `spec.dat` with `target` (and no `prop`) fails: "`spec` must specify
  either column `prop` or `amount`".
- A `spec.dat` with `prop` and `target` passes the check (`target` is not
  looked at) and every feature whose `prop` is 0 gets a target of 0,
  without a message.

**Reproduction** (`m_marxan_import.R`, using a copy of the bundled
`extdata/marxan` files): b) `target` only: error. c) feature 1 with
`prop = 0`, `target = 552549.8` (half its total): imported target 0;
features 2 and 3 keep their `prop` targets.

The docs (`R/marxan_problem.R:48-66`) do describe `amount`, so this is
documented behaviour, but the same text says `spec` must "follow the
conventions used by Marxan". `spf` and `targetocc` are ignored, which the
docs say.

**Fix direction**: accept `target` as the Marxan name (keeping `amount`
for compatibility), and when both `prop` and `target` are present use
`prop` where it is positive and `target` otherwise (check this against
Marxan's own rule). At least warn when a `target` column is ignored.

### M8. Boundary and connectivity data frames with a single shared edge fail

- **Severity**: suspected bug (error on valid input; narrow)
- **Status**: reproduced
- **Where**: `R/internal.R:49-51` (`:50`); callers
  `marxan_boundary_data_to_matrix()`, `marxan_connectivity_data_to_matrix()`,
  `marxan_problem()`, `add_boundary_penalties()` and
  `add_connectivity_penalties()` with `data.frame` data, and
  `eval_boundary_summary()` / `eval_connectivity_summary()` with
  `data.frame` data

`triplet_dataframe_to_matrix(forceSymmetric = TRUE)` filters off-diagonal
entries with `m2[m2[, 1] != m2[, 2], ]` without `drop = FALSE`. With
exactly one off-diagonal entry the result is a vector and `m2[, 1:2]`
fails with "incorrect number of dimensions". The same function also uses
columns by position (`x[[1]]`, `x[[2]]`, `x[[3]]`, `:44`) after the
callers only checked that `id1`, `id2` and `boundary` exist by name, so a
data frame with the same columns in another order is read wrongly (with
non-integer boundaries it fails; with integer boundaries in range it would
be silent).

**Reproduction** (`m_marxan_bound.R`): three units, bound data with self
boundaries and one shared edge: `marxan_boundary_data_to_matrix()` and
`marxan_problem(bound = ...)` both fail; two shared edges work and give the
expected matrix (diagonal = self boundary + shared edges).

**Fix direction**: `drop = FALSE`, and select `data[, c("id1", "id2",
"boundary")]` before conversion.

### M9. Two error paths pass a function as `call`, so users get an rlang error instead of the intended message

- **Severity**: suspected bug (unhelpful error message)
- **Status**: reproduced
- **Where**: `R/eval_target_coverage_summary.R:316`, `:385`;
  `R/eval_ferrier_importance.R:173`

`eval_target_coverage_summary()` passes `call = call` to
`planning_unit_solution_status()`, but there is no local `call`, so the
base primitive `call()` is passed. `eval_ferrier_importance()` passes
`rescale` (not an argument of that function, so the internal `rescale()`
function is found) as the third, `call`, argument of
`internal_eval_ferrier_importance()`. Whenever validation then fails, the
message is replaced by rlang's own error.

**Reproduction** (`m_target_coverage.R` last part, `m_error_call.R`):

```text
eval_target_coverage_summary(p, <3-row solution for 4 units>)
  `call` must be a call or environment, not a primitive function.
eval_feature_representation_summary(p, <same>)
  number_of_total_units(x) not equal to nrow(solution).
eval_ferrier_importance(p, s) with a "<=" target
  `call` must be a call or environment, not a function.
```

**Fix direction**: drop the `call = call` arguments (or use
`fn_current_env()`), and remove `rescale` from the Ferrier call. A lint
for `call = call` where `call` is not a formal would catch this pattern.

### M10. `approach_weights_matrix()` keeps rows that give the same problem; all-zero weights reach the solver

- **Severity**: perf (redundant solves) and minor suspected bug
- **Status**: reproduced
- **Where**: `R/approach_weights_matrix.R:69-75`;
  `R/add_wtd_sum_approach.R:226`, `:279-284`

The docs say rows that "would result in the same prioritization" are
removed. The weighted sum approach divides each row by its sum, and the
reference point approach is invariant to scaling all weights, so rows that
are multiples of each other give the same problem. Only rows with all
values equal are removed. For 2 problems and 5 values, 15 rows hold 13
distinct ones ((0.5, 0.25) and (1, 0.5); (0.25, 0.5) and (0.5, 1)); for 3
problems, 112 rows hold 91, so 21 solves are wasted.

`add_wtd_sum_approach(c(0, 0))` is accepted (`all_positive()` allows 0)
and fails in the solver with "obj contains 90 missing values" (0 / 0).

**Reproduction** (`m_weights_matrix.R`).

**Fix direction**: deduplicate on `w / rowSums(w)` (rounded); require at
least one positive weight per row.

### M11. `eval_rare_richness_importance()` builds dense matrices of features by units

- **Severity**: perf
- **Status**: reproduced (timing)
- **Where**: `R/eval_rare_richness_importance.R:158-172`

The docs recommend this method for "more than 100,000 planning units".
`apply(rij, 1, max)` converts the sparse rij matrix to dense, and `m` and
`rs[, rep.int(1, ncol(out))]` are dense features x selected-units
matrices. The documented score is a single sparse product,
`crossprod(rij[, selected], 1 / (max_j * total_j))`.

**Reproduction** (`m_perf_rwr.R`): random sparse rij (2% density), 20% of
units selected, same values from both versions.

| units x features | `eval_rare_richness_importance()` | peak R memory | sparse formula |
| --- | --- | --- | --- |
| 100,000 x 100 | 2.1 s | 0.5 GB | 0.02 s |
| 200,000 x 300 | 8.9 s | 1.6 GB | 0.05 s |

Memory grows with features x units, so a million units and 1,000 features
would need tens of GB. Candidate for workstream 2.

**Fix direction**: compute row maxima from the sparse slots and use one
sparse product, as in the script.

### M12. Marxan import: smaller gaps

- **Severity**: risk
- **Status**: reproduced for the first item; the others by reading
- **Where**: as listed

- Duplicated `(species, pu)` rows in `puvspr.dat` are summed without a
  message (`Matrix::sparseMatrix()` in `R/problem.R:847-855`).
  `m_marxan_import.R` case e: duplicating one row adds its amount (rij sum
  1991302.53 to 1991422.88). A file concatenated twice would double every
  amount. A warning on duplicates would be cheap.
- `marxan_parse_field()` matches `"FIELD "` with a space
  (`R/read_marxan_parameters.R:267`), so an `input.dat` written with a tab
  between name and value is read as if the field were missing (a
  mandatory field then fails with "missing", an optional one silently
  takes its default, for example `BLM 0`). Trailing spaces stay in file
  names. Marxan files are normally space separated; not run.
- `internal_marxan_connectivity_data_to_matrix()` checks
  `assertthat::has_name(x, "zone1")` on the problem `x` instead of `data`
  (`R/marxan_connectivity_data_to_matrix.R:157`), so for a single-zone
  problem zone names in `data` are not checked against the problem and an
  unknown name becomes an `NA` index. Not run.

### M13. Documentation disagrees with the code

- **Severity**: suspected bug (documentation)
- **Status**: reproduced
- **Where**: as listed

**Verification** (`07_verification.md`, 2026-12-04): holds, 2 of 4 items
overstated. Item 2: "maximizing" is wrong, and the "> 0" sentence is wrong
rather than unchecked (out-of-range values are clamped). Item 4 is a stale
code comment, not user documentation.

- `eval_asym_connectivity_summary()` says the value is "the sum of the
  connectivity values ... wherein one planning unit is selected by the
  solution and the other planning unit is not selected"
  (`R/eval_asym_connectivity_summary.R:22-25`). The code
  (`src/rcpp_asym_connectivity.cpp:24-30`) sums `a_ij x_i x_j`, the
  connectivity retained between selected pairs (`m_eval_checks.R`: equal
  to `sum(a * outer(x, x))`, not to `sum(a * outer(x, 1 - x))`). The
  diagonal handling is C11.
- `add_ref_point_approach()`: the text says the approach involves
  "maximizing the maximum value of the weighted shortfalls"
  (`R/add_ref_point_approach.R:66`); the formula says minimize (`:92`),
  which is the intended one (M1). `ref_points` "must be greater than zero"
  (`:35`) is not checked and not needed for the formulation.
- `eval_rare_richness_importance()` documents `m_j` and `sum_i r_ij` over
  planning units `I`; the code takes the maximum over planning units but
  the sum over all units including `NA`-cost ones
  (`feature_abundances_in_total_units()`, `:158`). They differ only when
  some units have `NA` cost.
- `internal_eval_target_coverage_summary()` comments "set columns to NA
  for <= targets" (`R/eval_target_coverage_summary.R:473`) but applies it
  to every sense other than `>=`, including `=`.

### M14. Maintainability

- **Severity**: maintainability
- **Status**: read in the code
- **Where**: as listed

- `eval_cost_summary()`, `eval_feature_representation_summary()`,
  `eval_target_coverage_summary()` and `eval_objective_summary()` each
  hand-write the `MultiConservationProblem` method (status extraction,
  `lapply` over problems, `rbind`, a `problem` column moved first). One
  helper would do. `eval_n_summary()` has no multi-objective method and
  works through the delegating methods of the class, so its output has no
  `problem` column (fine, since all problems share one solution, but
  inconsistent with the others); for `eval_boundary_summary()` see M15.
- `eval_connectivity_summary.R` and `eval_asym_connectivity_summary.R`
  are near copies (328 and 331 lines) differing in the C++ routine and the
  symmetry check.
- `MultiConservationProblem$summary()` tests
  `i < length(pd$constraints)`, a field that does not exist
  (`R/MultiConservationProblem-class.R:252`), so every constraint is drawn
  with the "last item" branch character. `summary()` and `print()`
  (`:57-305`, `:310-552`) repeat the area 1 pattern (P18) of two
  near-identical printers.
- `eval_ferrier_importance()`: `as.matrix(s)` result discarded
  (`R/eval_ferrier_importance.R:280`).
- `create_budget_thresholds()` defaults `call = fn_caller_env` without
  parentheses (`R/eval_rank_importance.R:537`); every caller passes `call`,
  so no effect today.
- `add_hier_approach()`'s `run()` reads `verbose` from the enclosing
  function, not `self$get_data("verbose")` (`R/add_hier_approach.R:491`),
  the same pattern as K18's bounded constraints.
- Per-zone rows of `eval_boundary_summary()` and of the `dgCMatrix`
  methods of the connectivity summaries ignore `zones` (they use
  `matrix(1)` or the raw `data`), while the overall row uses it, and the
  `array` methods use the zone-specific matrix. Likely intended, but not
  documented.

### M15. `eval_boundary_summary()` fails on a `multi_problem()`

- **Severity**: suspected bug (error on accepted input)
- **Status**: reproduced
- **Where**: `R/eval_boundary_summary.R:187`, `:209`

The function accepts any `is_generic_conservation_problem()`, but then
calls `x$get_data("boundary")`, which `MultiConservationProblem` does not
have. `eval_boundary_summary(mp, s)` fails with "attempt to apply
non-function" (`m_multi_summaries.R`); cost, n, feature representation,
target coverage and objective summaries all work on the same objects.

**Fix direction**: use `x$problems[[1]]` for the planning unit data in the
multi-objective case (all problems share planning units), or reject
`multi_problem()` objects with a clear message.

## Performance notes for workstream 2

- `eval_replacement_importance()`: one compile plus `1 + k` solves for `k`
  selected units, changing bounds in the solver between runs (good), but
  each `run()` hands the whole model to the solver again (P16). The test
  suite spends 40 s here (area 5 timings).
- `eval_rank_importance()`: `n` solves, nested by lower bounds and warm
  started for cbc and gurobi.
- `add_ref_point_approach()` with defaults: `2 x n_objectives` extra solves
  for `best` and `worst` (`R/add_ref_point_approach.R:327-370`) plus two
  per weight row (hierarchical stages), on top of M10's duplicates.
- `eval_objective_summary()` compiles and solves a full problem per call
  (per constituent problem for `multi_problem()`), even when the objective
  is linear in the planning unit variables and could be read off the
  compiled `obj` directly; only objectives with auxiliary variables need
  the solve.
- M11 (rare richness) and C14 (`rcpp_connectivity()`) are the two clear
  wins.

## Checked and found no problem

- **Summaries against independent calculations** (`m_eval_checks.R`):
  raster planning units with two `NA`-cost cells, binary and proportion
  decisions: `eval_cost_summary()`, `eval_n_summary()` (sum of proportions
  for proportion decisions), `eval_feature_representation_summary()` (held
  over planning units, totals over all units including `NA`-cost cells, as
  for relative targets) all match exactly. `eval_boundary_summary()`
  matches a walk of cell sides (edge factor 0.5 at the grid edge and next
  to `NA`-cost cells) on a problem without penalties (with penalties see
  M2). `eval_connectivity_summary()` equals `sum(c * outer(x, x))`.
  Three-zone `sf` problem with `NA` costs in one zone: cost, n and feature
  representation (overall and per zone, against `exact_extract()` sums)
  match; target coverage all met.
- **`eval_objective_summary()` against the solver objective**: equal for
  single and multi-zone, binary and proportion, with boundary penalties.
- **Replacement cost and rarity weighted richness** against brute force on
  a six-unit min set problem (`m_importance_checks.R`): identical.
- **Marxan boundary conversion**: diagonal = self boundary + shared edges
  (`R/marxan_boundary_data_to_matrix.R:97`), so with `edge_factor = 1`
  the penalty equals Marxan's boundary (self boundary of selected units
  plus edges to unselected ones) (`m_marxan_bound.R` part b).
- **`puvspr.dat` order**: shuffling the rows gives the same rij matrix
  (`m_marxan_import.R` case d). Status codes: 2 locks in, 3 locks out, 1
  is ignored as documented; values outside 0 to 3 are rejected.
- **Weighted sum sign handling** (`R/add_wtd_sum_approach.R:274-307`):
  min objectives are negated and the problem maximized; weights are
  normalized by their sum, matching the documented formula.
- **`approach_rel_tol_matrix()`**: produces the documented grid and the
  descending-order filter.
- **K1 and K13 hand-overs**: see below.

## Handed to area 4: dispositions

| item | from | disposition |
| --- | --- | --- |
| P5 tolerance sign pattern in the reference point approach | area 1 | Not present. It calls `solve_multiobj()` with `rel_tol = 0`, so the multiplicative factor is 1 whatever the sign. Its `best`/`worst` and clamping use `abs()`. (It has M1 instead.) |
| P5 pattern in the weighted sum approach | area 1 | Not present: no tolerance; signs handled by negating min objectives. |
| P5 pattern in `calibrate_cohon_penalty()` | area 1 | Not present: the extra rows use the optimum itself as rhs (`R/calibrate_cohon_penalty.R:311`, `:360`), no relative tolerance. It inherits C1 through `remove_last_linear_constraint()` and has M4. |
| replacement and rare richness importance both 0.505 | area 1 | Explained, not a bug in either method: with `rescale = TRUE`, `rescale()` returns the midpoint of `c(0.01, 1)`, 0.505, when all nonzero finite scores are equal or there is only one (`R/internal.R:104-105`, `m_importance_checks.R`). In the P10 example both selected units had equal raw scores under both methods. Worth a sentence in the docs, since any solution where every unit is equally important shows 0.505. |
| K13 (line planning units) in `eval_*` | area 3 | Inherited, nothing new: every summary and importance function reads `x$data$rij_matrix` built in `problem()`; none extracts feature data again. |
| K1: does any `eval_*` rebuild the branch matrix | area 3 | No. Only `eval_rank_importance()` reaches the phylogenetic objectives, through `objective = "add_max_phylo_*_objective"` and `extra_args`, and then inherits K1 through the objective. `eval_objective_summary()` on a phylogenetic problem reports the K1-affected value, consistently with the solver. |

## Not finished

- `eval_rank_importance()` was read, not checked against a brute-force
  ranking; `threads > 1` in `eval_replacement_importance()` was not run.
- `eval_ferrier_importance()` output format paths (`sf`, `data.frame`,
  numeric) were read only; the formula is C12.
- Gurobi's own multi-objective path for the reference point approach
  (`solve_multiobj()` override) was not run.
- Hierarchical approach with a `rel_tol` matrix (several solutions) and
  `which_least_different()` start solutions: read only.
- Marxan asymmetric connectivity (`ASYMMETRICCONNECTIVITY`) was not checked
  against Marxan's definition; M12 items 2 and 3 were not run.
- `print()`, `summary()` and `knit_print()` for multi-objective problems
  were read, not rendered.
- No performance measurement for replacement and rank importance beyond
  the suite timings in area 5.

## Coverage

Read in full (prioritizr `R/` at `e128ed9f`, roxygen skimmed except
formulas and argument docs):

- Summaries: `eval_cost_summary.R`, `eval_n_summary.R`,
  `eval_feature_representation_summary.R`,
  `eval_target_coverage_summary.R`, `eval_boundary_summary.R`,
  `eval_connectivity_summary.R`, `eval_asym_connectivity_summary.R`,
  `eval_objective_summary.R`, `summaries.R`.
- Importance: `eval_replacement_importance.R`,
  `eval_rare_richness_importance.R`, `eval_rank_importance.R`,
  `eval_ferrier_importance.R`, `importance.R`.
- Output helpers: `planning_unit_solution_status.R`,
  `planning_unit_solution_format.R`, `rescale()` in `internal.R`,
  `triplet_dataframe_to_matrix()` in `internal.R`.
- Multi-objective: `MultiConservationProblem-class.R`,
  `MultiObjApproach-class.R`, `multi_problem.R`, `multi_compile.R`,
  `run_multi_presolve_check.R`, `approaches.R`, `add_hier_approach.R`,
  `add_wtd_sum_approach.R`, `add_ref_point_approach.R`,
  `approach_weights_matrix.R`, `approach_rel_tol_matrix.R`,
  `calibrate_cohon_penalty.R`; `Solver-class.R:150-310`
  (`default_solve_multiobj()`, `solve_multiobj()`);
  `solve.R:366-482` (`solve.MultiConservationProblem()`).
- Marxan: `marxan_problem.R`, `read_marxan_parameters.R`,
  `read_marxan_data.R`, `validate_marxan_data.R`,
  `marxan_boundary_data_to_matrix.R`,
  `marxan_connectivity_data_to_matrix.R`; bundled
  `inst/extdata/marxan` files.
- Printing: `print.R`, `summary.R`, `knit_print.R`.

C++ read: `rcpp_convert_ref_point_method.cpp`,
`rcpp_compile_multi_obj_problem.cpp:1-200`, `rcpp_asym_connectivity.cpp`.

Also consulted: `add_boundary_penalties.R:440-500` (M2),
`ConservationProblem-class.R:1000-1137` (clone and remove methods),
`problem.R:840-860` (rij data frame), and the tests
`test_add_ref_point_approach.R` and `test_eval_target_coverage_summary.R`
for the cases they cover.
