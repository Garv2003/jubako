---
title: Run and check
updated: 2026-12-30
---

# Run and check

Needs Godot 4.8. From the repo root:

    godot --path godot                                           # play
    godot --headless --path godot --import                       # once, before the checks
    godot --headless --path godot -s tests/run.gd                # checks, all games
    godot --headless --path godot -s tests/run.gd -- stack sinkhole   # some games

On Windows the console build is
`$LOCALAPPDATA/Programs/Godot/4.8/Godot_v4.8-stable_win64_console.exe`; wrap long
runs in `timeout`. Run one Godot process at a time: memory is tight.

On a PC, drag or use the arrow keys instead of tilting. Every game works with
touch, mouse and keyboard (arrows or WASD, Space; Escape and P are taken).

CI (`.github/workflows/jubako.yml`) runs `tests/run.gd` in 4 parts on every push
to `dev` or `main` that touches `godot/`. The other tools in [[modules/tests]] run by hand.
