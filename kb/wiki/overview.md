---
title: Overview
updated: 2026-12-30
---

# Overview

Jubako (重箱, a stacked box) is one offline app holding many small 2D and 3D
games for one person, two people or a whole table. It is built with Godot 4.8
for Android, iOS, Windows, macOS and Linux. Repo: `Garv2003/jubako` (public;
renamed from `tilt-maze` on 2026-12-27).

## Where it stands (2026-12-30)

- Version 0.2.0 (`godot/project.godot`, `godot/export_presets.cfg`).
- 200 games in the registry, in 11 trays: Classics 15, Steer 15, Tap 17, Aim 10, Think 35, Numbers 10, Versus 26, Cards 15, Remember 7, Together 27, Party 23.
- Runs on Windows. Not yet tried on a phone; the first Android build is the owner's next step ([[runbooks/release-android]]).
- The original React Native Tilt Maze still sits at the repo root until phase 1 of `docs/plan.md` removes it ([[decisions/0001-godot-replaces-react-native]]). Its game lives on as the `maze` game in the Steer tray.

## Repo layout

| Path | Holds |
|---|---|
| `godot/` | The app: [[modules/app-shell]], `games/` ([[modules/games-registry]]), `shared/` ([[modules/shared-kit]]), `tests/` ([[modules/tests]]), `assets/` |
| `docs/` | Plan, the game-making guide, game designs |
| `kb/wiki/` | This knowledge base |
| `.github/workflows/jubako.yml` | CI: imports the project and runs `tests/run.gd` in 4 parts on push and PR |

## Branches

`dev` is where work happens; `main` is fast-forwarded to `dev` when work is ready.
