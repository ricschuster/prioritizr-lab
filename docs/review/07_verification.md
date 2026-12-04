# 07 Independent verification of tier 1 and "Jeff first" findings

The spot check (`06_spot_check.md`) tested 12 randomly drawn findings.
Before anything goes to Jeff Hanson, the remaining tier 1 findings and
every finding behind a "raise with Jeff first" issue were tested the same
way. This file reports that check. The corrections it suggests, listed at
the end, were applied to `00_summary.md` and the area files in the same
pull request.

- **Target**: prioritizr at commit `e128ed9f` (9.0.1.2), installed from a
  `git archive` into a separate library.
- **Date**: 2026-12-04.
- **Scripts**: `repro/07_verification/`, one per finding.

## Scope

32 findings, none of them in the spot check sample:

- **Tier 1, the 12 not yet checked**: M2, P2, P7, K5, K4, C9, C11, M7, C3,
  M1, C12, P1.
- **Findings behind the "Jeff first" issues** (11, 15, 16, 17, 20 to 26 in
  `00_summary.md`), the 20 not already covered: M8, M12 (issue 11); K3
  (15); C10, M3, M13 (16); K9, K10, K11, K12, K16, K18 (17); K7 (20); C8
  (23); T2, T6, T7, T8, T9, T10 (26). M7, C9, C3, C11 and C12 are in
  tier 1; K8, T3 and T5 were in the spot check.

Together with the spot check, 44 of the 76 findings have now had an
independent check, including every tier 1 finding and every finding the
review proposes to raise with Jeff.

## Method

Same as the spot check, with two changes:

- **Checker**: for each finding, a fresh Claude agent with no access to
  this repo. It got the finding's title, claimed severity and
  `file:line`. For findings with several items it also got the list of
  claims, without the reasoning or reproduction. It was asked to test the
  claim, not confirm it, and to read docs, inherited roxygen sections,
  tests and `NEWS.md` for signs of intent. Web lookups were allowed only
  where a published source settles the question (Marxan manual, IUCN Red
  List of Ecosystems criteria, Ferrier *et al.* 2000, upstream CI logs).
  Agents ran one at a time, about 30 tool calls each.
- **Review of the checks**: Claude (the session that ran the review)
  reran or reread the evidence behind every verdict that changes the
  review (P7, K5, C9, C11, M7, C3, C12, C8, T2, K16 item 2, the
  `eval_boundary_summary()` lead) and the IUCN A3 threshold, against the
  source PDF.

This is still Claude checking Claude. The checks that turned verdicts
around (C11, C8, T2) did so by finding text the review had missed (an
inherited roxygen section, a `NEWS.md` entry, a CI log), not by a
different reading of the code.

## Results

### Tier 1

| ID | finding (short) | verdict | confidence | how it shows up in the check |
| --- | --- | --- | --- | --- |
| M2 | boundary summary and penalties share a cache key | holds | high | summary before solve: raw matrix (summary 2.3), solve uses raw data (objective 3707.5); solve first: rescaled (summary 4.625, objective 3865.5). `compile()` alone also fills the cache |
| P2 | time limit without an incumbent returns a non-solution | holds | high | 1,000,000 units, `time_limit = 1`: highs 0 units, objective Inf; Rsymphony and lpsymphony status `"228"`, 0 units; all 300 targets unmet. cbc (300,000 units): 73,441 units selected, 140 of 300 targets unmet. No error from any |
| P7 | highs drops coefficients below 1e-6 | real but plausibly intended | medium to high | costs between 6e-7 and 1.2e-6: highs 65 units at true cost 5.3e-5, gurobi 15 units at 1.28e-5. A feature with all values below 1e-6: highs says the targets are impossible, gurobi and cbc also miss the target within tolerance. The rounding is deliberate (code comment, since #250); no message is given |
| K5 | raster `boundary_matrix()` swaps edge lengths for non-square cells | holds | high | cells 1 wide, 10 tall: horizontal neighbours get 1, vertical 10; `sf` gives 10 and 1. The test at `test_boundary_matrix.R:1-17` uses non-square cells but builds its `sf` reference in value order, which is the transpose of cell order and cancels the swap |
| K4 | multi-layer `adjacency_matrix()` drops units `NA` in any layer | holds | high | 1 x 5 raster, zone 1 `NA` at cell 3: adjacency row sums 1 1 0 1 1 (`sf`: 1 2 2 2 1). Contiguity: infeasible; with the correct matrix: solves. Neighbour constraints: no error, cell 3 returned alone (clamp lowers k to 0) |
| C9 | contiguity excludes some connected solutions | holds | high | brute force: 3 units in a line (2, 1, 3), units 2 and 3 locked in: reported infeasible (optimum 3). 3 x 3 grid with a U-shaped optimum of 7: `solve()` returns 102, also with feature contiguity. 60 random 8-unit graphs: 5 costlier than optimal, 1 falsely infeasible, none disconnected |
| C11 | asymmetric connectivity diagonal not in the formula | real but plausibly intended | high | the diagonal is a reward of `p * D_ii` as in the symmetric function. The formula leaves it out, but the inherited "Data format" section says diagonal cells "are treated as weights which indicate that planning units are more desirable", and the tests check it. A documentation inconsistency, not a behaviour question |
| M7 | Marxan `target` column, `prop` plus `target` | holds, overstated | high | a `spec.dat` with `target` fails with a clear error in both interfaces (`amount` is required, which is not a Marxan field). With both `prop` and `target`, `target` is dropped, which is what the Marxan manual says Marxan does: "if both are set then the variable 'prop' will take precedence". No silent result from standard input |
| C3 | cuts portfolio cut forbids too much | holds | high | code comment says "convert 1s to 1 and 0s to -1", code does `*= 2; -= 0`. 10 units: the cut excludes 512 of 1,024 vectors (canonical cut: 1). Five-solution portfolio 16.2, 20.1, 21.5, 22.0, 25.2 against the true next best 16.2, 16.6, 17.8, 17.8, 18.4, identical across highs, gurobi and cbc |
| M1 | reference point minimax stage has no effect | holds | high | 3 units, budget 1, objectives (10, 4, 0) and (0, 4, 10): minimax should pick the balanced unit (max shortfall 0.6); every solver picks an extreme. With the `max` rows flipped to `>=`, stage 1 gives 0.6 and the balanced unit |
| C12 | Ferrier standard deviation may not measure spread | holds (by algebra; reference formula still not found) | high that it is not a standard deviation, medium on intent | the code computes `sqrt(Q - (S^2 / n) / n)`, a population SD with a misplaced parenthesis: (1, 2, 3, 4, 10) gives 10.68 against 3.16; five equal values give 10, not 0, so the zero-spread branches can never fire. Scores are about 25 times smaller than with a population SD; unit rankings change little (Spearman 0.955 to 0.999) but per-feature contributions change a lot. No C-Plan source or Ferrier *et al.* (2000) appendix found online |
| P1 | serial shuffle portfolio finds a global `x_list` | holds | high | a global `x_list` built from the same data with 40% targets: three solutions of cost 8,108 instead of 1,980; parallel mode correct. Rare trigger: other `x_list` values give an error |

### Findings behind the "Jeff first" issues

| ID | issue | verdict | confidence | how it shows up in the check |
| --- | --- | --- | --- | --- |
| M8 | 11 | holds | high | one off-diagonal row: "incorrect number of dimensions" in all six callers. Columns in the order `boundary, id1, id2` with integer values give a silently wrong matrix. Connectivity data frames use a `boundary` column, not `connectivity` |
| M12 | 11 | holds, overstated in part | high (items 1 and 3), medium (2) | duplicates summed (standard `sparseMatrix` behaviour); a tab after `BLM` gives a penalty of 0 instead of 5; a bad zone name errors for 2 or more rows, and is silently misplaced for exactly 1 row |
| K3 | 15 | holds | high | binary decisions, `status = 2`: highs and cbc return a value of 2 (target met on paper), gurobi, CPLEX and SYMPHONY report the targets impossible. Duplicate rows: the last one wins silently, undoing a lock. Semicontinuous decisions with manual status 1 give a value above the upper limit |
| C10 | 16 | holds | high (3 objectives run), medium (phylo, read) | a `<= 3` limit with max n targets met: nothing selected and the limit counted as met; `= 5` with min shortfall: met only from below. Label "suspected bug or intended" is right; the docs list all three senses with no caveat |
| M3 | 16 | holds | high | an `=` target of 2 is reported met with shortfall 0 for holdings of 0, 1 and 2. Both shortfall columns are wrong, not only `met`; the existing test never holds less than an `=` target |
| M13 | 16 | holds, 2 of 4 items overstated | high | item 1: the docs say pairs with one unit selected, the code (and its tests) sum pairs with both selected, 15 against 100 or 1,100. Item 3: the rarity-weighted richness matches neither reading of the docs when some units have `NA` cost. Item 2: "maximizing" is wrong; the "> 0" sentence is wrong rather than unchecked (out-of-range values are clamped). Item 4 is a stale code comment, not user docs |
| K9 | 17 | holds | high | `gsub("2b", "2b", ...)` is a no-op after `toupper()`, so "A2b" in any case fails; all other documented values work. A1 gives the same thresholds, so there is an exact workaround |
| K10 | 17 | holds (low severity) | high | `NA`, `NA_real_`, `NULL` and `Inf` all error; the guard is `!is.null()` where sibling methods use `noNA()`. Loud error, workaround with a large cap |
| K11 | 17 | holds, understated in scope | high | `var = 0.1`: r 0.5 gives a 100% target, r 0.05 gives 0, r 0.04 gives 3e-10, with no message. Small positive `b` with small variance also gives near-zero targets, so a `b > 0` check alone is not enough |
| K12 | 17 | holds | high | Jung 77% against "80%"; Ward 100 km^2 against "100,000 km^2"; population size and Wilson divide where the docs multiply (the code is right in all three). **A3 confirmed**: the IUCN RLE criteria summary sheet v2.2 gives "A3 Historical (since approximately 1750) ≥ 90% ≥ 70% ≥ 50%"; the code uses 30% for VU. All other RLE and species thresholds match |
| K16 | 17 | holds, item 2 understated | high | item 2 is wider than claimed: without `library(prioritizr)`, every character method fails, valid ones too (`prioritizr::add_auto_targets(p, "jung")`: `no item called "package:prioritizr" on the search list`). This affects downstream packages and scripts that use `prioritizr::` |
| K18 | 17 | holds, overstated | high | 6 of 8 items hold (exactly 8 copies of the budget block; the NA-class comment 11 times in 7 files). Item 7 does not hold: integer columns are accepted. Item 8 is a deliberate precision choice, consistent with the summary |
| K7 | 20 | holds (suspected bug or intended) | high | 3 zones, targets only in zone 1: one unit forced into each of zones 2 and 3, cost +20%; zone 3 locked out: infeasible. The rule is per cluster of linked zones, not per zone; a 0 on the diagonal is an undocumented workaround |
| C8 | 23 | real but plausibly intended (documented in NEWS) | high | locked-in unit with `clamp = TRUE` is returned isolated. `NEWS.md:411-416`: `clamp = TRUE` will "not apply this constraint to any locked in or locked out planning units". Only the help page for `clamp` is silent |
| T2 | 26 | item 1 real but plausibly intended; item 2 does not hold; item 3 holds | high | the gate is a deliberate response to CRAN timing (#251, NEWS 7.2.2). The macOS CI job does run tests: `setup-r` exports `NOT_CRAN: true`, and run 46806117969 shows `[ FAIL 0 \| WARN 1 \| SKIP 58 \| PASS 11784 ]`. 785 of 1,233 blocks (64%) need no solver or network |
| T6 | 26 | holds, overstated | high | upstream CI installs scip and runs the parallel tests; the gaps are a local `devtools::test()` loop (parallel tests skip with an older installed copy, reproduced) and 12 of 19 highs blocks skipped on Windows CI with no recorded reason |
| T7 | 26 | holds | high | all four pairs as described; a full parse found no others |
| T8 | 26 | holds, item 4 overstated | high | 154 of 196 random blocks unseeded (claim 155 of 197), mostly harmless self-consistency inputs; `solve_fixed_seed()` and the cuts test slip confirmed; several `verbose = TRUE` blocks never solve |
| T9 | 26 | holds, overstated | high | stubs and `knit_print()` untested; `add_single_portfolio()` is covered through `add_default_portfolio()` and every default solve; `binary_stack()` has 15 expectations, not thin |
| T10 | 26 | holds, overstated | high | `R CMD build` without scip fails after 5 min 19 s at the scip chunk. CI is unaffected (`eval = !is_check`); confirmed only for scip, and gurobi and cplexAPI by reading; the `--as-cran` error for a missing Suggests is standard R behaviour |

### Tally

| verdict | tier 1 | Jeff first | IDs |
| --- | --- | --- | --- |
| holds | 9 | 11 | M2, P2, K5, K4, C9, C3, M1, C12, P1; M8, K3, C10, M3, K9, K10, K11, K12, K16, K7, T7 |
| holds, overstated | 1 | 7 | M7; M12, M13, K18, T6, T8, T9, T10 |
| real but plausibly intended | 2 | 2 | P7, C11; C8, T2 |
| does not hold | 0 | 0 | (two sub-items: K18 item 7, T2 item 2) |
| inconclusive | 0 | 0 | |

With the spot check, 44 findings have now been checked: 29 hold, 11 hold
but overstate, 4 are real but plausibly intended, none fails outright.

## What this says

- **Tier 1 is solid in substance.** 9 of 12 hold as stated, including the
  four with the largest possible effect on plans (M2, K5, C9, C3). Three
  move: P7 and C11 to "possibly intended" and M7 to an overstatement.
  With the spot check's six, 15 of 18 tier 1 findings hold as stated.
- **The misses are about intent, not mechanics.** In every case the code
  did what the finding said. What the review got wrong was whether the
  maintainers meant it, and the evidence was text it had not read: an
  inherited roxygen section (C11), a `NEWS.md` entry (C8), a code
  comment (P7), the Marxan manual (M7), a CI action's defaults (T2). A
  check of docs, `@inheritSection`, `NEWS.md` and CI defaults should be
  part of any new finding before it gets a severity.
- **Some findings were understated.** K5 has a test that hides it; K16
  item 2 breaks every character method name in scripts that do not
  attach the package; K11's unsafe range is wider than claimed; K12's A3
  threshold is now confirmed against the IUCN source; C12 is now shown by
  algebra rather than "not reproduced".
- **Agents found each other's findings.** Without being told, checkers
  rediscovered K7 (from K4), M3 (from C10), M13 items 2 and 4 (from M1
  and M3), K18 item 3 (from K10), K8 (from K18), T1 (from T9) and M6
  (from M13). That is weak but real evidence that these behaviours are
  noticeable to a careful reader, and not artefacts of one agent's
  reasoning.
- **Questions for Jeff get shorter.** C8 is answered by NEWS. C11
  becomes a documentation fix. M7's `prop` and `target` rule is answered
  by the manual, leaving only whether to accept a `target` column. The
  T2 question is about CRAN, not macOS CI.

## New leads from the check

Noticed by the agents in passing. One was verified by Claude; the rest
are not yet findings:

- **`eval_boundary_summary()` rejects every `data.frame`** for `data`
  (`invalid type "list" in 'R_nnz'`), although its `data` parameter is
  inherited from `add_boundary_penalties()`, which accepts one; the same
  data as a matrix works. Verified (`repro/07_verification/M8_lead.R`).
  Candidate finding, tier 2, with M15 in issue 2.
- `add_locked_in_constraints()` with `add_semicontinuous_decisions(0.5)`
  gives lower bound 1 above upper bound 0.5; the presolve check then
  reports units "both locked in and locked out" and the solve fails
  (K3 agent, reproduced there).
- highs also accepts statuses 11, 12 and 14 (objective bound, objective
  target, iteration limit) as solutions (P2).
- cbc took 77 s and 275 s of wall time with `time_limit = 1` (P2).
- Multi-zone contiguity: arcs between zones are also one-directional
  (C9).
- Cuts portfolio: the previous solution is an `IntegerVector`, so
  proportion or continuous values are truncated; an empty previous
  solution gives the row `0 <= -1` (C3).
- Ferrier: `rx_removed` divides by `portfolio_size - 1`, which is Inf
  with one selected unit (C12).
- `marxan_problem()` from files adds a boundary penalty object even when
  `BLM` is 0 (M12).
- Serial shuffle portfolio changes the shared solver's start solution in
  place; restored after each solve, but not after an error (P1).
- `calc_n_individuals_targets()` uses `pmin(..., na.rm = TRUE)`, which
  would replace a `NaN` target with the cap (K11).
- `tests/testthat/test_auto_targets.R:235-238` expects an error matching
  "zones" and is satisfied by the internal error text (K16).
- For this repo: the upstream check gate in `CLAUDE.md`
  (`R CMD build .`) fails on this machine, which has no scip, unless
  vignettes are skipped (T10).

## Corrections (applied)

To `00_summary.md` and the area files:

- **P7**: severity "suspected bug or intended", **D**; the rounding is
  deliberate; the suspected problem is that it gives no message, and that
  for costs it changes the plan.
- **C11**: severity "documentation"; the inherited "Data format" section
  describes the diagonal as a weight and the tests check it; only the
  formula leaves it out. Issue 22 becomes a docs fix; open question 3
  answered.
- **M7**: a Marxan `target` column gives a clear error, not a silent
  result; with both columns prioritizr follows the Marxan manual's
  precedence rule. Severity "suspected bug (Marxan compatibility)";
  open question 9 narrowed.
- **C8**: intended and recorded in `NEWS.md:411-416`; severity
  "documentation" (the `clamp` help text does not say so). Open
  question 4 answered.
- **C12**: status "read (shown by algebra)", no longer "not reproduced".
- **K12**: A3 threshold confirmed against the IUCN RLE criteria v2.2
  (VU 50%, code 30%); status updated.
- **K16**: item 2 widened to every character method name.
- **K18**: item 7 removed.
- **T2**: macOS CI item removed; the gate noted as deliberate (#251).
- **T6, T10**: upstream CI covers scip and the parallel tests and is not
  affected by the vignette build; the gaps are local development and
  Windows highs.
- **M13**: item 4 is a code comment; item 2 rephrased.
