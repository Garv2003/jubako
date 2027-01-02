# Jubako

One offline app with many small games, 2D and 3D, for one person, two people or
a whole table. Built with Godot 4.8 for Android, iOS, Windows, macOS and Linux.
Early in development: it runs on Windows, and has not been tried on a phone yet.

Games sit in coloured trays by what you do in them: steer, tap, aim, think,
numbers, versus, cards, remember and together. The full list, with who can play
each game, is [godot/games/registry.gd](godot/games/registry.gd).

No ads, no accounts, no internet. Best scores stay on the device. Phones on one
Wi-Fi or hotspot can play together.

## What is in this repo

- `godot/`: Jubako itself. See [godot/README.md](godot/README.md) to run and check it.
- `docs/`: the plan, the game-making guide and game designs. Index: [docs/README.md](docs/README.md).
- `kb/wiki/`: how the app is put together, the decisions behind it, and how to run, check and release it. Start at [kb/wiki/index.md](kb/wiki/index.md). AI helpers start at [CLAUDE.md](CLAUDE.md).
- `docs/making-games.md`: how a game is built and what it must live up to.
- `docs/game-designs.md`, `docs/game-designs-2.md`, `docs/game-designs-3.md` and `docs/game-designs-4.md`: game designs.

The original React Native Tilt Maze was removed on 2026-12-30; its game lives
on inside Jubako as Tilt Maze in the Steer tray. Its old releases (`tiltmaze`)
stay in `Garv2003/releases`.

## License

Code is MIT. Artwork, sounds and names are not; see [LICENSE](LICENSE).
