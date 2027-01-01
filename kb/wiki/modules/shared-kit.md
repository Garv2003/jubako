---
title: Shared kit
path: godot/shared/
status: stable; games must not edit or copy it
updated: 2027-01-01
---

# Shared kit

Everything games have in common. Games use it as is; they never edit or copy
it. The full contract is in `docs/making-games.md` ("The shared kit").

| Area | Files |
|---|---|
| HUD, pause, scores, cues, effects | `hud.gd`, `fx.gd`, `sfx.gd`, `marks.gd`, `star_row.gd`, `tip.gd` |
| Look and drawing | `ui.gd` (accent, labels, buttons, 3D helpers), `shapes.gd` (cheap discs, rings, tiles), `sketch.gd`, `figures.gd` (characters), `pen.gd` (many strokes into one mesh), `stage/` (a 3D board under a lamp, see [[decisions/0007-lamp-stage]], and the places around and behind games, see [[decisions/0008-places-made-by-code]]), `mascot.gd`, `splash.gd` |
| Showing how to play | `ghost.gd`: a hand that plays the first move, for games with `show_how()`; shown at the first go, after two losses, and after two taps that did nothing |
| Input | `tilt.gd` (steering), `grid_input.gd` (boards and swipes), `aim.gd` / `fine_aim.gd` (slingshot shots), `walk_stick.gd` (one-finger walking), `letter_keys.gd` |
| Saved data | `save.gd` (best scores only go up), `going.gd` and `resume.gd` (unfinished games, see [[decisions/0009-carry-on]]), `settings.gd`, `quality.gd` |
| People round one device | `seats.gd` (one to four, a corner and button each), `people.gd`, `pass.gd`, `chairs.gd`, `page.gd`, `turned.gd`, `thumb.gd` (human-like presses for computer players) |
| Cards, dice, boards | `card_table.gd`, `cards.gd`, `bare_table.gd`, `dice.gd`, `board_duel.gd`, `board_race.gd`, `old_board.gd`, `joined.gd`, `signs.gd`, `discs.gd` |
| Words | `dictionary.gd` (24,700 English words), `words.gd`, `guess_words.gd`, `topics.gd` |
| Level games | `level_kit.gd` (button row, end stars, undo and hints) |
| Party night | `night.gd`, `evening.gd`, `crew.gd`, `round_table.gd` |

Rules every game follows (from `docs/making-games.md`): rules in `advance()`,
drawing in `refresh()`, one seeded `rng`, touch plus mouse plus keyboard, and the
speed budget for cheap phones (under about 200 draw calls, under 1 ms drawing).

Related: [[modules/tests]] (`shared.gd` checks this code).
