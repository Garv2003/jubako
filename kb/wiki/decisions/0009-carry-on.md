---
title: Carry on with an unfinished game
status: accepted
date: 2027-01-01
---

# 0009 Carry on with an unfinished game

**Context.** The owner asked that people can play on where they left off, in all games. 200 games with their own code for it would be 200 places for mistakes.

**Decision.** One shared reader keeps every variable of a game as plain data and writes it into a newly opened copy (`shared/resume.gd`). Games need no code for it.

- **When:** on every pause. Leaving, closing the app and a phone taking it away all pause first. Goes of less than 3 seconds are not kept, and neither is Party night.
- **Where:** one file a game, `shared/going.gd`. It is written beside the old one and then renamed, with a checksum. Scores now do the same, and keep a copy from before.
- **Coming back:** the big card at home says Continue and other cards say "Not finished". The game opens behind a sheet that asks "Carry on?", so nothing moves before the player is ready.
- **Thrown away:** when the go ends or starts again, and after an update of the app, as rules may have changed.

## How it works

Pieces on the screen cannot be stored. So the copy first deals the same level with the same random numbers (`hud.dealt`), then gets the kept variables, then the place, colour and words of each piece it has a name for.

A game or shared part that makes pieces while it plays has a `resumed()` which makes them for the kept state: maze, munch_maze, feel_your_way, shove, stack, tippy_plate, downdraft, back_it_up, back_to_door, see_three, and `pass.gd`, `picks.gd`, `sketch.gd`. A new game that does this needs one too.

## Traps

- Write a list into a new list, never into the old one: it may be a table that all games share.
- A class kept inside a game needs default values in `_init`, or it cannot be made again.
- A function without a name (a lambda) on a button cannot be kept. Use a method, with `bind` for what goes into it.
- A kept time from `Time.get_ticks_msec()` means nothing after a restart. Count with delta.

Checked with `tests/resume.gd` (numbers, all 200 games) and `tests/carry_on.gd` (pictures). Keeping takes 5 to 25 ms on a PC. Not tried on a phone yet.
