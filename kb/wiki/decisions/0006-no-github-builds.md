---
title: No builds or checks on GitHub
status: accepted
date: 2026-12-28
---

# 0006 No builds or checks on GitHub

**Context.** `.github/workflows/jubako.yml` can run the checks on every push, but the owner does not want to spend GitHub time on it.

**Decision.** Checks and builds run on the owner's PC. The newest commit of every push ends with `[skip ci]`, and nobody starts a workflow by hand.

**Consequences.** Nobody else will catch a broken push, so run the checks before it ([[runbooks/run-and-check]]).
