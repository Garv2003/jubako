# Jubako plan

Written 2026-12-30. Jubako (the Godot games collection in `godot/`) becomes the
only app in this repo. The original React Native Tilt Maze is removed; its game
already lives on inside Jubako as "Tilt Maze" (`godot/games/maze`).

## Where things stand

- Repo renamed `tilt-maze` to `jubako` on GitHub (public). `dev` and `main` are both at `bb8b65a`.
- Jubako 0.2.0: 202 game folders in `godot/games/`, Godot 4.8, Android package `dev.garvlabs.jubako` (APK and AAB presets). Runs on Windows; never tried on a phone.
- Checks: `godot/tests/` (rules, solvability, screens, fun, UI, speed, sound). CI `jubako.yml` runs them in 4 parts (public repo, so Actions minutes are free).
- Old app: React Native Tilt Maze 1.0.1, package `dev.garvlabs.tiltmaze`, published in `Garv2003/releases` as `tiltmaze-v1.0.1` and `tiltmaze-latest`. Installed only on the owner's phone.
- Godot is not installed on the Mac; development so far happens on Windows.

## Decisions needed

1. **Android package for Jubako.** Recommended: keep `dev.garvlabs.jubako` (new app, new keystore `~/.android-keys/jubako.jks`). Tilt Maze on the phone is uninstalled by hand; its progress does not carry over either way, because Godot stores scores differently. Alternative: ship Jubako as `dev.garvlabs.tiltmaze` with the old keystore so it installs over Tilt Maze.
2. **Update notice.** The README promises "no internet". Recommended: no in-app update check; the stable download link is the way to get updates. Alternative: an opt-in "check for updates" button that reads the `jubako-latest` release.
3. **Where release builds run.** Recommended: the Mac (install Godot 4.8 and its Android export templates once; JDK 17 and the Android SDK are already here) so signing keys never leave the machine. Alternative: Windows, with the same script.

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

## Phase 2: Android release pipeline for Godot

- New keystore `~/.android-keys/jubako.jks` + `jubako.properties` (mode 600, backed up with the others). Passwords are passed to Godot through `GODOT_ANDROID_KEYSTORE_RELEASE_*` environment variables, never written to `export_presets.cfg`.
- `scripts/release-android.sh`: bump `version/code` and `version/name` in `export_presets.cfg`, run `godot --headless --path godot --export-release "Android" build/android/jubako.apk`, check the signature with `apksigner verify`, write `changelog/<version>.md`, then publish to `Garv2003/releases` as `jubako-v<version>` plus the rolling `jubako-latest` (set its title before uploading, as the other apps do).
- `scripts/smoke-android.sh`: install on a phone or the `hz` emulator, launch `dev.garvlabs.jubako`, confirm it stays up for 20 s, stop the emulator it booted on exit.
- Stable link: `https://github.com/Garv2003/releases/releases/download/jubako-latest/jubako.apk`.

Done when: a signed 0.2.x APK is published and the stable link returns 200.

## Phase 3: first phone run

- Install on the owner's Android phone. Go through every tray; note games that are slow, too small to tap, or need a tilt sensor that misbehaves.
- Run `tests/speed.gd` and `tests/ui.gd` results against the phone findings; fix the worst offenders first.
- Check app size and cold-start time; trim assets if the APK is large.

Done when: no crashes, every game opens and closes, Back works everywhere.

## Phase 4: retire Tilt Maze

- `Garv2003/releases` README: replace the Tilt Maze row with Jubako; mark `tiltmaze` as retired. Keep the `tiltmaze-*` releases (they are never deleted).
- Uninstall Tilt Maze from the phone.
- Remove `~/.android-keys/tiltmaze.*` only after Jubako is installed and working; keep them in the encrypted backup.

## Later

- iOS, Windows, macOS and Linux builds (presets exist; no release flow yet).
- More games from `docs/game-designs*.md`, one at a time, each passing `tests/run.gd` and `tests/fun.gd`.
- Play Store listing (needs the AAB preset and a store account; not planned now).
