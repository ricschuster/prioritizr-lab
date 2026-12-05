# NPLCC against the published 2022 benchmark, prioritizr e128ed9f

- Date: 2026-12-05 05:10 MST; R 4.6.1; prioritizr 9.0.1.2 (build e128ed9f); rcbc 0.1.0.9003
- Problem: min set, 10% relative targets, binary decisions, CBC on one thread,
  5% gap, 1800 s time limit; boundary data unscaled.
- Published: prioritizr/benchmark release v0.0.5 (prioritizr 7.0.1, 5% gap).
- Pass: within 5% of the published CBC objective; where CBC did not finish
  in 2022, of the published HiGHS objective (equal to CBC's wherever both
  finished), else of the best published objective.

| size (m) | units | penalty | objective | status | runtime (s) | published CBC | published HiGHS | published Gurobi | difference | within gap |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 5000 |   1,478 | 0 | 10,430,945,807 | optimal | 0.1 | 10,430,945,807 | 10,430,945,807 | 10,199,486,231 | +0.0000% (vs cbc) | yes |
| 5000 |   1,478 | 1e-05 | 10,430,945,831 | optimal | 0.2 | 10,430,945,831 | 10,430,945,831 | 10,166,468,900 | -0.0000% (vs cbc) | yes |
| 5000 |   1,478 | 0.001 | 10,430,948,237 | optimal | 0.2 | 10,430,948,247 | 10,430,948,247 | 10,166,471,182 | -0.0000% (vs cbc) | yes |
| 1500 |  12,902 | 0 |  5,175,403,860 | optimal | 1.1 |  5,175,403,860 |  5,175,403,860 |  5,160,100,173 | +0.0000% (vs cbc) | yes |
| 1500 |  12,902 | 1e-05 |  5,175,403,900 | optimal | 1.9 |  5,175,403,900 |  5,175,403,900 |  5,160,206,823 | -0.0000% (vs cbc) | yes |
| 1500 |  12,902 | 0.001 |  5,175,407,867 | optimal | 1.7 |  5,175,407,873 |  5,175,407,873 |  5,160,210,756 | -0.0000% (vs cbc) | yes |
| 500 | 102,242 | 0 |  2,951,805,883 | optimal | 12.4 |  2,951,805,883 |  2,951,805,883 |  3,055,807,075 | +0.0000% (vs cbc) | yes |
| 500 | 102,242 | 1e-05 |  2,951,805,968 | optimal | 36.9 | - |  2,951,805,968 |  3,055,751,037 | -0.0000% (vs highs) | yes |
| 500 | 102,242 | 0.001 |  2,951,814,344 | optimal | 31.2 | - |  2,951,814,346 |  3,055,759,492 | -0.0000% (vs highs) | yes |

200 m (606,180 units) was not checked here: on this machine (15 GiB for
WSL2) the min set solve, the lightest of the three, was killed for lack of
memory at a peak of 14.4 GiB. At 500 m, peak memory is 1.1 GiB after
`compile()` and 5.3 GiB during `solve()`; scaled by the 6 times larger
constraint matrix, 200 m needs about 30 GiB for min set alone. It needs a
machine with 64 GiB or more.
