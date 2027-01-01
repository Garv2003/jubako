---
title: A real look under one lamp
status: accepted
date: 2027-01-01
---

# 0007 A real look under one lamp

**Context.** The owner asked again for a more real look, after turning down wood and felt ([[decisions/0005-black-white-one-colour]]). Four looks of one Shove level were compared: flat, soft, daylight, and a lamp at night.

**Decision.** Stone in 3D under one lamp, still black, white and the one accent. Shove had it first, and the owner liked it. Other games with a place and a character follow. Boards, cards, numbers and menus stay flat.

**Consequences.** `godot/shared/stage/` holds the lamp stage. The game keeps its rules in tiles and asks the stage where things are on the screen. Decision 5 still holds for the colours, and for every flat game.

**Has it now:** shove, maze, munch_maze, feel_your_way, soft_shoes, long_tail, ski_line, bus_queue, picture_belt, thick_of_it.

## Parts

- `lamp_stage.gd`: floor, walls, lamp, camera. `flat` looks without perspective, and `floor_2d` lets `_draw` paint rings on the floor. `rails` are thin walls, `many` is one thing in many places, `copies` the same with a colour and place each. `backdrop` fills the whole screen with floor for games that lay things out in pixels, and `under` says where on it a pixel is.
- `clay.gd`: shapes joined into one mesh. `things.gd`: door and gem. `worker.gd`, `mouse.gd`: characters.
- `surface.gdshader` stone and cloth, `steel.gdshader` metal, `pit.gdshader` holes, `beam.gdshader` torch light on the floor.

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
- A figure seen from above shows only its hat. Lean it back (see `people.gd` in soft_shoes), and lean doors too.
- Small boxes do not need round edges: 12 triangles in place of 108 took Soft Shoes from 410,000 to under 190,000 a frame.
- On a floor as wide as the screen the lamp's shadow is too coarse and makes stripes: `backdrop` takes its shadow from a directional light.
- Instance colours are not turned from sRGB. Greys that must look as in 2D need `srgb_to_linear()`.
- A ball of 400 triangles is fine once, not twenty times in each of 72 trees: look at the count in the speed check.
- Do not change the size of a field to fit whole tiles. 0.4 less height made circling in Long Tail pay less. Scale the stage.
- Ski Line has its own slope and lights, as its floor moves. The snow repeats every 2.5 and is moved by that.
- In the dark cave a wall shines by its own colour, set each frame from the game's rules. The lamp adds light only round the player.
- What a guard sees is drawn from the same rays as the rules, with sharp edges.
- Filmic tone mapping turned the accent white. The stage uses none.
