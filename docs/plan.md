# Jubako plan

Written 2026-12-30. Jubako (the Godot games collection in `godot/`) becomes the
only app in this repo. The original React Native Tilt Maze is removed; its game
already lives on inside Jubako as "Tilt Maze" (`godot/games/maze`).

## Where things stand

- Repo renamed `tilt-maze` to `jubako` on GitHub (public). `dev` and `main` are both at `bb8b65a`.
- Jubako 0.2.0: 202 game folders in `godot/games/`, Godot 4.8, Android package `dev.garvlabs.jubako` (APK and AAB presets). Runs on Windows; never tried on a phone.
- Checks: `godot/tests/` (rules, solvability, screens, fun, UI, speed, sound). CI `jubako.yml` runs them in 4 parts (public repo, so Actions minutes are free).
- Old app: React Native Tilt Maze 1.0.1, package `dev.garvlabs.tiltmaze`, published in `Garv2003/releases` as `tiltmaze-v1.0.1` and `tiltmaze-latest`. Installed only on the owner's phone.
- Godot is not installed on the work Mac; development and APK builds happen on the personal laptop.

## Decisions

- **Android package:** `dev.garvlabs.jubako`, its own app. Tilt Maze on the phone is uninstalled by hand.
- **Builds and signing (2026-12-30):** the owner builds and signs the Jubako APK on their personal laptop. The signing key lives only there, never on the work Mac and never in GitHub. Back it up with the other Android keys; a lost key means installed copies can never update.

## Phase 1: remove the React Native app (one commit on `dev`)

Delete:
- `App.tsx`, `app.json`, `babel.config.js`, `tsconfig.json`, `package.json`, `yarn.lock`, `.eslintrc.js`, `.prettierrc.js`
- `src/`, `assets/` (RN icons, splash and sounds; Jubako has its own in `godot/assets/`), `changelog/`, `release.env`
- `scripts/` (all nine are for the RN app: levels, physics, icons, sounds, release, smoke)
- `.github/workflows/verify.yml` (runs `yarn verify`)
- `docs/tilt-maze-react-native.md`
- Local only, untracked: `android/`, `node_modules/`, `dist/` (the 1.0.1 APK is already published)

Keep: `godot/`, `docs/making-games.md`, `docs/game-designs*.md`, `LICENSE`, `.gitattributes`, `.github/workflows/jubako.yml`.

Update: `README.md` (Jubako only), `.gitignore` (drop the Expo lines, add Godot `build/` and keystore patterns).

Done when: `git ls-files` shows only Jubako files, the README has no React Native steps, and the Godot checks still pass in CI.

## Phase 2: Android builds (owner, on the personal laptop)

- Build and sign with Godot's Android export there.
- Publish to `Garv2003/releases` as `jubako-v<version>` plus the rolling `jubako-latest`, so the stable link `https://github.com/Garv2003/releases/releases/download/jubako-latest/jubako.apk` works.
- First phone run: every tray opens and closes, Back works, nothing too slow or too small to tap.

## Phase 3: retire Tilt Maze

- `Garv2003/releases` README: replace the Tilt Maze row with Jubako; mark `tiltmaze` as retired. Keep the `tiltmaze-*` releases (they are never deleted).
- Uninstall Tilt Maze from the phone.
- Remove `~/.android-keys/tiltmaze.*` only after Jubako is installed and working; keep them in the encrypted backup.

## Later

- iOS, Windows, macOS and Linux builds (presets exist; no release flow yet).
- More games from `docs/game-designs*.md`, one at a time, each passing `tests/run.gd` and `tests/fun.gd`.
- Play Store listing (needs the AAB preset and a store account; not planned now).
