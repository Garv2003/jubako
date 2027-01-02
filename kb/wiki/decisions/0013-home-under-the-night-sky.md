---
title: The app is a night too
status: accepted
date: 2027-01-02
---

# 0013 The app is a night too

**Context.** The games became real places at night, but the home screen was made of flat blocks in bright colours, and a group opened as a whole page in its colour. It looked like another app.

**Decision.** Home, lists, Party night, Play together and every pop-up are dark slabs with a thin edge of light under the night sky of the games. Colour is kept for the one button to press next, the line under a game's name and the open tab. On a page the sky takes some of the colour of its group.

## How it works

- `assets/home_sky.png` is a photo of the games' own sky, mountains and castle (`tools/home_sky.gd`). A real sky costs 4 to 7 ms a frame, the picture nearly nothing.
- `shared/home_sky.gd` puts the castle right behind the edge of the first card (`ground`) on every screen, and moves slower than the list.
- `Ui.slab` is the look of cards, trays and pop-ups. In `sheet.gd` the kind DARK means "press this next" and takes the colour of the game.

## Traps

- `UV` is not 0 to 1 on a `TextureRect` that covers and crops: round corners in a shader need STRETCH_SCALE.
- A picture loaded inside a draw call is gone before it is shown. Keep it in a variable.
