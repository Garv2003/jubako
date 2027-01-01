---
title: Steer games
made_by: godot/tests/wiki.gd
---

# Steer games

15 games. Made from the code by `tests/wiki.gd`, so do not edit this page:
change the comment at the top of the game and run the tool again.

## Tilt Maze (`maze`)

Tilt Maze: roll the marble to the ring without dropping into a pit. A gem off
the short way takes two seconds off the clock.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Roll to the ring, avoid the pits
- **Uses:** `figures`, `tilt`, `save`
- **Showing hand:** yes

## Sinkhole (`sinkhole`)

Sinkhole: roll to the rings. Every tile you leave shrinks and drops away for
a while, so your own path is the danger. Quick pickups build a chain.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Roll to the ring
- **Uses:** `shapes`, `tilt`

## Downdraft (`downdraft`)

Downdraft: you fall down a shaft, seen from above. Steer through the gap in
each floor. The circle shows where you would land on the next one.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Steer through the gaps
- **Uses:** `tilt`

## Tunnel Turn (`tunnel_turn`)

Tunnel Turn: you race along the inside of a tube. Steering turns the tube, so
you are always at the bottom. Slip through the opening in each wall. Passing
over an orange edge builds a chain.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Turn to the openings
- **Uses:** `tilt`

## Ski Line (`ski_line`)

Ski Line: downhill through the gates. Turning hard costs speed. Passing under
the flag, right beside a pole, gives speed, and a gate is worth your speed.
Three fast lanes in a row forgive the next miss.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Ski through the gates
- **Uses:** `tilt`
- **Showing hand:** yes

## Low Pass (`low_pass`)

Low Pass: fly a dart over ridges, between towers and through gates. The lower
you fly, the faster the score climbs. The ground itself is safe to skim.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Fly low for more points
- **Uses:** `tilt`

## Long Hop (`long_hop`)

Long Hop: a ball bounces forward on a steady beat. Steer the ring, which shows
where it will land, onto the next disc. Landing in the middle again and again
raises what a landing is worth. A small six-sided disc to the side is worth
more, but it is easier to miss.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Steer the ring onto the disc
- **Uses:** `tilt`

## Deep Line (`deep_line`)

Deep Line: a hook sinks between fish. The first one it touches bites, and on
the way up the aim turns round: now catch as many as you can. Deeper fish are
heavier and pay more.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `tilt`

## Long Tail (`long_tail`)

Long Tail: a smooth ribbon that never stops and grows with every dot. Circle
a dot before eating it and it pays five times as much, but the circle is
made of your own tail. Every eighth dot cuts the tail short. When it was
circled first, the piece falls apart into small bites.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Hold where the ribbon should go
- **Uses:** `figures`
- **Showing hand:** yes

## Snowball (`gathering_snow`)

Gathering Snow: roll a snowball through a tiny village. It picks up whatever
is smaller than itself. A little too big still works at full speed; far too
big knocks snow off.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Roll over things smaller than you
- **Uses:** `tilt`

## Into Wind (`into_wind`)

Into the Wind: a small race round three buoys. Nobody can sail straight at
the wind, so the way up is a zigzag. The dotted boat is the one to beat.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Steer in a zigzag against the wind
- **Uses:** `save`, `tilt`

## Back It Up (`back_it_up`)

Back It Up: reverse a small truck and its trailer into the bay. The truck
faces the player, so dragging up drives backwards, up the screen. Dots show
where the trailer would go.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag up to reverse, sideways to steer
- **Uses:** `save`, `tilt`

## Thick of It (`thick_of_it`)

The Thick of It: a firefly lights up a big shy bud, which scatters seeds in
slow patterns. The nearer the firefly, the more light the bud gets. Only the
white heart of the firefly can be hit, and seeds that only brush it give light.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag the firefly near the bud
- **Uses:** `figures`, `shapes`
- **Showing hand:** yes

## Feel a Way (`feel_your_way`)

Feel Your Way: a dark room and a lit door. A tap sends out a ring that shows
the walls it passes, and wakes the sleepers it passes. They walk to where the
ring was made, so do not stay there. Slipping past one that is awake pays, and
the gem lights up the whole room.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Tap to light up the walls
- **Uses:** `figures`, `shapes`, `walk_stick`
- **Showing hand:** yes

## Soft Shoes (`soft_shoes`)

Soft Shoes: slip past the night guards, take the cakes and leave by the door.
Small steps are silent, big ones are heard, and a meow draws guards near by.
Whoever is seen goes back to the start and drops the last cake.

- **Players:** 1. **One go:** ten minutes or so.
- **Hint:** Drag a little to walk softly
- **Uses:** `figures`, `save`, `shapes`, `level_kit`, `star_row`, `walk_stick`
- **Showing hand:** yes
