---
title: Play together on one Wi-Fi or hotspot
status: accepted
date: 2027-01-01
---

# 0010 Play together on one Wi-Fi or hotspot

**Context.** The owner asked that people can connect their phones over a hotspot or Wi-Fi and play with each other. [[decisions/0004-offline-no-internet]] said no network at all.

**Decision.** Phones may talk to each other on the network they share, and only while somebody has opened Play together. Still no internet, no accounts, no ads, no server. So 0004 now means: nothing leaves the local network.

- **What is played:** everybody plays the same game from the same start, each on their own screen. The best score wins the round, or the fastest to clear the level. 101 games for one person do this without code of their own (`RACE` in `registry.gd`).
- **Who decides:** the phone that opened the room. It deals the game and sends it whole, with the reader of [[decisions/0009-carry-on]].
- **Who is who:** animals (Cat, Rabbit and so on, see [[decisions/0012-players-are-animals]]), given in order. No names are asked for or sent.

## How phones find each other

ENet on UDP port 24545, and a small question and answer on 24546. A phone asks the whole network at once, then each address in turn, because a hotspot often keeps the first kind to itself. If that fails, people type the room number, which is the last part of the address, or the full address.

A phone that loses the line tries for a minute and gets its seat back by a secret number. Everyone needs the same version of the app.

## Safety

Anyone on the Wi-Fi can send to an open room. So only plain data is read (`bytes_to_var`), each message is checked for shape and size, only classes below `games/` and `shared/` are made, and only functions of our own scripts can sit on a button.

## Limits

- Not tried on real phones yet. Most at risk: finding each other on a hotspot, mobile data that takes the traffic away, and Android closing the line of a phone that sleeps.
- iPhone hotspots since iOS 18 often give phones no way to reach each other. The app says to use an Android phone or a router.
- Windows asks once whether Jubako may use the network.
- Boards such as chess and ludo, and hidden cards, still need one device. They come next: one phone for each seat.
- A phone of a person who cheats can send any score. Accepted: these are friends in one room.

Checked with `tests/together.gd`, which plays with two copies of the app on one computer, and by `tests/resume.gd`, which opens each of the 101 games as sent by a phone that is further.
