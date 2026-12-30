---
title: Jubako in Godot replaces the React Native Tilt Maze
status: accepted
date: 2026-12-30
---

# 0001 Jubako in Godot replaces the React Native Tilt Maze

**Context.** The repo began as Tilt Maze, one marble game in Expo and React Native (1.0.1, package `dev.garvlabs.tiltmaze`). From 2026-12-25 it grew a Godot app with many games, first called Monobox, then Jubako. The marble game now lives inside Jubako as `maze` in the Steer tray.

**Decision.** Jubako is the only app. The React Native app is removed from the repo (phase 1 of `docs/plan.md`): its source, Expo and Yarn config, old assets, scripts, changelog and its CI workflow. Its published releases (`tiltmaze-*` in `Garv2003/releases`) stay and are never deleted.

**Consequences.** One engine and one set of checks. The repo leaves the shared Expo stack of the other apps. Tilt Maze progress on the phone does not carry over.
