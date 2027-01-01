---
title: Aim games
made_by: godot/tests/wiki.gd
---

# Aim games

10 games. Made from the code by `tests/wiki.gd`, so do not edit this page:
change the comment at the top of the game and run the tool again.

## Ricochet (`ricochet`)

Ricochet: one shot has to break every target. The dotted line only shows the
first bounce; the rest is up to you. Targets are laid along a real shot, so
every board can be cleared.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Pull back, let go, hit every ring
- **Uses:** `save`

## Short Putt (`short_putt`)

Short Putt: nine holes of golf. The safe way round takes a few strokes, and
every hole also has a bank shot that goes in at once. The holes were made and
proved by test.gd and are kept in holes.txt, easiest group first.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Pull back and let go

## Bank Shot (`bank_shot`)

Bank Shot: hit the white ball so the orange one drops. Every cushion used on
the way pays extra. Grey balls slowly fill the table, and where the white ball
stops is where the next shot starts.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Sink the coloured ball

## Ten Down (`ten_down`)

Ten Down: ten frames of bowling. The ball follows the line you swipe, bend
included. Later frames bring strange pin layouts, a narrow lane and a moving
post. Pins are flat circles with a simple falling rule, so a throw always
plays out the same way.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Swipe up the lane to roll

## Skipstone (`skipstone`)

Skipstone: throw a stone over a lake and tap each time it meets the water.
Good taps keep its speed. Three throws, each worth skips times metres. The
open water is safe; the hoops add skips but have rocks beside them.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Pull back and let go

## Last Stone (`last_stone`)

Last Stone: slide four stones each up the ice. Only stones nearer the middle
than the other side's best one count. A stone thrown aside bends back, so it
can go round a guard, and rubbing the ice carries it farther.

- **Players:** 1 to 2. **One go:** a few minutes.
- **Uses:** `duel`, `discs`, `fine_aim`

## Thread Pair (`thread_pair`)

Thread the Pair: three coins on a desk. Flick one between the other two and
you go again; touch one or miss the way through, and the other side plays from
there. A coin that has gone through may also go into the goal.

- **Players:** 1 to 2. **One go:** a few minutes.
- **Uses:** `duel`, `shapes`, `discs`

## Hill & Wind (`hill_and_wind`)

Hill and Wind: two forts with a hill between them take turns to shoot. Pull
back to set angle and power, and allow for the wind. Shells dig craters, so
the hill can also be shot away. A fort takes three hits.

- **Players:** 1 to 2. **One go:** a few minutes.
- **Uses:** `sides`, `shapes`, `fine_aim`

## Catch Rain (`catch_rain`)

Catch the Rain: hot rocks fall on six tents. A tap in the sky opens an
umbrella there, but only a moment later, so aim where the rock will be. Only
three can be in use, and one that catches several rocks is worth far more.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Tap where the rock will be
- **Uses:** `shapes`

## Exactly Zero (`exact_zero`)

Exactly Zero: darts from 101 down to nothing. Hold and drag to aim a hand
that sways less the longer you wait, until it tires. Let go to throw. More
than you have left, and the whole turn is void.

- **Players:** 1 to 2. **One go:** a few minutes.
- **Uses:** `duel`, `turned`
