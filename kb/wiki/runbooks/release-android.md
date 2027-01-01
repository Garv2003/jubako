---
title: Release on Android
updated: 2026-12-30
---

# Release on Android

Done by the owner on the personal laptop ([[decisions/0003-builds-on-personal-laptop]]).

1. Raise `config/version` in `godot/project.godot` and `version/name` plus `version/code` (always +1) in both Android presets of `godot/export_presets.cfg`.
2. Run the checks ([[runbooks/run-and-check]]).
3. Export with the "Android" preset, signed with the Jubako release key. Give the keystore passwords through Godot's `GODOT_ANDROID_KEYSTORE_RELEASE_*` environment variables, never in the preset file.
4. Check the signature (`apksigner verify`) and install on a phone; open a few games from each tray and check Back.
5. Publish to `Garv2003/releases`: a release `jubako-v<version>` with `jubako-<version>.apk`, then update the rolling `jubako-latest` release (set its title first, then upload `jubako.apk` with `--clobber`).
6. Check that `https://github.com/Garv2003/releases/releases/download/jubako-latest/jubako.apk` returns 200.
7. Fast-forward `main` to `dev` and push both.

Package: `dev.garvlabs.jubako` ([[decisions/0002-own-android-package]]). Back up the release key.
