---
title: App shell
path: godot/boot.gd, godot/main.gd, godot/menu.gd, godot/party_night.gd
status: working on Windows; untested on phones
updated: 2026-12-30
---

# App shell

| File | Purpose |
|---|---|
| `boot.gd` / `boot.tscn` | First screen (`run/main_scene`). Shows the box while `main.tscn` loads behind it, so Windows never captures a blank taskbar picture. |
| `main.gd` | Shows the menu, opens one game at a time (`open_game`, `close_game`), handles Back, and fits the window on phones, tablets and desktops. Opens and closes Party night. |
| `menu.gd` | Home screen: the game to go on with, two other ways to start ("Pick for me" and Party night), one sideways row of cards per tray, "played lately" and untried games. A tray opens as its own page in its colour. Filters by players and length. |
| `party_night.gd` | Say who is there, play several games in a row, tap who won, see who wins the night. State lives in `shared/night.gd`. |
| `together.gd` | Play together: open or join a room on one Wi-Fi, pick games, see who wins. The talking is in `shared/room.gd`. See [[decisions/0010-play-together]]. |

A game is a scene script in `games/<id>/`; the shell knows games only through
[[modules/games-registry]]. Games talk back with `signal exit_requested`.

Start the app with `-- --games=maze,shove` to open those games one after another, for showing them to people.

Related: [[modules/shared-kit]], [[modules/tests]] (`ui.gd`, `drag.gd`, `screens.gd`, `night.gd` check this shell).
