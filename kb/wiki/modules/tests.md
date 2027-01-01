---
title: Check tools
path: godot/tests/
status: all run by hand, on the PC
updated: 2027-01-01
---

# Check tools

Run from the repo root as `godot --headless --path godot -s tests/<tool>.gd -- [ids]`
(tools marked "window" need a real display: drop `--headless`). Run one Godot
process at a time.

| Tool | What it tells you |
|---|---|
| `run.gd` | Rules work, every level can be solved, it fits every screen. All games, or the ids given; `--part=N/4` splits it for CI. |
| `kit.gd` | The `t` object handed to each `games/<id>/test.gd`. |
| `shared.gd` | Checks for the shared kit. |
| `shot.gd` (window) | Bot plays and saves a strip of pictures: start, 3 s, 10 s, 25 s, end. |
| `speed.gd` (window) | Cost per frame while the bot plays. |
| `fun.gd` | Usual reasons a game is dull: dead time, no rewards, skill that does not pay. |
| `ages.gd` | How long first runs last for simulated players of 10, 20, 24 and 50. |
| `person.gd` | Human limits for the bots (late, unsteady, sometimes wrong). |
| `trial.gd`, `thumb` | Whole four-seat matches of one-button games. |
| `pass_bot.gd`, `guest.gd`, `watch.gd` | Party games that pass the device: pace, leaks of secrets, cut-off text. |
| `night.gd` | Every Party night game starts with the right people and says who won. |
| `ui.gd` | Buttons big enough and named, focus kept in pop-ups, Esc and Back. |
| `help.gd` (window) | The hand comes when it should, stays on the screen and goes at a touch; empty taps get an answer. |
| `fingers.gd` (window) | Plays games through the real app with touches only; finds games that do not react. |
| `together.gd` | Two copies of the app play together on this computer. `--out=<folder>` with a window saves pictures. |
| `resume.gd` | Every game is kept, opened again and played on beside the first one: both stay the same. Also damaged files. |
| `carry_on.gd` (window) | The same through the real app, compared in pictures. |
| `drag.gd` | Real mouse and finger drags on the home screen. |
| `screens.gd` | The app on many screen sizes; nothing sticks out. |
| `wiki.gd` | Writes `kb/wiki/games/` from the code and checks every page and link here. |
| `listen.gd` | Loudness, clicks, tuning, what a phone speaker can play. |
| `make_icons.gd`, `make_sounds.gd`, `doodle.gd` | Generate icons, sounds and menu pictures. |

A failing check means fix the game, not loosen the check. See [[runbooks/run-and-check]].
