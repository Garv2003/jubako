---
title: How a game should feel
updated: 2027-01-01
---

# How a game should feel

`docs/making-games.md` holds the full bar. These are the lessons learned since.

- **Show, do not tell.** Give the game `show_how()`, so a hand plays the first move on the real board ([[modules/shared-kit]]).
- **Answer every useful touch with a sound.** Two taps without an answer make the hint come back. A working game with silent dead areas was taken for a broken one.
- **Characters have an outline you can name** when filled with plain white. Discs with two dots do not. Guards and cats are drawn from the front even on a floor seen from above, as from above they looked like beetles.
- **Movement shows weight:** a small wind-up, then the move, then a settle. Squash keeps the size of a thing. Never make the player wait for it: the next touch counts at once.
- **Effects in the middle.** Research found none and too much both do worse ([[research/what-we-lack]]).
- **Quiet games stop drawing** while nothing moves, so anything that moves by itself must ask for frames.

## Traps in the code

- A character of many parts, drawn part by part, cost 5 to 10 times the time of the whole game. `figures.gd` now makes each pose once into a mesh with `pen.gd`. Draw characters through it, and check with `tests/speed.gd`.
- A node starts to process by itself when it is ready, so `set_process(false)` belongs in `_ready()`, not in `_init()`.
- Half-clear drawings made of several parts show their seams. Shrink the drawing instead of fading it.
- Use a list of triangles for a tail or ribbon; a long polygon fails to split into triangles when it bends sharply.
- Text of size 0 is an error: skip it.
- In window tests of quiet games use `RenderingServer.force_draw(false)`: waiting for a frame can wait for ever.
