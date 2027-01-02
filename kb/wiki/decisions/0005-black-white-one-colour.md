---
title: Black, white and one accent colour, with better shapes
status: accepted
date: 2026-12-29
---

# 0005 Black, white and one accent colour, with better shapes

**Context.** A more realistic look (wood, felt, sky, soft light) was built and tried. The owner did not like it.

**Decision.** Every game stays black and white with the one accent colour of its tray. Games get better through real characters, movement with weight, and clear shapes, not through textures, light or more colours.

**Later.** games with a place and a character get stone and a lamp, in the same colours: [[decisions/0007-lamp-stage]]. The sky has its own colours since [[decisions/0011-sky-in-its-own-colours]].

**Consequences.** Characters are drawn in code in `godot/shared/figures.gd`. The accent means "look here", and is never the only sign of something. No full-screen white flashes.
