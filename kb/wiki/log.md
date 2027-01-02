---
title: Log
updated: 2027-01-01
---

# Log

## [2026-12-25] phase | Monobox started in Godot
First games (Tilt Maze, Block Drop), the shared kit, saved scores and a game grid.

## [2026-12-27] phase | Renamed to Jubako
Repo renamed `tilt-maze` to `jubako`; version 0.2.0 with Party night, a desktop window and five levels for the board games.

## [2026-12-30] decision | Drop the React Native app; builds on the personal laptop
See [[decisions/0001-godot-replaces-react-native]], [[decisions/0002-own-android-package]], [[decisions/0003-builds-on-personal-laptop]]. Knowledge base created.

## [2026-12-30] phase | React Native app removed
Phase 1 of `docs/plan.md`: React Native source, Expo and Yarn config, old assets, scripts, changelog, `verify.yml` and its doc removed. `godot/` unchanged.

## [2027-01-01] phase | 0.3.0: characters and a hand that shows how to play
First ten games: maze, munch_maze, soft_shoes, shove, long_tail, ski_line, bus_queue, picture_belt, feel_your_way, thick_of_it. Every quiet game now answers taps that do nothing.

## [2027-01-01] knowledge base | Rules, games, design and research
`CLAUDE.md` tells AI helpers how to read and keep these pages. Game pages are made by `tests/wiki.gd`. Added [[design/feel]], [[research/what-we-lack]], and decisions 5 and 6.

## [2027-01-01] phase | 0.4.0: ten games made more fun
See [[research/ten-games]]. Characters are drawn as one mesh each.

## [2027-01-01] decision | 0.5.0: Shove in 3D under a lamp
A trial, see [[decisions/0007-lamp-stage]].

## [2027-01-01] phase | 0.6.0: four more games under the lamp
maze, munch_maze, feel_your_way and soft_shoes, with new characters, cracked stone and furniture. See [[decisions/0007-lamp-stage]].

## [2027-01-01] phase | 0.7.0: the first ten games are all in 3D, and softer buttons
long_tail, ski_line, bus_queue, picture_belt and thick_of_it. Buttons look like keys with a thick lower edge (`Ui.key`). See [[decisions/0007-lamp-stage]].

## [2027-01-01] phase | 0.8.0: 52 games have a real place
Snow mountains, sea, city, stadium, forest and sky behind 43 games, next to the nine that were under the lamp already. See [[decisions/0008-places-made-by-code]].

## [2027-01-01] phase | 0.9.0: carry on with an unfinished game
All 200 games. Scores are written safely too. See [[decisions/0009-carry-on]].

## [2027-01-01] phase | 0.10.0: play together on one Wi-Fi or hotspot
101 games, up to ten phones. See [[decisions/0010-play-together]].

## [2027-01-01] phase | 0.11.0: a better night, and places for 46 more flat games
Boards and cards lie on a table at night. See [[decisions/0008-places-made-by-code]].

## [2027-01-01] phase | 0.12.0: real cars, lorries, football players and shaded flat characters
Back It Up, Drift Ring, Swing Load, Spot Kick, Crossroads, Over the Net, Keep Them Up. See [[research/words-for-real-looks]].

## [2027-01-01] phase | 0.13.0: people with one skin, faces, hands and bones
Spot Kick, Ski Line, Shove, Feel Your Way, Bus Queue. New `tools/people.gd`, `tools/sculpt.gd`, `shared/people/`. See [[research/words-for-real-looks]].

## [2027-01-02] phase | 0.14.0: sculpted hands, a child, a burglar cat, guards and bus passengers
Stone Paper Scissors, Hand Cricket, From Here, Soft Shoes, Bus Queue. See [[decisions/0008-places-made-by-code]].

## [2027-01-02] phase | 0.15.0: real grass, snow, earth and trees, and a place for all 200 games
New `tools/ground.gd` and `tools/fans.gd`. See [[decisions/0008-places-made-by-code]]. Designs for the next 50 games are in `docs/game-designs-4.md`.

## [2027-01-02] decision | 0.16.0: a sky in its own colours, with true northern lights
See [[decisions/0011-sky-in-its-own-colours]].

## [2027-01-02] phase | 0.16.0: castles, real houses, sculpted animals, and eight new games
Stone by stone castles and crags, city blocks with ledges and tanks, a sheep, a sheepdog and a bird. New games: All the Way, Patchwork, Spot Rules, Bend Light, Camp Site, Lamp Rooms, Gear Up, Make a Ten. 208 games now. See [[research/words-for-real-looks]] and [[decisions/0008-places-made-by-code]].

## [2027-01-02] phase | A furnished hotel, stations with railcars, and a castle wall to roll on
Lift Duty (guests from `tools/fans.gd -- guests`), Short Lines (houses from `tools/castles.gd -- houses`), Knife Edge and Low Pass (a wall shader of their own). See [[research/words-for-real-looks]].

## [2027-01-02] phase | Eight sculpted animal heads
Cat, dog, rabbit, pig, bear, owl, frog and duck, calm and found out, for One Is Lying and Corner the Hare: `tools/heads.gd`, `shared/people/faces.gd`. Dark fur needs a tone of 0.6 or more, or it drowns in the night.

## [2027-01-02] decision | Players are animals, on lit stones, on ice
Seen by every game with seats or marks; a frozen lake in four games, a wooden rowing boat, and a carved chess set on marble. See [[decisions/0012-players-are-animals]].

## [2027-01-02] decision | The app is a night too
New home, lists, Party night, Play together and pop-ups. See [[decisions/0013-home-under-the-night-sky]].

## [2027-01-02] change | Four weak old games
Over the Net: a sculpted cat and bear on a beach (`tools/netters.gd`). When It Looks: a feathered owl and the four players on all fours (`tools/yard.gd`). See Three: houses with ledges and lit windows in a sleeping town. Little Island: turf, sand and rock (`isle.gdshader`). Trap: a lower camera in See Three hides plots from the finger, so it stays at 68 degrees.

## [2027-01-02] change | Real kicks and dives, 216 games
Spot Kick moves as the studies describe ([[research/how-people-move]]), with a real ball. Loose Knots, Here Cat, Tongue Out and Back to the Door have sculpted animals (`tools/from_above.gd`). Eight new games: Hex Heaps, Screw Loose, Ant Line, Down the Hole, Yarn Ends, Tidy Shelf, Merge Orders, Pile of 3. `hex_heaps/stamp.gd` is also used by Screw Loose, Ant Line and Down the Hole.
