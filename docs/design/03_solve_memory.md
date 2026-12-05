# Where `solve()` memory goes (NPLCC 500 m, CBC)

Workstream 2 memory finding, 2026-12-05. Follows up the note in
`02_bench_harness.md` that at 500 m one solve peaks about 4 GiB above
`compile()`.

## Short answer

Almost all of the extra memory is inside CBC, not in prioritizr. In the
500 m min set solve, the R side adds about 0.5 GiB for a moment and CBC adds
4.2 GiB. Most of CBC's share is its own copies of the model: about
2.2 GiB even with preprocessing, cuts and heuristics all switched off. CBC's
preprocessing adds 1.7 GiB on top of that. prioritizr could save at most a
few hundred MiB by changing its own code. Two large savings need no code
change: `add_cbc_solver(control = list(preprocess = "off"))` (39% less),
or another solver: HiGHS and Gurobi add about 1 GiB where CBC adds 4.2
(HiGHS was much slower on the boundary scenario).

## Setup

- prioritizr `e128ed9f` (installed build in `bench/lib/e128ed9f`), rcbc
  `e13c476d` (0.1.0.9003), CBC 2.10.12 (Ubuntu `coinor-libcbc3.1`), R 4.6.1,
  WSL2, 15 GiB.
- Level 3 scenarios: `nplcc_500_min_set` (A is 72 x 102,242 with 7.36
  million nonzeros) and `nplcc_500_min_set_boundary` (8.15 million
  nonzeros), CBC with a 5% gap, one thread.
- Peak per stage: `VmHWM` is reset through `/proc/self/clear_refs` before
  each stage, so each stage gets its own peak instead of the harness's
  cumulative one. Scripts are in `bench/probes/solve_memory/`.
- Checked against the bench: a plain `solve(force = TRUE)` here peaks at
  5,255 MiB, the same as level 3's 5.3 GiB.
- Status: reproduced (all numbers below were measured, one run each; peak
  memory varied by a few MiB between runs).

## Stages of the min set solve

`stages.R`: each step of `solve.ConservationProblem()` run by hand in one
process. "Added" is the peak during the stage above the memory in use when
it started.

| Stage | Code at `e128ed9f` | In use before (MiB) | Peak (MiB) | Added (MiB) |
| --- | --- | ---: | ---: | ---: |
| data and problem built | | 605 | | |
| `compile()` | `R/solve.R:304` | 605 | 943 | 337 |
| presolve check | `R/solve.R:314`, `R/run_presolve_check.R:60` | 836 | 1,311 | 475 |
| solver `calculate()` | `R/add_cbc_solver.R:227` | 806 | 1,284 | 477 |
| solver `run()`: rcbc and CBC | `R/add_cbc_solver.R:304` | 1,060 | 5,254 | 4,194 |
| format solution | `R/solve.R` (`planning_unit_solution_format()`) | 2,701 | 2,701 | 0 |

- The presolve check and `calculate()` each copy A out of C++ (`x$A()`,
  85 MiB as a `dgCMatrix`) and convert it to a `dgTMatrix` (112 MiB); the
  presolve check also names its rows and columns and subsets it. Both copies
  are temporary and are freed before CBC starts.
- When CBC starts, R holds about 450 MiB above the built problem: the
  compiled problem, the solver's input list (the `dgTMatrix` and vectors)
  and leftovers glibc has not returned. Dropping the solver's copy before the
  call is the most prioritizr could save, about 0.1 to 0.2 GiB of 5.3.

## Inside CBC

rcbc's C++ glue (`src/cpp_cbc_solve.cpp`) is lean: one `CoinPackedMatrix`,
`OsiClpSolverInterface::loadProblem()`, `CbcModel(solver)`, then
`CbcMain1()` with prioritizr's arguments. The memory is used in
`CbcMain1()`. `cbc_variant.R` reruns `rcbc::cbc_solve()` on the inputs
prioritizr builds (saved by `save_model.R`), with one CBC option changed at
a time.

| CBC options (added to prioritizr's) | Min set: added peak (MiB) | time (s) | Boundary: added peak (MiB) | time (s) |
| --- | ---: | ---: | ---: | ---: |
| none (as prioritizr runs it) | 4,441 | 14.5 | 6,047 | 36.4 |
| `preprocess off` | 2,701 | 8.5 | 3,664 | 60.3 |
| `preprocess off`, `heuristicsOnOff off`, `cuts off`, `maxNodes 0` (root LP only) | 2,183 | 5.5 | 3,054 | 25.1 |
| the root LP only row, plus `scaling off` | 2,081 | 4.1 | | |

- **Fixed cost, about 2.2 GiB (300 bytes per nonzero).** With
  preprocessing, cuts and heuristics off, stopping after the root LP, CBC
  still adds 2.2 GiB for the min set problem. This is CBC and Clp cloning
  the solver (the model `CbcMain1()` keeps, the continuous and reference
  solvers in branch and bound), each clone holding the column matrix and
  Clp's row and scaled copies. Read only: this explanation comes from how
  CBC is built, not from a heap profile (none is installed here), but it
  fits the numbers: a few hundred MiB per clone for 7.4 million nonzeros.
- **Preprocessing (`CglPreProcess`), about 1.7 GiB (min set) and 2.4 GiB
  (boundary).** An RSS trace (`trace.sh`) shows it climbing from about 0.7
  to 2.2 GiB before `Cgl0004I processed model ...`. It keeps the original
  and the processed model, and holds them through the search.
- **Root heuristics, about 0.5 GiB.** The first solution is found by
  `DiveCoefficient` in every run; with it off, CBC found no solution in 5
  minutes. Switching off any other single heuristic (greedy, rounding,
  feasibility pump, combine, RINS, RENS, DINS, pivot and fix, naive, VND,
  `DivingSome`), cuts, probing or knapsack cuts left the peak unchanged
  within 30 MiB. Presolve off made it slightly higher.
- **No leak.** Three calls in one process keep the same peak (4,616 MiB);
  RSS after each call grows (2.0, 2.9, 3.4 GiB) but drops to 256 MiB after
  `malloc_trim(0)` (`repeat_trim.R`). The memory still held after `solve()`
  returns is freed memory glibc keeps for reuse.
- **Same objective.** Every variant that finished reached the same objective
  (2,951,805,883 min set; 2,951,814,343.5 boundary). That is one problem
  each; it says nothing general about solution changes.

## Other solvers: HiGHS and Gurobi

Added 2026-12-05. `solver_stages.R` runs the same stages with
`add_cbc_solver()`, `add_highs_solver()` or `add_gurobi_solver()`, each with
a 5% gap, one thread and prioritizr's other defaults. Same prioritizr build
and scenarios as above; highs 1.14.0.2 (R package), gurobi 13.0.3. One run
each. CBC through this script gives the same 4,194 MiB on the min set as
`stages.R` above.

Stages before the solver (`compile()`, presolve check, `calculate()`) are
the same for all three within 30 MiB: each solver's `calculate()` copies A
out of C++ the same way. Only the solve differs:

| Solver | Min set: added peak (MiB) | time (s) | objective | Boundary: added peak (MiB) | time (s) | objective |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| CBC | 4,194 | 18.0 | 2,951,805,883 | 5,856 | 41.6 | 2,951,814,343.5 |
| HiGHS | 923 | 38.8 | 2,951,805,883 | 1,700 | 1,946.1 | 2,951,814,345.5 |
| Gurobi | 978 | 13.2 | 3,060,312,395 | 1,757 | 47.3 | 3,060,543,766.5 |

- **CBC needs about 4 times the memory of HiGHS or Gurobi** on the min set
  (4.2 GiB against 0.9 and 1.0 GiB), and 3.3 times Gurobi's on the
  boundary scenario. Even with preprocessing off (2.7 GiB, see above) CBC
  stays well above both.
- **Peak for a whole solve** (R plus solver) at 500 m min set: CBC
  5.3 GiB, HiGHS 2.0 GiB, Gurobi 2.0 GiB.
- **Objectives differ within the gap.** HiGHS stopped at the same
  solution as CBC; Gurobi stopped at one 3.7% worse, which a 5% gap allows.
  The objective values are not a solver comparison.
- **HiGHS is slow on the boundary scenario:** 32 minutes against 42 s
  (CBC) and 47 s (Gurobi). Its memory stayed at about 2.0 GiB for at least
  the first 30 minutes and rose to its 2.8 GiB peak near the end. A first
  attempt with a one-hour `timeout` was lost when the wrapper was stopped,
  so this is the second run.

## 200 m min set with HiGHS and Gurobi

Added 2026-12-05. `solver_stages.R` now takes the planning unit size as a
fifth argument; the runs below use `200`. Same prioritizr build, solver
settings and machine as above (15 GiB, about 13 GiB available at the
start). Min set only: A is 72 x 606,180 with 43.6 million nonzeros, 5.9
times the 500 m problem in both planning units and nonzeros. The presolve
check fails at this size (costs above 1e6); `force = TRUE` solves anyway,
as at 500 m. One run per solver and mode.

**Both fit in 15 GiB.** A plain `solve(force = TRUE)` peaks at 9.6 GiB
(Gurobi, 113 s) and 9.4 GiB (HiGHS, 295 s), with no swap used. That is
below the 11 to 12 GiB estimated from 500 m.

| Stage | Gurobi: in use before (MiB) | peak | added | time (s) | HiGHS: in use before (MiB) | peak | added | time (s) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| data and problem built | 1,352 | | | | 1,354 | | | |
| `compile()` | 1,352 | 3,034 | 1,682 | 3.5 | 1,354 | 3,041 | 1,687 | 4.2 |
| presolve check | 2,401 | 4,733 | 2,332 | 8.6 | 2,408 | 4,740 | 2,331 | 10.1 |
| solver `calculate()` | 2,402 | 4,751 | 2,350 | 3.6 | 2,404 | 4,735 | 2,331 | 5.1 |
| solver `run()` | 2,919 | 9,613 | 6,693 | 90.4 | 2,930 | 9,393 | 6,463 | 275.0 |

| Solver | Whole solve peak (MiB) | time (s) | objective |
| --- | ---: | ---: | ---: |
| Gurobi | 9,617 | 113.4 | 2,200,438,360 |
| HiGHS | 9,396 | 294.8 | 2,098,036,378 |

- **R holds less than estimated, the solvers take more.** When the solver
  starts, R holds 2.9 GiB, not the 6 GiB scaled from 500 m (1.0 GiB there).
  The solvers add 6.5 GiB (HiGHS) and 6.7 GiB (Gurobi), against the 5.4
  and 5.8 GiB estimated: about 155 to 160 bytes per nonzero at 200 m,
  against 130 to 140 at 500 m. So solver memory grew a little faster than
  the problem; R's share grew slower.
- **Headroom is about 3.5 GiB** on this machine. The boundary scenario was
  not run: by the 500 m ratio (boundary adds about 1.8 times the min set's
  solver memory) it would need about 12 GiB for the solver alone plus R's
  share, which does not fit.
- **Objectives differ within the gap.** Gurobi stopped 4.9% above HiGHS,
  which a 5% gap allows. As at 500 m, this is not a solver comparison.

## What this means

1. **prioritizr's own code is not where the 4 GiB goes.** Cutting the extra
   `dgTMatrix` copies (presolve check, `calculate()`) would lower the
   transient R peaks before CBC starts, but would not lower the solve peak,
   which is set inside CBC. Not worth a change for memory alone.
2. **Users who hit memory limits with CBC can switch off preprocessing
   now:** `add_cbc_solver(control = list(preprocess = "off"))`. Here that
   cut CBC's peak by 39% (min set, also 41% faster) and 39% (boundary,
   but 66% slower). Since it can make solves slower, it is a tip for the
   documentation, not a new default. Changing the default would change
   solver behaviour for every user and is a decision for the prioritizr
   maintainers; it would need the full regression set first.
3. **200 m still needs a bigger machine.** Scaling linearly in planning
   units (606,180 against 102,242, so x 5.9; unverified, and nonzeros at
   200 m were not counted): CBC's share of the min set solve is about
   25 GiB by default and about 16 GiB with preprocessing off, plus about
   6 GiB held by R when CBC starts. Neither fits in 15 GiB. With preprocessing off, the min set
   scenario might fit on a 32 GiB machine; the boundary scenario (about
   36 GiB by default, 22 GiB with preprocessing off) would be tight there.
   The 64 GiB recommendation stands for CBC.
4. **With HiGHS or Gurobi, the 200 m min set fits in 15 GiB** (measured,
   see above: 9.4 and 9.6 GiB peak). The linear estimate (11 to 12 GiB)
   was too high for R's share and too low for the solvers'. The boundary
   scenario at 200 m still needs a bigger machine with any solver, and
   HiGHS would be slow on it.
5. **Upstream of prioritizr:** the fixed cost comes from `CbcMain1()` and
   its clones. A leaner path in rcbc (building `CbcModel` directly instead
   of going through `CbcMain1()`) might use less memory, but that is rcbc's
   code, not prioritizr's, and out of scope here.

## Not done

- HiGHS and Gurobi at 200 m: min set only, no boundary scenario (would
  not fit in 15 GiB) and no CBC run (killed at 14.4 GiB in the bench).
- HiGHS and Gurobi were measured at stage level only (one run each); the
  CBC option sweep and RSS trace were not repeated for them, and the bench
  levels still use CBC.
- No heap profiler (heaptrack, valgrind) is installed, so CBC's internal
  split is from option toggles and an RSS trace, not per-allocation data.
- `preprocess off` was not run on the regression set or at other sizes.
