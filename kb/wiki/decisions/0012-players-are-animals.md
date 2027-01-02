---
title: Players are animals
status: accepted
date: 2027-01-02
---

# 0012 Players are animals

**Context.** Players were a disc, a square, a triangle and a diamond. They were easy to tell apart, but the owner found the characters of the older games poor: signs are not characters.

**Decision.** Each player is a sculpted animal head with the old sign on a small badge. In order: cat, rabbit, bear, duck, pig, owl, frog, panda, dog, lion. Sentences use the same names ("Rabbit's turn").

## How it works

- `Seats.mark` and `Marks.draw` draw the animal with its badge, so every game gets it without a change. Under a radius of 14 only the sign is drawn (`symbol`).
- `Seats.token` is the animal on a heavy lit stone, `Seats.mirror` its picture in ice or water. Draw all mirrors before the first token, or they lie on top of a neighbour.
- `Shapes.stone`, `lit`, `sphere` and `shadow` are pictures with the light in them (`tools/stones.gd`), at the cost of a flat disc.
- `Ice.rink` and `Ice.disc` (`shared/ice.gd`) are a frozen lake as a floor, one call to the graphics card.
- The chess set is turned and carved by `tools/chessmen.gd`, and used by two games.

## Traps

- The order is in three places: `Faces.PLAYERS`, `Seats.NAMES`, `Night.NAMES`.
- The badge stays: it tells players apart without good eyes for faces.
- Do not name a function `sign`: Godot has one.
