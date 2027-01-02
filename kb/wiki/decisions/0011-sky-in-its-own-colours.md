---
title: The sky has its own colours
status: accepted
date: 2027-01-02
---

# 0011 The sky has its own colours

**Context.** The northern lights were one glow in the accent colour of the game. The owner found a sky in a single colour unreal.

**Decision.** The sky, and what it lights, leave the rule of [[decisions/0005-black-white-one-colour]]: deep blue night, warm and cold stars, a Milky Way with a warm middle, a cream moon, and northern lights that are pink at the lower edge, green above and violet to red at the top. Snow, mist, water and far mountains take a little of that blue and green. Everything a player uses stays black, white and the one accent.

## How it works

- `godot/shared/stage/sky.gdshader` walks up through layers of air for each pixel and adds the light of two folded curtains (`swing` is where they stand seen from above, `glow_at` the colour at a height).
- 26 layers, 12 on a weak phone. `night` gives each tray other curtains. `lights` is their strength, 0 for none.
- The colour at the horizon (0.115, 0.165, 0.235) is also the mist of mountains, city and sea and the fog of two games. Change all of them together, or the edge of the world shows.

## Cost

Measured on a PC with built-in graphics: 4 to 7 ms a frame for the whole picture, about 1 to 3 ms in weak-phone mode. Not measured on a phone.

## Traps

- A curtain thinner than the gap between two layers shows ripples. Keep the `gap` line in `aurora`.
- Do not use `fwidth` on the star grid: it jumps where two grids meet and draws dashes there.
