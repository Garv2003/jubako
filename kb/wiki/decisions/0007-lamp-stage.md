---
title: A real look under one lamp, tried in Shove first
status: trial
date: 2027-01-01
---

# 0007 A real look under one lamp, tried in Shove first

**Context.** The owner asked again for a more real look, after turning down wood and felt ([[decisions/0005-black-white-one-colour]]). Four looks of one Shove level were compared: flat, soft, daylight, and a lamp at night.

**Decision.** Stone in 3D under one lamp, still black, white and the one accent. Shove has it first. Other games with a place and a character follow only if the owner likes it. Boards, cards, numbers and menus stay flat.

**Consequences.** `godot/shared/stage/` holds the lamp stage. The game keeps its rules in tiles and asks the stage where things are on the screen. Decision 5 still holds for every other game.

## How it stays fast

| Usual technique | What is used instead |
|---|---|
| Ambient occlusion over the screen | A picture of the walls, one pixel a tile, darkens the floor beside them |
| Bloom | A painted halo |
| Separate normal, roughness and tone pictures, seen from three sides | One picture with all of them, looked up once |
| A figure of many parts | One mesh from `clay.gd` |
| Every wall a thing of its own | One MultiMesh |

On a PC with built-in graphics the first sample needed 9 to 16 ms a frame for the lamp look; the game now needs less than 5. When `quality.gd` turns the 3D down, the lamp's shadow goes and about 1 ms is left. Not measured on a phone yet.

## Traps

- A spot light's shadow makes stripes on big boards unless its bias grows with the board.
- The camera's lens is shifted, not the camera, so that the board keeps its shape. `tile_at` and `project` use the same numbers.
- Filmic tone mapping turned the accent white. The stage uses none.
