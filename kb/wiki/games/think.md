---
title: Think games
made_by: godot/tests/wiki.gd
---

# Think games

49 games. Made from the code by `tests/wiki.gd`, so do not edit this page:
change the comment at the top of the game and run the tool again.

## All White (`all_white`)

All White: tapping a tile flips it and its neighbours. Turn the board white.
Boards are made by tapping a white board, so every one can be solved.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Make every tile white
- **Uses:** `grid_input`, `save`

## Tip Over (`tip_over`)

Tip Over: roll a 1x1x2 block over floating tiles and stand it up in the hole.
Every roll can be rolled back, and a fall only costs the move, so no board
can be spoiled.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Swipe to roll. stand in the hole
- **Uses:** `grid_input`, `save`

## Full Coat (`full_coat`)

Full Coat: a paint ball slides until something stops it and coats the floor
on its way. Coat every tile. No room has a spot you cannot get back from, so
there is no way to lose.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Swipe to coat every tile
- **Uses:** `grid_input`, `save`

## Snug Fit (`snug_fit`)

Snug Fit: fill the box exactly with odd pieces. Pieces keep their direction,
click home when they are near a place that fits, and can always be taken out
again.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag the pieces into the box
- **Uses:** `save`

## Safe Steps (`safe_steps`)

Safe Steps: a number counts the traps touching it. Open every other tile. No
board needs a guess, and one shield forgives a slip.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Numbers count the traps touching them
- **Uses:** `grid_input`, `save`

## Way Out (`way_out`)

Way Out: blocks only slide along their own length. Clear the column so the
arrow bar can leave at the top.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Slide the arrow bar out at the top
- **Uses:** `shapes`, `save`

## Black Ice (`black_ice`)

Black Ice: you slide until something stops you. Come to a stop exactly on the
ring. Thin ice turns to rock once you have crossed it.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Swipe to slide and stop on the ring
- **Uses:** `grid_input`, `save`

## Leakproof (`leakproof`)

Leakproof: tap a pipe to turn it. Join every pipe to the tap so that
no end is left open. Later boards also join across opposite edges.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Turn the pipes and leave no gaps
- **Uses:** `grid_input`, `save`

## Shove (`shove`)

Shove: push every box onto a mark. You can push but never pull. A box stuck in
a corner turns grey, and undo takes back one push at a time.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Swipe to push the box onto the mark
- **Uses:** `grid_input`, `save`
- **Showing hand:** yes

## Even Odds (`even_odds`)

Even Odds: every row and column is half discs and half rings, and never
three alike side by side. Two rules, one answer, no guessing.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `save`, `grid_input`

## Last Peg (`last_peg`)

Last Peg: a peg jumps over its neighbour into a hole, and the neighbour is
gone. Leave only one. Boards are made backwards from the last peg, so all of
them can be solved, and every jump can be taken back.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `save`

## Turntable (`turntable`)

Turntable: a sculpture of cubes floats before a wall with a hole in it. Turn
it by quarter turns until its outline would fit, then tap to send it at the
wall. You see it from the side, so the outline has to be worked out in your
head. Using the fewest turns pays double.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Swipe to turn. tap to send it
- **Uses:** `grid_input`

## One More (`one_more_room`)

Room for One More: lay three pieces on the board, then get three more. Full
rows and columns vanish, and two at once pay triple.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag the pieces onto the board
- **Uses:** `shapes`

## Pour Over (`pour_over`)

Pour Over: sort layers of patterned liquid. Tap a glass, then the one to pour
into. A spare glass is always there, but taking it costs the star.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Tap a glass, then where to pour
- **Uses:** `shapes`, `save`

## Arrow Tangle (`arrow_tangle`)

Arrow Tangle: bent arrows lie all over the board. Tap one and it slides out
the way it points, its tail following, unless something is in front of it.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Tap an arrow with a free way
- **Uses:** `shapes`, `save`, `grid_input`

## Right Door (`right_door`)

Right Door: slide the blocks around a crowded room. Each one leaves only
by the door with its own sign, and only where the gap is wide enough.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Slide each block to its own sign
- **Uses:** `shapes`, `save`, `signs`, `joined`

## Picture Belt (`picture_belt`)

Picture Belt: a picture made of small squares, with a belt round it. Send
out a cart: on its trip it takes squares with its own sign that lie open,
as many as its number says. Carts that come back with room wait in one of
five places and can be sent again. A bar under a cart says it would come back
full.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Send a cart to take its sign
- **Uses:** `shapes`, `save`, `signs`
- **Showing hand:** yes

## Bus Queue (`bus_queue`)

Bus Queue: tap somebody who can walk out of the crowd. They board when their
sign is on the bus that waits, otherwise they sit on the bench until their
own bus comes. The bench has five seats. In some levels a few people hide their
sign until they can walk out.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Fill the bus with its own sign
- **Uses:** `shapes`, `save`, `grid_input`, `signs`
- **Showing hand:** yes

## Short Lines (`short_lines`)

Short Lines: villages want to visit each other. Draw a line between two of
them and a little train runs to and fro on it. People change trains by
themselves until they reach a village with the sign they carry. A short line
brings its train back sooner. Time stands still while a line is being drawn.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag from one house to another
- **Uses:** `shapes`, `signs`

## Stand Guard (`stand_guard`)

Stand Guard: beetles walk down a garden path to your picnic. Four animals
keep them off, each with a reach of its own shape: the cat all round, the
frog in straight lines, the stork only far away, and the snail slows them
down. There are never more than these four, so carry them where they are
needed while the beetles pass.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag the animals next to the path
- **Uses:** `shapes`

## From Here (`from_here`)

From Here: bits of wire hang in the air. Turn them until, from one place,
they line up into a picture. Whoever names the picture before that goes on
two pictures instead of one.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag to turn. find the picture
- **Uses:** `save`, `shapes`

## One Letter (`one_letter`)

One Letter: climb from one word to another by changing a single letter at a
time, with a real word on every rung. The ladder shows as many free rungs as
a short climb needs, so its height is the goal for three stars.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Change one letter to make a new word
- **Uses:** `save`, `shapes`, `dictionary`, `letter_keys`, `star_row`

## Wind a Word (`winding_words`)

Winding Words: draw a line through neighbouring letters to spell a word. The
letters used vanish and new ones fall in. Burning letters eat their way down
a row with every word; one left at the bottom ends the run. Short words bring
more fire, long ones put it out. There is no clock.

- **Players:** 1. **One go:** long.
- **Hint:** Draw a line through letters to spell
- **Uses:** `shapes`, `dictionary`

## Secret Signs (`secret_letters`)

Secret Letters: an old saying in which every letter is a shape. Choose a
shape, press the letter it stands for, and it fills in everywhere. The
meaning in plain words is a free clue; a second slip and every hint cost a star.

- **Players:** 1. **One go:** ten minutes or so.
- **Hint:** Which letter is this shape?
- **Uses:** `save`, `shapes`, `letter_keys`, `star_row`

## Four Groups (`four_groups`)

Four Groups: sixteen words on luggage tags belong to four things. Pick four
that go together and send them off. Finding the trickiest group early earns a
bonus star. Four that would fit, but are needed elsewhere, are no mistake.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Pick four words that belong together
- **Uses:** `save`, `shapes`, `signs`, `star_row`

## One Lies (`one_lies`)

One Lies: a few animals each say something about a small trouble, and one of
them is lying (later two). Tap the one who did it. Tapping what somebody says
notes it as a lie or as true. A wrong guess tells why it cannot be.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** One is lying. tap who did it
- **Uses:** `save`, `shapes`, `star_row`

## Join Pairs (`join_pairs`)

Join the Pairs: every flower wants to be joined to its twin by a vine. Vines
never cross, and no bed of the garden may stay bare.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Draw a vine from flower to twin
- **Uses:** `shapes`, `save`, `level_kit`

## Loose Knots (`loose_knots`)

Loose Knots: a net of ropes is in a mess. Drag the knots until no two ropes
cross. A knot looks worried as long as one of its ropes is caught.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag the knots until no ropes cross
- **Uses:** `shapes`, `save`, `level_kit`

## Turn a Room (`turn_the_room`)

Turn the Room: give the whole room a quarter turn, and everything loose
falls. The key has to fall out through the door. Cats always land on their
feet.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Turn the room. drop the key through the door
- **Uses:** `shapes`, `save`, `level_kit`

## Fold It Flat (`fold_flat`)

Fold It Flat: fold a sheet of paper until it fills the outline. Drag a bit of
paper to where it should land. When the shape is right it opens its eyes.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag the paper to fold it
- **Uses:** `shapes`, `save`, `level_kit`

## Even Split (`even_split`)

Even Split: cut an odd shape into equal parts with one swipe. First halves,
then thirds, then halves that must also share out the berries. Ten shapes,
and the score is how close you came.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Swipe across: two equal halves
- **Uses:** `shapes`, `star_row`

## Three of Me (`three_of_me`)

Three of Me: walk, stand on plates, then rewind. The earlier self does it all
again while the next one does something else. One of them has to reach the
door. Time only goes on when somebody takes a turn.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `save`, `level_kit`

## Robot Walk (`walk_through`)

Walk It Through: give a small robot all its orders first, then press Go and
watch. Every lamp it walks on lights up. A long plain list works; three stars
want a short plan that repeats itself.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `save`, `level_kit`

## Take All (`take_them_all`)

Take Them All: a few pieces on a small board. Every move has to take a
piece, until one is left. A piece points where it can go, and a touch shows
all its moves, so nobody has to know them. Boards are made backwards from the
last piece.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `save`, `level_kit`

## My Island (`little_island`)

Little Island: twenty-five tiles come one by one, and each is worth more
beside the right neighbours. A touch shows what a place is worth, a second
touch builds there. A pull turns the island.

- **Players:** 1. **One go:** ten minutes or so.
- **Hint:** Tap a place, tap again to build
- **Uses:** `shapes`, `level_kit`

## All the Way (`all_the_way`)

All the Way: one path from 1 to the last number, through the numbers in
order, over every stone of the yard.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `save`, `level_kit`
- **Showing hand:** yes

## Patchwork (`patch_by_patch`)

Patchwork: cut the cloth into rectangles. Each holds one number, and the
number says how many squares it has.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `save`, `level_kit`
- **Showing hand:** yes

## Spot Rules (`spot_rules`)

Spot Rules: lay all dominoes on the outlined ground, so that every area keeps
the rule on its tag.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `save`, `level_kit`
- **Showing hand:** yes

## Bend Light (`bend_the_light`)

Bend the Light: tap the mirrors to turn them until the beam of the torch
lights every lamp. Light goes on through a lamp, so one beam can light many.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Tap a mirror to turn it
- **Uses:** `shapes`, `save`, `grid_input`, `level_kit`
- **Showing hand:** yes

## Camp Site (`camp_site`)

Camp Site: every tree gets one tent beside it, tents never touch, and the
numbers say how many stand in each row and column. Tap once for trodden
grass, where no tent goes, twice for a tent. Dragging marks grass.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Tap for grass, twice for a tent
- **Uses:** `shapes`, `save`, `level_kit`
- **Showing hand:** yes

## Lamp Rooms (`lamp_each_room`)

Lamp in Each Room: put lamps in a dark house until every square is lit. A
lamp shines along its row and column as far as a wall, no lamp may shine on
another, and a number on a wall counts the lamps beside it. Tap for a lamp,
twice for a dot where none goes. Dragging draws dots.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Tap to put a lamp
- **Uses:** `shapes`, `save`, `level_kit`
- **Showing hand:** yes

## Gear Up (`gear_up`)

Gear Up: drag cogs of three sizes onto pegs until the motor turns the bell
the way its arrow shows. Cogs that meet turn each other the other way round,
so a ring of three jams.

- **Players:** 1. **One go:** a few minutes.
- **Hint:** Drag the cog onto the peg
- **Uses:** `shapes`, `level_kit`, `save`
- **Showing hand:** yes

## Hex Heaps (`hex_heaps`)

Hex Heaps: lay one of three heaps on an empty place. Like tops that touch flow
together, tile by tile, and ten alike go. It ends when no place is empty.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `signs`, `level_kit`
- **Showing hand:** yes

## Screw Loose (`screw_loose`)

Screw Loose: take out screws until every plate has fallen. Each box takes
three screws of its sign; what fits no box waits in the short spare row.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `signs`, `save`, `level_kit`
- **Showing hand:** yes

## Ant Line (`ant_line`)

Ant Line: a picture made of crumbs. Send a row of ants from a nest: each ant
takes one crumb of its sign that lies open and carries it home. Ants that find
none wait on a leaf, and there are only a few leaves.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `signs`, `save`, `level_kit`
- **Showing hand:** yes

## Down a Hole (`down_the_hole`)

Down a Hole: a square full of people in coats with signs. Slide each hole under
the people of its own sign; a full hole closes and clears the way for others.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `signs`, `save`, `level_kit`
- **Showing hand:** yes

## Yarn Ends (`yarn_ends`)

Yarn Ends: a knitted picture of threads that lie over each other. Pull one
that nothing lies on: it comes undone stitch by stitch and winds onto the
spool with its sign. A spool takes three. What fits no spool waits below.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `signs`, `level_kit`, `save`
- **Showing hand:** yes

## Tidy Shelf (`tidy_shelf`)

Tidy Shelf: drag things to free spots. Three alike on one shelf are sold and
go, and what stands behind comes forward. Nothing is timed.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `level_kit`, `save`
- **Showing hand:** yes

## Pile of 3 (`three_of_a_pile`)

Pile of 3: a heap of things in a box. Tap one and it goes to the tray; three alike
leave it. The tray holds seven. What is buried cannot be tapped until it is free,
and the heap really falls in when something is pulled out of it.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `shapes`, `level_kit`, `save`
- **Showing hand:** yes
