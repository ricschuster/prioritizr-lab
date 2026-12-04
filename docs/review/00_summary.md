# 00 Code review summary

Summary of workstream 1 (`docs/design/01_code_review_plan.md`). It ranks
the findings of the five area reviews and proposes which become upstream
issues in prioritizr. It does not repeat the findings; each line cites an
ID, and the area file holds the `file:line`, reproduction and fix
direction.

- **Target**: prioritizr `main` at commit `e128ed9f` (2026-12-01, package
  version 9.0.1.2). All IDs refer to that commit.
- **Date**: 2026-12-04.
- **Environment**: R 4.6.1 on WSL2 (Ubuntu), 16 cores, 15 GB RAM; clean
  install of `e128ed9f`. Solvers: gurobi 13.0.3, highs 1.14.0.2, rcbc
  0.1.0.9003, cplexAPI 1.4.0, Rsymphony 0.1.33, lpsymphony 1.40.0; scip
  1.10.1-1 only for area 1 (area 5 ran without it). terra 1.9.50, sf
  1.1.3, exactextractr 0.10.1, Matrix 1.7.6.
- **Reproduction scripts**: `repro/<area>/` next to each area file.

| area | file | IDs | findings |
| --- | --- | --- | --- |
| 1 Core pipeline | [01_core_pipeline.md](01_core_pipeline.md) | P1 to P18 | 18 |
| 2 C++ core | [02_cpp_core.md](02_cpp_core.md) | C1 to C15 | 15 |
| 3 Problem components | [03_components.md](03_components.md) | K1 to K18 | 18 |
| 4 Outputs and multi-objective | [04_outputs_multi.md](04_outputs_multi.md) | M1 to M15 | 15 |
| 5 Tests and package health | [05_tests_health.md](05_tests_health.md) | T1 to T10 | 10 |
| total | | | 76 |

All area files were merged into `main` on 2026-12-04 (PRs #6 to #10).

An independent spot check of 12 randomly drawn findings is in
[06_spot_check.md](06_spot_check.md): all 12 behaviours were real, 3
overstated their severity or scope (K8, T3, P15). The titles,
severities and likely consequences below were softened afterwards to
describe observed behaviour rather than verdicts.

A second check, of the other 12 tier 1 findings and every finding behind
a "Jeff first" issue, is in [07_verification.md](07_verification.md):
none of the 32 failed outright, 20 hold as stated, 8 overstate, and 4 are
real but plausibly intended (P7, C11, C8, T2). Its corrections are applied
below; rows it changed say "(07)".

## Overview

The dominant pattern is not crashes but **results that appear wrong and
come without a warning**: in 18 findings the solution or the reported
numbers on valid, plausible input do not match what the documentation or
the formulation leads us to expect (tier 1), and 14 more do so on
narrower input (zero-valued features, negative data, non-`>=` targets).
None of this is yet agreed by a maintainer to be a bug. They cluster in
a few places: data that two code paths assume to be the same (boundary
cache M2, tip order K1, row counts C1 family, raster edge lengths K5),
solver wrappers that each judge "found a solution" differently (P2, P7),
helper functions that change the user's problem through shared R6
objects (M4, M5), and formulations that appear valid only for the cases the
tests cover (C9, C10, M1). Area 5 suggests why tests did not catch them:
the suite passes cleanly (12,032 expectations, 0 failures) but its
compile tests mostly re-derive the code's own formulas, the penalty
tests check only properties of the solution, and no test checks
optimality against brute force (T3). Every C-series correctness finding
sits on a path the tests run (C7 only partly).

The rest is a long tail of edge-case errors, unclear messages and
documentation drift, a handful of clear performance wins (above all the
full `gc()` before every solve, T4), and copied validation and wrapper
code that let the same slip happen several times (K8/K10, P17).

Status: 66 findings reproduced by running code, 9 read in the code only
(C4, C12, P17, P18, K18, M14, T2, T3, T8), 1 not reproduced (C5). C12 is
shown by algebra but not against the reference method (07). A few
reproduced findings contain sub-items that were not reproduced (P17
portfolio validity). C9 for feature contiguity, K12's RLE A3 threshold
(against the IUCN criteria v2.2) and M12 item 2 were reproduced in 07; T2's
macOS CI item and K18 item 7 did not hold and are removed.

## Ranked findings

Tiers: (1) apparently wrong results, without a warning, on valid,
plausible input; (2) apparently wrong results or crashes on narrower or
edge-case input; (3) risks; (4) performance; (5) maintainability, docs
and tests. Within a tier, ordered by how many users are likely to hit
it. **D** marks findings that need a maintainer decision before a fix
(possibly intended behaviour, or a choice between fixes).

Wording (see `docs/decisions/0002-no-bug-label-without-maintainer.md`):
nothing here is called a bug until a prioritizr maintainer agrees it is
one. Severity "suspected bug" means the behaviour looks wrong to us
against the documentation or the formulation; "suspected bug or intended"
means it may well be deliberate. Status says what we did, not whether the
behaviour is wrong: "reproduced" = the behaviour was shown by running
code; "read" = seen in the code only; "not reproduced" = not shown.

"Likely consequence" is speculation about what the finding, if it is a
bug, could mean for users and for conservation plans built with
prioritizr. It extrapolates from the failure scenario in the area file;
nobody has checked real analyses or user reports for these effects.
Treat it as a guide to how much each finding matters, not as a finding
in itself.

### Tier 1: apparently wrong results, without a warning, on valid, plausible input (18)

| rank | ID | finding | severity | likely consequence (speculative) | status | area |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | M2 | `eval_boundary_summary()` and `add_boundary_penalties()` cache different boundary matrices under one key; order of calls changes the summary or the solution | suspected bug | Boundary summaries could report lengths on a different scale depending on call order, and a script that calls the summary before solving could get a different solution from the same script run the other way round | reproduced | 04 |
| 2 | P2 | Time limit hit with no incumbent: highs, Rsymphony, lpsymphony and cbc return an empty or target-missing "solution" | suspected bug | With a time limit and no feasible solution found, users of these solvers could map an empty or target-missing result as if it were a plan; the status attribute is the only sign | reproduced | 01 |
| 3 | P7 | highs wrapper drops constraint and objective coefficients below 1e-6 without a message (rounding deliberate; no message) **D** (07) | suspected bug or intended | With highs, costs below 1e-6 are treated as free (65 units at 4 times the cost of gurobi's plan in the check), and a feature with only tiny values is reported as an impossible target; other solvers also miss such targets within tolerance | reproduced | 01 |
| 4 | K5 | Raster `boundary_matrix()` swaps horizontal and vertical edge lengths for non-square cells | suspected bug | On rasters with non-square cells (for example unprojected data), boundary penalties and raster connectivity could favour clumping along the other axis, more so where cells are far from square | reproduced | 03 |
| 5 | K1 | Phylogenetic objectives appear to match features to other tips unless the tree lists tips in feature order | suspected bug | When tips are not in feature order, a phylogenetic prioritization could favour different species than intended while reporting a plausible objective value | reproduced | 03 |
| 6 | M4 | `calibrate_cohon_penalty()` sets the user's penalty to 1 | suspected bug | Solving the same problem object again after calibration could use a penalty of 1 instead of the user's value; the documented example, which builds a new problem, is not affected | reproduced | 04 |
| 7 | K4 | `adjacency_matrix()` on multi-layer rasters drops units that are `NA` in any zone | suspected bug | Multi-zone raster problems that use `NA` to rule out a zone in some cells could lose neighbour links for those cells, which affects contiguity and neighbour constraints and penalties around them | reproduced | 03 |
| 8 | C9 | Contiguity constraints appear to exclude some connected solutions (one-way arcs) **D** | suspected bug | If confirmed, connected plans could cost more than necessary, mainly for long or irregular shapes, and some problems with locked-in units could be reported infeasible | reproduced | 02 |
| 9 | C11 | Asymmetric connectivity formula leaves out the diagonal, which the inherited "Data format" section and the tests treat as a desirability weight (07) | docs | Users who read only the formula would not expect self-recruitment values to reward a unit; the behaviour itself matches the data format docs | reproduced | 02 |
| 10 | M7 | Marxan import rejects the `spec.dat` `target` column (asks for `amount`); with `prop` plus `target`, `target` is dropped without a message, as the Marxan manual says Marxan does (07) | suspected bug (Marxan compatibility) | Marxan projects that use absolute targets fail to import with a clear error until the column is renamed; files with both columns lose `target` values without a warning | reproduced | 04 |
| 11 | K2 | A zero penalty in one zone switches off linear and cost penalties in every zone | suspected bug | In a multi-zone plan, setting one zone's penalty to 0 removes linear or cost penalties from all zones, without a message | reproduced | 03 |
| 12 | C3 | Cuts portfolio cut forbids far more than the previous solution (coefficients 2/0, not 1/-1) **D** | suspected bug | If the stronger cut is not intended, portfolio alternatives differ more from the optimum than necessary, which could affect selection frequencies computed from them | reproduced | 02 |
| 13 | P4 | Gurobi hierarchical solve appears to apply `rel_tol` by input order, not priority order, when `priority` is not input order | suspected bug | Gurobi users who set a custom `priority` could get different trade-offs from the ones requested, and different results from other solvers | reproduced | 01 |
| 14 | M1 | Reference point approach: minimax stage has no effect (row sense `<=` instead of `>=`) | suspected bug | Reference point solutions could be less balanced across objectives than the method intends | reproduced | 04 |
| 15 | C12 | Ferrier score standard deviation is not a standard deviation (misplaced parenthesis, shown by algebra) **D** (07) | suspected bug | Ferrier scores about 25 times smaller than with a population SD in the check; unit rankings change little (Spearman 0.96 to 0.999), per-feature contributions change a lot; reference formula still not found | read | 02 |
| 16 | K8 | `spec_interp_absolute_targets()`: a numeric `NA` cap drops the common absolute target; a logical `NA` cap errors | suspected bug | Users who disable the cap with a numeric `NA` get lower targets for common features (46 instead of 500 in the example); with a logical `NA`, the form the docs suggest, they get an internal error | reproduced | 03 |
| 17 | K13 | Line planning units get zero for a feature if they cross one `NA` cell | suspected bug | Line planning units (for example river reaches) that cross one `NA` cell could lose a feature entirely | reproduced | 03 |
| 18 | P1 | Serial shuffle portfolio solves any global `x_list` object instead of the user's problem | suspected bug | Rare: a session that has an object called `x_list` could return another problem's solution | reproduced | 01 |

### Tier 2: apparently wrong results or crashes on narrower or edge-case input (29)

| rank | ID | finding | severity | likely consequence (speculative) | status | area |
| --- | --- | --- | --- | --- | --- | --- |
| 19 | P9 | `solve()` fails when planning unit data already have a `solution_1` column | suspected bug | Scenario workflows that feed solved outputs back in crash after the solve has finished, wasting the solve time; no wrong result | reproduced | 01 |
| 20 | M5 | `eval_objective_summary()` changes the gap and the constituent problems' solver | suspected bug | After one summary call, later solves of the same object can run with a near-zero gap (minutes become hours) or with a different solver, so results and run times depend on call history | reproduced | 04 |
| 21 | P3 | The `objbound` attribute is a copy of `gap` | suspected bug | Anyone reporting the optimality bound (for example in a paper) reports the gap instead, and comparing objective with bound suggests a far larger or smaller gap than the real one | reproduced | 01 |
| 22 | C10 | Budget-limited objectives turn `=` and `<=` targets into hard constraints **D** | suspected bug | Users who set upper limits or exact amounts (for example a cap on one habitat) in max n targets met, shortfall or phylo objectives get empty or degenerate plans, while the limit is counted as met | reproduced | 02 |
| 23 | M3 | `eval_target_coverage_summary()` reports unmet `=` targets as met | suspected bug | Target coverage tables report exact (`=`) targets as met when they are far short, so reports overstate what a plan achieves | reproduced | 04 |
| 24 | C2 | Expanded formulation offsets objective rows from the last `A_i`; zero-valued last feature shifts rows | suspected bug | With the expanded formulation (chosen automatically for feature contiguity) and one all-zero feature, the solver reports all targets met (shortfall 0) for a plan that misses them | reproduced | 02 |
| 25 | C1 | Appending or removing a constraint uses the last `A_i`, not the row count (hierarchical, Cohon) | suspected bug | Hierarchical or Cohon runs with an all-zero feature or objective drop the tolerance row, so the higher-priority objective ends up far worse than allowed and calibrated penalties are wrong | reproduced | 02 |
| 26 | K7 | Contiguity constraints force a selected unit in every constrained zone **D** | suspected bug or intended | Multi-zone contiguity becomes infeasible when one zone is not needed, or forces an unneeded unit into every zone, adding cost | reproduced | 03 |
| 27 | C8 | `clamp = TRUE` drops the neighbor requirement for locked-in units; intended (`NEWS.md:411-416`) but not in the `clamp` help text (07) | docs | Locked-in areas (often existing protected areas) are exempt from the neighbour rule, so plans can contain isolated locked-in units; users who read only the help page will not expect it | reproduced | 02 |
| 28 | K3 | Manual locked and bounded constraints accept values outside decision bounds and duplicate rows **D** (semicontinuous) | suspected bug | A slip in locked or bounded constraint data (status 2, a duplicated row) can count a unit twice, meeting targets on paper only, or silently undo an intended lock | reproduced | 03 |
| 29 | P5 | Hierarchical tolerance tightens instead of relaxing for negative objective values | suspected bug | Hierarchical problems with negative objective values are reported infeasible by highs and cbc but solve with gurobi, with a message that points at targets rather than the tolerance | reproduced | 01 |
| 30 | C6 | Cost constraints silently dropped when costs sum to zero or less | suspected bug | With negative or mixed-sign costs (for example net benefit) the budget constraint can vanish, so the plan breaks the budget without any message | reproduced | 02 |
| 31 | C7 | Knapsack boundary penalties accept a negative penalty when `data = NULL` | suspected bug | A negative boundary penalty (for example to spread selections) with the knapsack method gives an unexpected plan and objective | reproduced | 02 |
| 32 | P6 | Gurobi pool gaps divide by the bound; negative bounds mark every pool solution OPTIMAL | suspected bug | With negative objectives every gurobi pool solution is labelled OPTIMAL, so users may treat clearly worse alternatives as equally good | reproduced | 01 |
| 33 | K15 | `add_linear_constraints()` rejects feasible constraints with mixed-sign data | suspected bug | Constraints on mixed-sign data (for example net carbon) are rejected; negating the data is a workaround | reproduced | 03 |
| 34 | M6 | `add_ref_point_approach()` rejects argument combinations its docs allow | suspected bug | Documented ways to call the reference point approach fail with internal errors, so users may fall back to defaults | reproduced | 04 |
| 35 | P10 | Numeric planning units: importance scores give `n_total` for `NA`-cost units | suspected bug | With numeric planning units and `NA` costs, the second unit's importance is reported as the number of units, so a non-planning unit can appear to be the most important one | reproduced | 01 |
| 36 | K6 | Raster `boundary_matrix()` fails on single-row or single-column rasters | suspected bug | Single-row or single-column rasters (transects, river reaches) cannot use boundary penalties or raster connectivity; an error, not a wrong result | reproduced | 03 |
| 37 | M8 | Boundary and connectivity data frames with one shared edge fail; columns read by position | suspected bug | Tiny boundary files with one shared edge fail, and a data frame with reordered columns could be read wrongly and silently when boundaries are integers | reproduced | 04 |
| 38 | M15 | `eval_boundary_summary()` fails on `multi_problem()` | suspected bug | An error on multi-objective problems; users cannot get the boundary summary there, but nothing is wrong | reproduced | 04 |
| 39 | P8 | scip wrapper appears to report maximization objectives with the opposite sign | suspected bug | scip users of maximization objectives see a negative objective, and anything built on it (hierarchical rhs, Cohon calibration) goes wrong; few users today | reproduced | 01 |
| 40 | K9 | `spec_rl_ecosystem_targets()` rejects `criterion_a = "A2b"` | suspected bug | Red List of Ecosystems targets under criterion A2b cannot be set; an error with a confusing message | reproduced | 03 |
| 41 | K10 | `spec_rule_targets()` cannot disable the cap with `NA` as documented | suspected bug | The cap on rule-based targets cannot be switched off as documented; users must use a very large cap instead | reproduced | 03 |
| 42 | P12 | Parallel shuffle portfolio rejects problems with an empty last row | suspected bug | Parallel shuffle portfolios fail on problems the serial path solves; an error that pushes users back to slower serial runs | reproduced | 01 |
| 43 | P13 | Single `feature_units` string recycled by zones, not features | suspected bug | A confusing error for multi-zone problems with one units string; easy to work around | reproduced | 01 |
| 44 | C13 | Min penalties dummy constraint lands on the first target row | suspected bug | An impossible target (on a feature with no data anywhere) is "solved" and a plan is returned, so the user believes the target is met | reproduced | 02 |
| 45 | P11 | `solve()` on a multi-objective problem without an approach: "attempt to apply non-function" (`appraoch` typo) | suspected bug | A cryptic error instead of "needs an approach"; time lost, no wrong result | reproduced | 01 |
| 46 | M9 | Two error paths pass a function as `call`; users see an rlang error | suspected bug | Validation errors are replaced by an rlang message about `call`, so users cannot tell what is wrong with their input | reproduced | 04 |
| 47 | T1 | `add_loglinear_targets()` stub defined twice; `add_max_features_objective()` gone | suspected bug | Users of a removed function are pointed to the wrong replacement or get a bare "could not find function" | reproduced | 05 |

### Tier 3: risks (10)

| rank | ID | finding | severity | likely consequence (speculative) | status | area |
| --- | --- | --- | --- | --- | --- | --- |
| 48 | T3 | Compile tests share formulas with the code; no brute-force optimality tests; penalty tests check only solution properties **D** | risk | Formulation errors in penalty, connectivity and boundary code could pass the tests; objective files are better covered by hand-worked expected solutions (spot check) | read | 05 |
| 49 | T2 | `R CMD check` runs no tests unless `NOT_CRAN=true` (deliberate, for CRAN check time, #251) **D** (07) | risk | Regressions specific to CRAN's platforms are never seen by the tests; all five upstream CI workflows, macOS included, do run them | read | 05 |
| 50 | K17 | `problem()` zero-value checks: absolute 1e-6 tolerance, whole-matrix check for rij inputs | risk | False "only zero values" alarms push users to rescale data needlessly or to ignore warnings; missed all-zero features later show up as infeasible solves or as C13 | reproduced | 03 |
| 51 | K16 | Target functions: internal errors for zones, every character method name fails unless the package is attached, relative targets above 1 (07) | risk | Scripts and packages that call `prioritizr::add_auto_targets(x, "jung")` without `library(prioritizr)` fail with a search-list error; internal-error messages for zones and late infeasibility for relative targets above 1 cost users time | reproduced | 03 |
| 52 | T6 | scip and parallel tests skip in a local `devtools::test()` loop; most highs tests skip on Windows (07) | risk | Upstream CI runs the scip and parallel tests, so the gaps are local development and Windows-specific highs behaviour, which has no recorded reason for the skips | reproduced | 05 |
| 53 | T5 | Slowest tests (Cohon) use `tolerance = 300` and barely check results | risk | A regression in Cohon calibration (for example a penalty off by a factor of 2 or more) would pass the tests | reproduced | 05 |
| 54 | K11 | `spec_wilson_targets()` accepts growth rates that give near-zero targets | risk | The most threatened populations (low growth, high variance) can get near-zero targets without a message | reproduced | 03 |
| 55 | P14 | SYMPHONY binary clamp recycles a logical index over continuous columns | risk | No shown effect today, but SYMPHONY users of hierarchical or warm-started workflows could get wrong constraint values if continuous columns follow the binary ones | reproduced (mechanism) | 01 |
| 56 | M12 | Marxan import: duplicate `puvspr` rows summed silently; tab-separated `input.dat`; zone name check on wrong object | risk | A `puvspr.dat` concatenated twice doubles every feature amount (overstated representation), and a tab-separated `input.dat` can silently run with a boundary penalty of 0 | reproduced (item 1) | 04 |
| 57 | C5 | `std::accumulate` with `int` seed in the multi-objective compiler | risk | Very large multi-objective problems (over 2^31 nonzeros) could crash or compile wrongly; unlikely for most users today | not reproduced | 02 |

### Tier 4: performance (9)

| rank | ID | finding | severity | likely consequence (speculative) | status | area |
| --- | --- | --- | --- | --- | --- | --- |
| 58 | T4 | Every solve runs a full `gc()` via `system.time()`; dominates small solves and the test suite | perf | About 0.4 to 0.8 s lost per solve, multiplied by every solve in portfolios, importance scores, hierarchical and Cohon runs; the test suite takes roughly twice as long as needed, slowing development | reproduced | 05 |
| 59 | P16 | `solve()` re-extracts and reshapes the compiled matrices several times per solve | perf | About 2 s of extra R work per solve at large sizes, multiplied in iterative methods | reproduced | 01 |
| 60 | P15 | `problem()` builds a dense matrix per zone for feature columns | perf | Extra peak memory (about 40% over a sparse build) and up to a few seconds in `problem()` for very large data frame and `sf` inputs (spot check) | reproduced | 01 |
| 61 | C14 | `rcpp_connectivity()` is quadratic in planning units | perf | Connectivity summaries on large multi-zone problems take minutes to hours, so users may skip reporting connectivity | reproduced | 02 |
| 62 | M11 | `eval_rare_richness_importance()` builds dense features x units matrices | perf | The importance method recommended for very large problems runs out of memory on exactly those problems | reproduced | 04 |
| 63 | M10 | `approach_weights_matrix()` keeps equivalent rows; all-zero weights reach the solver | perf, minor suspected bug | Wasted solves in weighted sum and reference point runs; all-zero weights crash the solver with an unclear message | reproduced | 04 |
| 64 | K14 | `rij_matrix()` `memory` argument appears reversed for rasters; `sf` default differs | perf, docs | Users who choose `memory = TRUE` to save memory on big rasters get the opposite and may run out of memory | reproduced | 03 |
| 65 | C4 | Sized constructor reserves 1e6 entries in eleven vectors (and swaps row/column sizes) | perf | About 180 MB of address space per compile, which adds up on small machines and in parallel workers | read | 02 |
| 66 | C15 | `rcpp_branch_matrix()` rescans the edge list per ancestor step | perf | Phylogenetic objectives with unbalanced trees spend minutes building the branch matrix | reproduced | 02 |

### Tier 5: maintainability, docs and tests (10)

| rank | ID | finding | severity | likely consequence (speculative) | status | area |
| --- | --- | --- | --- | --- | --- | --- |
| 67 | K12 | Target method docs disagree with code (Jung, Ward, population size, Wilson); RLE A3 VU threshold 30% in the code, 50% in the IUCN criteria v2.2 **D** (07) | docs; suspected bug (A3) | Methods sections that quote the docs report the wrong thresholds (the code is right for Jung, Ward and the population formulas); ecosystems assessed VU under A3 get higher targets than the published threshold implies | reproduced | 03 |
| 68 | M13 | Docs disagree with code (asym connectivity summary, ref point wording, rare richness sums) (07: item 4 is a code comment) | docs | Users may read the asymmetric connectivity summary as connectivity lost when it is connectivity retained, and report the opposite meaning | reproduced | 04 |
| 69 | P17 | Solver wrappers: duplicated code, inconsistent statuses, gap/bound, checks, shared start state | maintainability | Each fix like P2 needs seven changes, and differing status strings break user scripts that check a solve's status across solvers | read | 01 |
| 70 | K18 | Copied budget and optional-cap validation, dead code across components (07: item 7 removed) | maintainability | Copy-and-paste slips like K8 and K10 will keep recurring | read | 03 |
| 71 | T10 | Plain `R CMD build` fails without scip (and, by reading, gurobi or cplexAPI); CI is unaffected (07) | maintainability | Contributors without these solvers cannot build the package with vignettes using the standard command, which discourages outside contributions | reproduced | 05 |
| 72 | T9 | Exported functions with no or thin tests (deprecated stubs, `add_single_portfolio()`, `knit_print()`) | maintainability | Deprecated stubs, `add_single_portfolio()` and `knit_print()` can break unnoticed | reproduced | 05 |
| 73 | P18 | Dead code and slips in core files (validator, printers, compile defaults) | maintainability | No user-visible effect; costs maintainers reading time | read | 01 |
| 74 | M14 | Duplicated multi-problem summary methods, printers, small slips | maintainability | Mostly no user-visible effect; a small glitch in how multi-objective summaries are drawn | read | 04 |
| 75 | T8 | Unseeded random test data, `solve_fixed_seed()` ignores `seed`, wrong index in a cuts test | maintainability | Test failures that cannot be reproduced waste maintainer time | read | 05 |
| 76 | T7 | Duplicated and mislabelled test names | maintainability | Misleading names in test failure reports | reproduced | 05 |

## Overlaps and clusters

Findings that share a root cause or a fix, and should be fixed together.

1. **Row count taken from the last `A_i`** (C1, C2, C13, P12, P18
   validator items). C++ uses `max(A_i) + 1` or `A_i.back()` where it
   means `_rhs.size()`, and the R validator encodes the same assumption.
   Triggered by an all-zero feature or objective, which `problem()` does
   not always warn about (K17 item 2). One PR in C++ plus the validator,
   with zero-feature fixtures added to the compile tests.
2. **Sign assumptions** (P5, P6, C6, C7, K15, C10 third case). Code
   assumes values are nonnegative: multiplicative tolerances, signed sums
   used as "is there anything", guards that only run with `data`. Fix with
   `abs()` or "any nonzero" tests; add negative-cost and negative-data
   fixtures (T3).
3. **Absolute 1e-6 thresholds** (P7, K17 item 1, K18 boundary rounding).
   The same magnitude cut-off in three places, each a problem for data in
   coarse units. Remove or make relative together.
4. **Solver wrapper inconsistency** (P2, P3, P6, P7, P8, P14, P17, T4,
   T6 scip coverage). Seven wrappers hand-build the same steps and each
   has drifted. Fix P2, P3, P7, P8 as small PRs now; a shared helper
   layer (row bounds, start padding, timing without `gc()`, feasibility
   check, status normalisation) then prevents recurrence and is natural
   workstream 2 work alongside T4.
5. **Shared R6 state after `clone(deep = TRUE)`** (M4, M5, P17 shared
   start state; M2 is made worse because cached data is copied on clone).
   R6 deep clones do not copy R6 objects in list fields. A
   `ConservationProblem` deep-clone method fixes M4, M5 and P17 in one
   place.
6. **Hierarchical and multi-objective tolerances** (P4, P5, C1, M1, M6,
   M10, P11). Hierarchical code is affected by tolerance order (P4), sign
   (P5) and row appends (C1); reference point by M1, M6, M10. Fix C1
   first, then the approaches, with one oracle test per approach.
7. **Copied validation in `spec_*` targets** (K8, K10, K18, plus K9, K11,
   K16 and K12 in the same files). Eight copies of the optional-`NA` cap
   handling, two of them apparently slipped. One helper and one test per optional
   argument.
8. **Contiguity formulation** (C9, K7). Same C++ rows; one decides which
   connected sets are allowed, the other the empty set. One ADR and one
   new formulation, also covering feature contiguity.
9. **Raster spatial helpers** (K4, K5, K6, K13, K14). Raster code paths
   that disagree with the `sf` path or with each other (NA rule, edge
   lengths, empty adjacency, line extraction, `memory` meaning). Each is a
   small fix; test each raster helper against its `sf` equivalent.
10. **Boundary data handling** (M2, M15, M8, K18 rounding). The boundary
    cache key, the multi-problem path and the triplet conversion; fix M2
    and M15 together in `eval_boundary_summary()`.
11. **Error plumbing** (M9, P11, K16 `get_target_method()`, T1). Wrong
    `call` objects, a typo and a misnamed stub; all give users an unhelpful
    message. One small PR, plus a lint for `call = call`.
12. **Tests that did not catch these findings** (T3 against C1 to C3, C6 to C13, K1,
    M1, M3; T5). T3's table maps each C finding to the test that ran the
    path. Every correctness fix above should land with a test that would
    have failed before; brute-force oracle tests on 6 to 10 unit problems
    would also seed the `bench/` regression set.

## Proposed upstream issues

One issue per root cause or cluster. Ordered by priority. **Jeff first**
marks issues to raise with Jeff Hanson before filing or fixing, because
the behaviour may be intended or the fix needs a design decision.
Nothing is filed without Richard's say-so (`CLAUDE.md`). Filed issues
describe the observed behaviour and the reproduction, and ask whether it
is intended; they do not call it a bug. The titles below describe
behaviour in that spirit.

| # | proposed title | findings | why it matters | fix direction | Jeff first |
| --- | --- | --- | --- | --- | --- |
| 1 | Solvers return a non-solution when the time limit is hit without an incumbent | P2 (+ P17 portfolio validity item) | large problems with a time limit get an empty or target-missing result formatted as a solution | per wrapper, return `NULL` unless the solver reports a feasible point; add a solver-independent feasibility check in `solve()` | |
| 2 | `eval_boundary_summary()` and boundary penalties share a cache key | M2, M15 (+ 07 lead: `data.frame` data rejected) | summary off by `1 / max(boundary)` and penalties change with call order; `data.frame` data rejected | separate keys, penalty rescales its own copy; handle `multi_problem()` and `data.frame` data | |
| 3 | Absolute 1e-6 thresholds: highs drops small coefficients, `problem()` zero checks | P7, K17 | features in coarse units vanish under highs or trigger false warnings; all-zero features in rij inputs go unnoticed | remove or make thresholds relative; one per-feature zero check for every `problem()` method | |
| 4 | Raster `boundary_matrix()`: non-square cells and single-row rasters | K5, K6 | boundary penalties and connectivity affected on unprojected rasters; transects error | swap `xres`/`yres` assignment; build data frames with `rep()`; test against `sf` | |
| 5 | Phylogenetic objectives match tips in the reverse direction | K1 | when a tree's tips are not in feature order, features get another species' branches | `match(feature_names, tip.label)` in three places; 3-cycle test | |
| 6 | Helper functions modify the user's problem through shared R6 objects | M4, M5, P17 (shared start state) | calibration and summaries change later solves without a message | deep-clone list fields before modifying; or a `ConservationProblem` deep-clone method | |
| 7 | Multi-zone edge cases: zero penalty, `NA` in one zone, `feature_units` | K2, K4, P13 | zone-specific `0` or `NA` disables penalties or neighbours everywhere | `any(abs(p) > 1e-50)`; `terra::allNA()` rule; recycle by features | |
| 8 | Empty constraint rows: row index taken from the last `A_i` | C1, C2, C13, P12, P18 (validator) | an all-zero feature or objective drops or misplaces constraints | use the row count everywhere in C++; relax the R validator; zero-feature tests | |
| 9 | Hierarchical approach tolerances: gurobi order and negative values | P4, P5 | results differ by solver and can be falsely infeasible | map `rel_tol` by solve order; use `abs(value)` for the degradation | |
| 10 | Reference point approach: minimax stage, arguments, duplicate weights | M1, M6, M10, M13 (ref point text) | the documented first stage does nothing; documented argument combinations fail | `>=` on the `max` rows; derive rows from `weights` or `ref_points`; dedupe normalised weights | |
| 11 | Marxan import: `target` column, single-edge bound data, duplicates | M7, M8, M12 | standard Marxan `spec.dat` with `target` fails to import; reordered or single-edge bound data fail or are misread | accept `target` as an alias of `amount`, warn when `prop` overrides it (Marxan's documented rule); `drop = FALSE`; read columns by name; warn on duplicates | yes (accept `target`?) |
| 12 | Solver attributes: `objbound`, gurobi pool gaps, scip max sign | P3, P6, P8 | reported bound, gap, status and objective are wrong | `"objbound"`; divide by `abs(objval)`; negate scip `objval` for max | |
| 13 | Serial shuffle portfolio picks up a global `x_list` | P1 | another problem's solution is returned without warning | pass the branch flag or list explicitly | |
| 14 | Negative data: cost constraints, knapsack penalty guard, linear constraint check | C6, C7, K15 | constraints dropped, wrong objective, or feasible constraints rejected | test for nonzero instead of signed sums; move positivity guards out of the `data` branch | |
| 15 | Locked and bounded constraints accept out-of-range values | K3 | units "selected" twice or fixed at negative values | check `status`/`lower`/`upper` against decision bounds at compile time; reject duplicates | yes (semicontinuous "locked in") |
| 16 | Targets with sense `=` or `<=` in budget-limited objectives and summaries | C10, M3, M13 (comment) | non-`>=` targets become hard constraints; unmet `=` targets reported as met | reject non-`>=` senses (or add a sound indicator formulation); `abs()` in the summary | yes (reject or reformulate) |
| 17 | `spec_*` target methods: optional `NA` arguments, `A2b`, Wilson range, RLE A3, messages, docs | K8, K9, K10, K11, K12, K16, K18 (cap helper) | documented options fail or silently change targets; A3 VU threshold differs from IUCN; method names fail without an attached package | one `normalize_optional_number()` helper; range checks; A3 VU 50%; `exists(..., asNamespace("prioritizr"))`; correct docs | yes (K12: Jung uplift; A3 confirmed against IUCN v2.2) |
| 18 | `rij_matrix()`: line units and the `memory` argument | K13, K14 | lines lose a feature on one `NA` cell; `memory = TRUE` uses more memory | `na.rm = TRUE` for lines; swap the raster condition; `memory = NA` in `sf` | |
| 19 | Small output and message issues | P9, P10, P11, M9, T1 | errors after a finished solve, wrong importance values, misleading messages | unique column names; `rep(NA_real_, n)`; fix typo, `call` args and stub name | |
| 20 | Contiguity constraints: one-way arcs and the empty set | C9, K7 | cheaper connected solutions are excluded; every zone must be used | new connectivity formulation (single-commodity flow or Önal and Briers with a root), via an ADR | yes (design, ADR) |
| 21 | Cuts portfolio cut is not the canonical no-good cut | C3 | portfolio solutions differ far more than documented | `2x - 1` coefficients on planning unit columns, rounded | yes (intent) |
| 22 | Asymmetric connectivity docs: formula and diagonal, summary text | C11, M13 (summary text) | the formula leaves out the diagonal weight that the data format docs and tests use; the summary docs describe a different sum from the one computed | add the diagonal term to the formula; correct the summary description | |
| 23 | Neighbor constraint `clamp` help text | C8 | `clamp = TRUE` exempts locked-in and locked-out units (`NEWS.md:411-416`) but the help page does not say so | document it in `@param clamp`; add a test with a locked-in unit | |
| 24 | Ferrier score standard deviation | C12 | the expression is not a standard deviation; scores about 25 times smaller, rankings change little | confirm formula against C-Plan / Ferrier et al. (2000); fix C++ and test helper together | yes (reference formula) |
| 25 | Oracle tests: brute-force optimality and documented formulas | T3, T5 | 11 C-series findings passed tests that ran their code | small brute-force tests per objective, zero and negative fixtures, helpers from documented formulas | yes (test strategy) |
| 26 | Test and build infrastructure | T2, T6, T7, T8, T9, T10 | CRAN and plain `R CMD check` run no tests; parallel tests skip locally; highs barely tested on Windows; plain build needs scip | narrow the `NOT_CRAN` gate; make the parallel skip visible; guard vignette solver chunks; tidy names and seeds | yes (T2 CRAN gate) |
| 27 | Maintainability: solver helper layer and dead code | P17, P14, P18, K18, M14, C5 | the same slips recur across copies | shared wrapper helpers (with workstream 2); remove dead code; `size_t` seed | |

Performance findings (T4, P15, P16, C14, M11, M10, K14, C4, C15) are not
listed as issues: they go through workstream 2 as benchmarked PRs (see
below). A single tracking issue upstream is optional.

**Raise with Jeff first**: 11, 15, 16, 17, 20, 21, 24, 25, 26. Of these,
20 (C9, K7) needs a new formulation and an ADR in `docs/decisions/`; 21
and 24 are "is this intended?" questions with short fixes either way; 25
and 26 change how the project tests. 22 and 23 were "is this intended?"
questions until 07 found the answers in the docs and `NEWS.md`; they are
now documentation fixes.

## Workstream 2 candidates

Ranked by expected payoff. Each change must pass the `bench/` regression
set: compiled problems and objective values unchanged (project brief,
design principle 1). Times are from the area files.

| rank | ID | change | measured | notes |
| --- | --- | --- | --- | --- |
| 1 | T4 | `system.time(..., gcFirst = FALSE)` in every wrapper | 0.4 to 0.8 s `gc()` per solve; four test files 129.7 s to 39.0 s (70%); suite likely well under half of 27 min | solutions unchanged, only the `runtime` attribute shifts; multiplies through portfolios, importance, hierarchical and Cohon |
| 2 | C14 | single pass over nonzeros in `rcpp_connectivity()` | 40,000 units: 38.8 s to < 0.01 s | quadratic today; called per zone pair |
| 3 | M11 | sparse rare-richness importance | 200,000 x 300: 8.9 s and 1.6 GB to 0.05 s | docs recommend it for > 100,000 units |
| 4 | P16 | reuse extracted matrices; keep the solver model between iterations | about 2 s R work per solve at 638k rows | pays off in portfolios, replacement and rank importance, hierarchical and Cohon; do after T4 and the P17 helper layer |
| 5 | C15 | parent-edge index in `rcpp_branch_matrix()` | caterpillar trees: 8,000 tips 61 s; random trees 0.08 s | only unbalanced trees |
| 6 | P15 | sparse per-zone rij build in `problem()` | 1,000,000 x 50: dense step 0.5 to 2.3 s slower and about 0.5 GB more peak memory than a sparse build (spot check; the earlier 5.9 s to 0.5 s compared the whole `problem()` call with the rij build alone) | data.frame and `sf` feature columns; lower payoff than first ranked |
| 7 | M10 | dedupe weight rows on normalised weights | 3 problems: 21 of 112 solves wasted | changes the number of solutions returned, so check with Jeff and in `bench/` |
| 8 | C4 | size reserves from the problem, fix the row/column swap | about 180 MB address space per `compile()` | no result change |
| 9 | K14 | fix `memory` meaning in `rij_matrix()` | not measured | mainly a docs/behaviour fix |

Unmeasured candidates noted by areas 3 and 4: the 4-D dense `array` path
of `add_connectivity_penalties()` and `add_separation_constraints()`, the
per-row loop in `target_optimization_format()`, repeated
`branch_matrix()` builds in the phylo objectives, `boundary_matrix.sf()`
on large polygon sets, and `eval_objective_summary()` solving where the
objective could be read from `obj`.

The oracle tests proposed in T3 are small and exact, and are good
regression cases for `bench/` alongside the realistic-size problems.

## Open questions for maintainers

1. C9, K7: is a sound contiguity formulation wanted, at what solve-time
   cost, and should "every zone must be used" stay?
2. C3: was the stronger cut in the cuts portfolio intended for diversity?
3. C11: answered (07): the diagonal is a documented weight; should the
   formula show it?
4. C8: answered (07): intended, per `NEWS.md`; should the `clamp` help
   text say so?
5. C12: what standard deviation did the original Ferrier/C-Plan method
   use? (Also Brandon Edwards, author of the R reference.)
6. C10: reject non-`>=` targets for budget-limited objectives, or
   reformulate?
7. K12: is the Jung uplift multiplicative (77%) or additive (80%)? The
   RLE A3 VU threshold is 50% in the IUCN criteria v2.2 (07); is 30%
   deliberate?
8. K3: for semicontinuous decisions, should "locked in" mean the upper
   limit rather than 1?
9. M7: the Marxan manual says `prop` takes precedence over `target`
   (07); should prioritizr accept a `target` column, and warn when it is
   overridden?
10. M10: may deduplicating weight rows change the number of solutions an
    approach returns?
11. T2: keep the `NOT_CRAN` gate around the whole suite, or run the 838
    solver-free blocks on CRAN?
12. T3: accept brute-force oracle tests and formula-derived helpers as
    the test standard for objectives and constraints?
13. T6: are the Windows highs skips still needed; can highs join the
    "fast solvers" list?
14. P9: should existing `solution_*` columns be replaced or renamed?

## Coverage gaps of this review

- Line coverage (covr): 98.6% of lines (R 98.4%, C++ 99.4%) are run by
  the suite (see area 5, "Line coverage"). The findings above are on executed
  code, so the gap is in what tests assert (T3, T5), not what they run.
- **Area 1**: CPLEX gap and bound and highs `mip_dual_bound` were not
  wired up to compare with gurobi (P17).
- **Area 2**: C5 not reproduced (needs more than 2^31 nonzeros); C9 for
  `add_feature_contiguity_constraints()` by reading only.
- **Area 3**: not read in full: `add_feature_contiguity_constraints.R`,
  `add_neighbor_constraints.R`, `add_neighbor_penalties.R`,
  `add_xor_constraints.R`, `add_separation_constraints.R` past
  validation, `add_asym_connectivity_penalties.R`, most of
  `add_connectivity_penalties.R`, the two `marxan_*_data_to_matrix.R`
  files, `zones.R`, most `standalone-assertions_*.R`. Not run: proportion
  decisions with contiguity or neighbour constraints; `fast_extract()`
  against `exactextractr`, points, CRS mismatch paths. No performance
  measured. K12 thresholds not checked against the papers.
- **Area 4**: `eval_rank_importance()` not checked against brute force;
  `threads > 1` replacement importance, Ferrier output formats, gurobi's
  multi-objective path for the reference point approach, hierarchical
  `rel_tol` matrices, Marxan asymmetric connectivity, M12 items 2 and 3,
  and multi-problem printing were read only. No timing of replacement or
  rank importance beyond suite timings.
- **Area 5**: full suite not rerun without the pre-solve `gc()` (T4
  estimate from four files); vignette rebuild and examples under
  `NOT_CRAN=true` not run; scip tests not run (area 1 ran scip only for
  P2 and P8).
