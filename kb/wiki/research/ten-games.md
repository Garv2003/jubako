---
title: Making the first ten games more fun
updated: 2027-01-01
---

# Making the first ten games more fun

Research of January 2027 into games like ours, then changes, for the ten games that also got characters. In short: they did not need more rules. They needed danger that can be seen, losses that feel fair, pay for nerve, and a small change every few seconds.

| Game | What changed | Why |
|---|---|---|
| `maze` | A gem off the short way takes 2 seconds off; the marble rolls into the ring; shorter countdown | No reward before the end, and none at it |
| `long_tail` | Every eighth dot cuts the tail; circled first, the piece becomes food. The tip of the tail does no harm | Relief from a growing danger |
| `ski_line` | The course comes in four kinds of stretches; three fast lanes forgive a miss; wider view at speed | Runs felt alike |
| `thick_of_it` | Patterns from a shuffled deck, pay for near misses, light to catch after every third bloom, easier after a lost heart | A fixed order made runs the same |
| `munch_maze` | Robots rest 5 s and hunt 20 s; narrow escapes multiply; tipping robots doubles; two treats | The rhythm of calm and hunt comes from Pac-Man |
| `soft_shoes` | A tap meows and draws guards; being seen costs one cake, not the room; near eyes are quick, far ones slow | Waiting, and trial and error |
| `feel_your_way` | Footsteps show in the dark; slipping past a sleeper pays; the gem lights the room | Danger must be seen, as many play without sound |
| `shove` | Boxes land with weight; holding undo runs back; four in a square count as stuck | Dead ends were noticed too late |
| `bus_queue` | The bus dips and leans; the last seat breathes; some people hide their sign | Danger by degrees, and something new later on |
| `picture_belt` | A rising note for each square; a bar under carts that will be full; the picture comes back at the end | The prize is the picture |

## What is measured, and what is a guess

- From sources: feedback near 100 ms and moves of 100 to 300 ms ([Nielsen Norman Group](https://www.nngroup.com/articles/animation-duration/)). Other numbers above are our own starting values.
- With the simulated players (`tests/fun.gd`, `tests/ages.gd`): Long Tail runs last longer for all ages. In Thick of It a child lasts less long than before, about 80 seconds against 100.
- The tools still call Tilt Maze, Soft Shoes and Munch Maze slow in places. Their bots do not go for gems and never meow, so only real players can tell.
- Not built yet, from the same research: several carts on the belt at once, a chase after being seen, a box that fills a hole, levels in waves of hard and easy.
