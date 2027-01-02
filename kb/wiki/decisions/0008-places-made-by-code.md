---
title: Real places made by code
status: accepted
date: 2027-01-01
---

# 0008 Real places made by code

**Context.** The owner asked for games that look real, with proper places behind them such as snow mountains, in the same colours ([[decisions/0005-black-white-one-colour]]) and with code only, no bought art.

**Decision.** `godot/shared/stage/place.gd` makes sky, mountains, sea, cloud, city, forest, snow, grass and wood. `godot/shared/stage/scenes.gd` has one short function for each game that says what stands around it. A game calls `Scenes.set_up(self)` at the end of `_ready()`. Scenes never know or change rules. The northern lights carry the game's accent colour.

**Has it now:** ski_line with its own slope, 28 other 3D games and 60 flat games. The list is the functions in `scenes.gd`. Since 0.11.0 boards and cards lie on a table at night (`_table`): the board itself stays flat and plain, only what is under it is real. Numbers and words stay on black.

## How it works

- Mountains are a height map worn down by 90,000 drops of water (`tools/mountains.gd`). Snow, hollows and the shadows peaks throw on each other are baked into a picture, so they cost nothing later. Run the tool again after changing it, then import.
- `tools/drifts.gd` makes the relief of snow, sand and water. `tools/grain.gd` makes the tone of stone.
- Far things carry their own light and ignore fog. Their mist has the colour of the sky at the horizon, and that hides where they end.
- `Place.dress(game)` turns the flat paints of a 3D game into lit stone in place, so a game can go on changing the colours. It also does this for things made later.
- A flat game gets a camera and a place behind its drawing (`_behind`, `_from_above`).
- The night: a Milky Way, cloud that is bright at its edges near the moon, windows in the accent colour, and water that mirrors the northern lights and, with `town`, the windows of a far shore.
- The table is one flat shader without `TIME`: wood or cloth, a lamp, and the moon through a window. Nothing in it moves, so a calm game can still rest and save the battery. Do not add `TIME` to it.
- Cars, lorries and football players are in `motor.gd`. The alpha of a corner says what it is made of (car paint, cloth, glass, metal, lamp), so a whole car is one mesh and one draw call. `Place.dress` leaves these paints alone.
- People are sculpted by `tools/people.gd` and saved as `.res` in `shared/people/`, as it takes seconds to make one. Change the tool and run it again; never edit the `.res`. Keep one under 10,000 triangles, 2,400 when many are seen: shadows draw them twice.
- Flat games use pictures of sculpted things: `tools/hands.gd` makes `shared/hands.png`, `tools/visitor.gd` the child of From Here, both through `tools/photo.gd`. Hands are white, so that a game can tint them. They cost one draw call each.

## Cost

2.5 to 5 ms a frame on a PC with built-in graphics, Gathering Snow about 7. Shadows are in the group `shadows`, and `quality.gd` turns them off on slow phones. Not measured on a phone yet.
Flat games with a table take under 1 ms.

## Traps

- A mesh made with SurfaceTool needs `set_smooth_group(-1)` and `generate_normals()`, or its stone turns into stripes.
- No moon where the player looks for something round: in Swing Out it looked like a peg, in Over the Net like the ball.
- `Clay.loft()` must turn its corners clockwise and point its normals out. Look at a new body from close by: from far an inside-out one looks almost right.
- Too many small stars look like a broken television, and sparks on water look like seeds in Chain Bloom. Keep both few.
- White that was right without light burns out with it. `dress` makes it a little darker.
- Cloud seen from above needs little contrast, or it looks like rock.
- A crowd of round figures was 600,000 triangles. Cones with six sides are enough.
- A class must not be named like one of Godot's own (`Sky`).
