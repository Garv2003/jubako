---
title: Games registry
path: godot/games/registry.gd
status: 208 games
updated: 2026-12-30
---

# Games registry

`godot/games/registry.gd` lists every game in menu order. Each entry is
`[id, title, tray, score format]`, for example `["maze", "Tilt Maze", "Steer", "Level %d"]`.
A game lives in `games/<id>/<id>.gd`, with its checks and bot in `games/<id>/test.gd`.

## Trays (`GROUPS`)

Each tray has a colour (readable on black and under black text, differing in
lightness as well as hue; names are always shown too) and a musical key for its
sounds: Classics, Steer, Tap, Aim, Think, Numbers, Versus, Cards, Remember,
Together, Party.

## Other lists

- `CALM`: trays whose games wait for the player; the app stops drawing while nothing moves, to save battery.
- `LIVE`: games in calm trays that never stand still, so they always run at full rate.
- `MEDIUM`, `LONG`: how long one go takes, used by "Pick for me". Everything else is a few minutes.

To add a game, see [[runbooks/add-a-game]].
