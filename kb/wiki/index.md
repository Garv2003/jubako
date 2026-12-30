---
title: Jubako knowledge base
updated: 2026-12-30
---

# Jubako knowledge base

Start with [[overview]]. Every page is listed here; [[log]] records changes.

## Overview
- [[overview]] — what Jubako is, where it stands, how the repo is laid out

## Modules
- [[modules/app-shell]] — boot, home screen, opening and closing games, Party night
- [[modules/games-registry]] — the list of games, trays, colours and calm games
- [[modules/shared-kit]] — what every game uses: HUD, input, save, seats, cards, words
- [[modules/tests]] — the Godot check tools and what each one proves

## Decisions
- [[decisions/0001-godot-replaces-react-native]] — Jubako in Godot replaces the React Native Tilt Maze
- [[decisions/0002-own-android-package]] — Jubako ships as `dev.garvlabs.jubako`
- [[decisions/0003-builds-on-personal-laptop]] — APKs are built and signed on the owner's personal laptop
- [[decisions/0004-offline-no-internet]] — no ads, accounts or network; scores stay on the device

## Runbooks
- [[runbooks/run-and-check]] — play it and run the checks
- [[runbooks/add-a-game]] — add one game to the box
- [[runbooks/release-android]] — build, sign and publish an Android release
