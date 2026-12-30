---
title: Jubako ships as dev.garvlabs.jubako
status: accepted
date: 2026-12-30
---

# 0002 Jubako ships as `dev.garvlabs.jubako`

**Context.** Android package names are permanent once shipped. Tilt Maze (`dev.garvlabs.tiltmaze`) was installed only on the owner's phone, and Godot stores scores differently, so installing over it would keep nothing.

**Decision.** Jubako keeps its own package, `dev.garvlabs.jubako` (already in `godot/export_presets.cfg`), with its own signing key. Tilt Maze is uninstalled by hand.

**Consequences.** No upgrade path from Tilt Maze, which costs nothing here. The package name may never change after the first release.
