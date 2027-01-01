---
title: Add a game
updated: 2026-12-30
---

# Add a game

The full guide is `docs/making-games.md`; this is the order of work.

1. Pick a design from `docs/game-designs*.md`. Only the kind of game is borrowed; names, looks, levels and sounds are our own.
2. Create `godot/games/<id>/<id>.gd` following "The script" in the guide: `hud.setup(...)`, seeded `rng`, `restart()`, rules in `advance()`, drawing in `refresh()`.
3. Use the shared kit ([[modules/shared-kit]]); never edit or copy it.
4. Add `godot/games/<id>/test.gd` with a competent bot (`step`) and checks (`run`), under 5 seconds.
5. Add the entry to `godot/games/registry.gd` in its tray ([[modules/games-registry]]); add it to `LIVE`, `MEDIUM` or `LONG` if that applies.
6. Run `tests/run.gd -- <id>`, then `shot.gd`, `speed.gd` and `fun.gd` for it ([[runbooks/run-and-check]]). Look at the pictures and fix what is ugly, cramped or unclear.
7. Run `tests/wiki.gd`, so the game gets its entry in the knowledge base.
8. Commit on `dev`.
