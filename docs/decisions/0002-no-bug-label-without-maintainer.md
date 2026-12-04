# No finding is called a bug until a maintainer agrees

## Status

Accepted

## Context

The workstream 1 review (76 findings at prioritizr `e128ed9f`) is public
in this repo before any prioritizr maintainer has seen it. The review
files labelled most findings "bug" and marked them "confirmed", which
reads as a verdict. "Confirmed" only meant that the behaviour was
reproduced by running code; it never meant that the behaviour is wrong.
Several findings may be intended behaviour (C3, C8, C11, K7 and others
flagged **D** in the summary), and the expected behaviour behind others
(for example K12, M7) comes from outside sources that were not checked
against prioritizr's intent. Calling these bugs in public misrepresents
the package and its authors.

## Decision

Nothing in this repo, or in anything sent upstream from it, is called a
bug until a prioritizr maintainer agrees it is one.

- Severity: "suspected bug" where the behaviour looks wrong to us
  against the documentation or the formulation; "suspected bug or
  intended" where it may be deliberate. "risk", "perf" and
  "maintainability" are unchanged.
- Status says what was done, not whether the behaviour is wrong:
  "reproduced" (shown by running code), "read" (seen in the code only),
  "not reproduced".
- A finding is relabelled "bug" only after a maintainer agrees, with a
  link to where they did (an issue, a PR or a note).
- Upstream issues describe the observed behaviour and the reproduction
  and ask whether it is intended. They do not call it a bug.

## Consequences

- The public findings read as leads to check, matching the README.
- Rankings, IDs and reproductions are unchanged; only labels and wording
  move, so existing links still work.
- Prose is a little longer ("apparently wrong", "suspected").
- Labels need updating as maintainers respond.
