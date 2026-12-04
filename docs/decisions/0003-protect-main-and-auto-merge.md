# Protect main and merge pull requests with auto-merge

## Status

Accepted

## Context

On 2026-12-04 a pull request (#14) was merged before CI had run on its
rebased branch, and an open handoff pull request (#13) was skipped while
merging others. Nothing stopped either: `main` had no protection, and
merges were run by hand as soon as a pull request looked ready. The repo
is public, so what lands on `main` is published at once.

## Decision

- `main` is protected: changes arrive only through pull requests (no
  approvals required, since Richard is the only maintainer here), the CI
  job `checks` must pass, and the rules apply to admins too. Force-pushes
  to and deletion of `main` are blocked.
- `checks` is the single required check. It runs on every pull request
  and passes only if every other job passed or was skipped, so new jobs
  need no change to the protection settings.
- Branches do not have to be up to date with `main` before merging, so
  auto-merge does not stall on pull requests that touch unrelated files.
- Auto-merge is on, and merged branches are deleted. Pull requests are
  merged with `gh pr merge <n> --squash --auto`, which waits for
  `checks`.
- Before merging, list every open pull request (handoffs included) and
  merge them in dependency order, then in the order they were opened.

## Consequences

- No pull request can reach `main` before CI passes, including ones
  merged by Claude.
- Fixes on `main` always need a pull request, even small ones.
- A pull request that conflicts in meaning but not in text with one
  merged just before it can still pass; the ordering rule covers that.
- If `checks` is renamed or removed from `ci.yml`, merges block until
  the protection settings are updated to match.
