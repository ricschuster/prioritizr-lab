# prioritizr-lab

Public workspace for reviewing, speeding up and exploring a Python port of
[prioritizr](https://github.com/prioritizr/prioritizr), the R package for
systematic conservation prioritization. Package code stays in prioritizr
itself (cloned at `../prioritizr`); this repo holds the review findings,
benchmarks, design notes, decisions and handoffs.

## Status: experimental

This is an experiment in using an AI coding assistant to help with package
maintenance. It is not a replacement for the people who build and maintain
prioritizr, and it is not an official part of the project. Everything here is
a draft until a maintainer has checked it. Review findings are leads to
verify, not verdicts: none is called a bug until a maintainer agrees it
is one. Nothing moves upstream without the usual human review
by the package's authors, and the package's direction stays with them.

## Workstreams

1. Code review (`docs/review/`, plan in `docs/design/01_code_review_plan.md`)
2. Performance refactor (benchmark harness in `bench/`, changes as upstream PRs)
3. Python port exploration (write-up in `docs/design/`)

See `docs/design/00_project_brief.md` for the brief and the latest file in
`docs/handoffs/` for the current state.

## Setup

```bash
cd /mnt/c/Claude_Code
git clone https://github.com/prioritizr/prioritizr.git
cd prioritizr && git sparse-checkout set --no-cone '/*' '!/docs/'
```

The sparse checkout skips the generated pkgdown site, whose case-colliding
file names break on case-insensitive file systems.

## License

GNU General Public License v3.0, matching prioritizr.
