---
title: Jubako knowledge base
updated: 2027-01-01
---

# Jubako knowledge base

Start with [[overview]]. Every page is listed here; [[log]] records changes. Rules for
keeping this up to date: `CLAUDE.md` in the root of the repo.

## Overview
- [[overview]] — what Jubako is, where it stands, how the repo is laid out

## Modules
- [[modules/app-shell]] — boot, home screen, opening and closing games, Party night
- [[modules/games-registry]] — the list of games, trays, colours and calm games
- [[modules/shared-kit]] — what every game uses: HUD, input, save, seats, cards, words
- [[modules/tests]] — the Godot check tools and what each one proves

## Games
Every game: what it is, who can play, what it uses. Made from the code.
- [[games/classics]]
- [[games/steer]]
- [[games/tap]]
- [[games/aim]]
- [[games/think]]
- [[games/numbers]]
- [[games/versus]]
- [[games/cards]]
- [[games/remember]]
- [[games/together]]
- [[games/party]]

## Design
- [[design/feel]] — what makes a game feel right, and traps met so far

## Research
- [[research/ten-games]] — what was changed in the first ten games, and why
- [[research/words-for-real-looks]] — how to ask an AI helper for real looks, and what worked here
- [[research/what-we-lack]] — what to improve next, in order, with sources
- [[research/how-people-move]] — phases of a kick and a dive, feet that do not slide

## Decisions
- [[decisions/0001-godot-replaces-react-native]] — Jubako in Godot replaces the React Native Tilt Maze
- [[decisions/0002-own-android-package]] — Jubako ships as `dev.garvlabs.jubako`
- [[decisions/0003-builds-on-personal-laptop]] — APKs are built and signed on the owner's personal laptop
- [[decisions/0004-offline-no-internet]] — no ads, accounts or internet; scores stay on the device (see 0010 for the local network)
- [[decisions/0005-black-white-one-colour]] — the look
- [[decisions/0006-no-github-builds]] — checks and builds on the PC only
- [[decisions/0007-lamp-stage]] — stone under one lamp: which games have it, its parts, and how it stays fast
- [[decisions/0008-places-made-by-code]] — mountains, sea, sky and cities behind the games, all made by code
- [[decisions/0009-carry-on]] — every game can be played on later: how it is kept, and what a new game needs
- [[decisions/0010-play-together]] — phones on one Wi-Fi or hotspot play the same game at once
- [[decisions/0011-sky-in-its-own-colours]] — blue night, coloured stars and true northern lights; all else keeps one colour
- [[decisions/0012-players-are-animals]] — each player is a sculpted animal on a lit stone; the old sign is its badge
- [[decisions/0013-home-under-the-night-sky]] — home, lists and pop-ups: dark slabs under the sky of the games

## Runbooks
- [[runbooks/run-and-check]] — play it and run the checks
- [[runbooks/add-a-game]] — add one game to the box
- [[runbooks/release-android]] — build, sign and publish an Android release
