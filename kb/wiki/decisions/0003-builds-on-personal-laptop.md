---
title: APKs are built and signed on the owner's personal laptop
status: accepted
date: 2026-12-30
---

# 0003 APKs are built and signed on the owner's personal laptop

**Context.** Godot and the Jubako signing key are on the owner's personal laptop, not on the work Mac.

**Decision.** The owner builds and signs every Android release there. The key never goes on the work Mac, into the repo, or into GitHub secrets, so CI never builds release APKs. Passwords go to Godot through environment variables, never into `export_presets.cfg`.

**Consequences.** Releases depend on that laptop. The key must be backed up with the other Android keys: a lost key means installed copies can never update.
