# 06 Independent spot check of the review findings

A prioritizr co-author suggested testing a few findings before sending
them on, to get a sense of how much of the review is signal and how much
is noise. This file reports that check. The corrections it suggests,
listed at the end, were applied to the review files in the same pull
request, together with a wording pass that softened titles, severities
and likely consequences.

- **Target**: prioritizr at commit `e128ed9f` (9.0.1.2), the commit the
  review used, installed from a `git archive` into a separate library.
- **Date**: 2026-12-04.
- **Scripts**: `repro/06_spot_check/`, one per finding.

## Method

- **Sample**: 12 of the 66 findings in tiers 1 to 4 of
  `00_summary.md` (tier 5, docs and maintainability, left out), drawn at
  random within each tier with `set.seed(20261204)` and `sample()` in R
  4.6.1: 6 of 18 from tier 1, 3 of 29 from tier 2, 2 of 10 from tier 3,
  1 of 9 from tier 4. Random rather than hand-picked, so the result is not
  biased towards the strongest findings.
- **Checker**: for each finding, a fresh Claude agent with no access to
  this repo's `docs/` folder, so it could not see the original reasoning
  or reproduction. It got only the finding's title, claimed severity and
  `file:line`, and was asked to test the claim, not confirm it. It wrote
  its own reproduction, checked docs, tests and NEWS for signs of intent,
  and gave one of five verdicts: holds; holds, overstated; real but
  plausibly intended; does not hold; inconclusive. Time box about 30
  tool calls each; agents ran one at a time.
- **Review of the checks**: Claude (the session that ran the review) then
  reran the key scripts (K1, M4, K13, P15) or read the responsible lines
  at `e128ed9f` (K2, P4, K8, P5, P13, P11), and compared each verdict with
  the original finding text.

This is still Claude checking Claude: a fresh agent is independent of the
first one's reasoning, but not of its blind spots. A maintainer's view on
a few of these is the real test.

## Results

| ID | tier | finding (short) | verdict | confidence | how it shows up in the check |
| --- | --- | --- | --- | --- | --- |
| K1 | 1 | phylo objectives attach features to the wrong tips | holds | high | tree `((layer.2,layer.3),layer.1)` (tips not in feature order): both phylo objectives pick unit 2 instead of unit 1; tips in feature order pick unit 1 |
| M4 | 1 | `calibrate_cohon_penalty()` sets the user's penalty to 1 | holds | high | boundary penalty 5 on the user's problem is 1 after calibration; compiled objective and solution change; no message |
| K2 | 1 | zero penalty in one zone switches off penalties in every zone | holds | high | `add_linear_penalties(c(0, 1000, 1000))` compiles the same objective as no penalty; `c(1e-9, 1000, 1000)` penalises zones 2 and 3 |
| P4 | 1 | Gurobi hierarchical `rel_tol` on the wrong objective | holds | high | `priority = c(1, 2)`, `rel_tol = 0.99`: highs relaxes the first-solved objective as documented, gurobi holds it at its optimum |
| K8 | 1 | `NA` cap discards the common absolute target | holds, overstated | high | `NA_real_` cap: common targets silently drop from 40 to about 7; plain `NA` (the documented form): internal error, not a silent result |
| K13 | 1 | line units get zero for a feature if they cross one `NA` cell | holds | high | line over 5 cells, one `NA`: rij 0; polygon over the same row: 4 |
| P5 | 2 | hierarchical tolerance tightens for negative objective values | holds | high | optimum -8, `rel_tol = 0.1` gives bound `<= -8.8`: feasible problem reported as impossible; positive costs work |
| P13 | 2 | single `feature_units` string recycled by zones, not features | holds | high | 3 features in 2 zones: clear error; full-length vector works |
| P11 | 2 | multi-objective `solve()` without an approach: "attempt to apply non-function" | holds | high | typo `a$appraoch` at `R/solve.R:381` makes the guard always pass, so the helpful message promised in NEWS never shows |
| T3 | 3 | test oracles share formulas with the code; no brute-force tests | holds, overstated | medium to high | no brute-force tests: confirmed; compile tests copy the code's formulas: confirmed; but about 126 checks against hand-worked solutions exist, mostly in objective files, so "few check optimality" is wrong for objectives |
| T5 | 3 | slowest tests (Cohon) barely check results | holds | high | file 2nd slowest of 175; `tolerance = 300` (relative) passes any value from about -151,000 to 152,000 against a reference of 507 |
| P15 | 4 | `problem()` builds a dense matrix per zone | holds, overstated | high | dense step real, result identical with a sparse build; at 1,000,000 units x 50 features about 1.5 GB peak versus 1.1 GB, and 0.5 to 2.3 s saved (two runs) of a 3 s `problem()`; a constant factor, not a hotspot |

### Tally

| verdict | count | IDs |
| --- | --- | --- |
| holds | 9 | K1, M4, K2, P4, K13, P5, P13, P11, T5 |
| holds, overstated | 3 | K8, T3, P15 |
| real but plausibly intended | 0 | |
| does not hold | 0 | |
| inconclusive | 0 | |

One disagreement: the T5 agent said "holds, overstated" because only the
two min set tests are weak and the min shortfall tests in the same file
are tight. The original finding already says it is about "the two
slowest blocks", so it is counted here as "holds". Counting it the
agent's way gives 8 and 4.

## What this says about signal and noise

- **The behaviours are real.** Every sampled finding happened as
  described, and the code location and mechanism were right in all 12.
  With 12 of 12, the share of findings whose behaviour is real is at least
  74% (95% Clopper-Pearson interval, 74% to 100%). None of the 12 looked
  like intended behaviour once docs, tests and NEWS were read.
- **The noise is in the framing, not the facts.** A quarter (3 of 12)
  overstate how bad or how silent the effect is. The share of findings
  that hold with fair severity is 9 of 12 (95% interval 43% to 95%), so
  expect several of the 76 to need softer severity or narrower titles.
  The overstatements were of three kinds:
  - a "silent wrong result" label where the documented input actually
    gives an error (K8);
  - a claim about the whole test suite that fits only part of it (T3);
  - a performance gain quoted from an unfair comparison: P15's "5.9 s to
    0.5 s" set the whole `problem()` call against the rij build alone;
    the step itself costs 0.5 to 2.3 s more than a sparse build at 1,000,000 units.
- **The check spun no wheels.** The 12 checks took 5 to 16 tool calls
  each (median about 8), well inside the time box; the slowest wall time
  was a full test-suite timing run for T5 (about 15 minutes).
- **Sample limits.** Tier 1 is well covered (6 of 18); tiers 2 to 4 only
  lightly. Tier 2 is where the "suspected bug or intended" findings sit,
  and none of those was drawn, so the 0 for "plausibly intended" says
  little about them. The **D** findings (C3, C8, C9, C10, C11, C12, K3, K7,
  M7, K12, T2) still need a maintainer decision either way.

On the co-author's question of how prioritizr could get data-dependent
cases like the phylo one wrong: in the sampled cases the data only
trigger the problem; the cause is a small slip in the code. K1 is an
inverse permutation (`match(tip.label, feature_names)` where
`match(feature_names, tip.label)` is needed), invisible when tips are in
feature order, as they are in every test tree. K8 is a copy-and-paste
variable name, K2 a guard written for one zone, P11 a typo in a field
name. Each passed the tests because the fixtures never exercised the
triggering input, which is what T3 describes.

## New leads from the check

Noticed by the agents in passing, not checked further, not yet findings:

- `tests/testthat/test_add_hier_approach.R:227` reads `"solution_2"` for
  `sol3_obj`, so the third case of the Gurobi trade-off test is never
  checked (confirmed by reading).
- `tests/testthat/test_add_boundary_penalties_knapsack.R:351` allows an
  objective error of up to 70 with gap 0.15.
- Other `clone(deep = TRUE)` uses in `R/ConservationProblem-class.R`
  (about `:1008` to `:1126`) may share M4's shallow copy of R6 objects
  held in list fields.
- P5's tolerance formula also leaves no room for any `rel_tol` when an
  objective value is exactly 0.
- `tests/testthat/test_rij_matrix.R:132-135` builds the expected value for
  line units without `touches = TRUE`, unlike the code.

## Corrections (applied)

- **K8**: title and severity should say that a numeric `NA` cap silently
  drops the common absolute target and a logical `NA` cap errors; drop
  "silent wrong result" as the headline.
- **T3**: narrow to the penalty, connectivity, neighbor and boundary test
  files (12 of 31 files with no hand-worked expected solution); credit the
  hand-worked solution checks in the objective files.
- **P15**: restate the gain as measured for the step itself (0.5 to 2.3 s
  and about 0.5 GB at 1,000,000 x 50), and fix the "5.9 s to 0.5 s"
  line in the workstream 2 table of `00_summary.md`, which compared
  unlike things. It stays a workstream 2 candidate, lower in the ranking.
