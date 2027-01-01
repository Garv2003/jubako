---
title: Cards games
made_by: godot/tests/wiki.gd
---

# Cards games

15 games. Made from the code by `tests/wiki.gd`, so do not edit this page:
change the comment at the top of the game and run the tool again.

## Patience (`patience`)

Patience: the classic solitaire. Build every suit from ace to king. All deals
come from levels.json, where a search has already won each of them, so none is
hopeless, and every move can be taken back.

- **Players:** 1. **One go:** ten minutes or so.
- **Uses:** `save`, `cards`

## Twenty Ones (`twenty_ones`)

Twenty Ones: lay each card on one of four columns. Exactly 21 clears a
column, five cards clear it too, and going over 21 is a strike. One card can
be kept aside. Every deck forgives one strike less.

- **Players:** 1. **One go:** ten minutes or so.
- **Uses:** `save`, `cards`

## Up Down (`up_down`)

Up Down: play open cards that are one higher or lower than the pile. Runs pay
1, 2, 3 and so on until a card is turned from the stock. Clear the board and
the next one comes with fewer cards in the stock.

- **Players:** 1. **One go:** a few minutes.
- **Uses:** `save`, `cards`

## Pocket Dice (`pocket_dice`)

Pocket Dice: put each rolled die in a 3 by 3 tray. All eight lines of three
pay for pairs, runs and triples. Once a tray is full, the points of the whole
run must have reached the goal, which climbs faster every time. One die can be
kept for later.

- **Players:** 1. **One go:** ten minutes or so.
- **Uses:** `save`, `grid_input`

## Free Tiles (`free_tiles`)

Free Tiles: take away pairs of tiles that are alike. Only a tile with nothing
on it and a free long side can go.

- **Players:** 1. **One go:** ten minutes or so.
- **Hint:** Take pairs that are alike
- **Uses:** `save`

## Clean Table (`clean_table`)

Clean Table: play a card and take one of the same number, or several that add
up to it. Every card taken is a point, and an empty table is three more.

- **Players:** 1 to 2. **One go:** ten minutes or so.
- **Uses:** `duel`, `cards`, `card_table`

## Change Suit (`change_suit`)

Change the Suit: lay a card of the same suit or the same number, or draw one.
An eight fits on everything and names the next suit. The first empty hand ends
a deal, and the others count what they still hold. three deals; few is good.

- **Players:** 1 to 4. **One go:** ten minutes or so.
- **Uses:** `cards`, `marks`, `shapes`, `save`, `card_table`, `people`

## Quick Piles (`quick_piles`)

Quick Piles: no turns. Both race to lay cards one higher or one lower on two
shared piles. The first without cards wins the round, and gets three more
cards in the next one.

- **Players:** 1 to 2. **One go:** a few minutes.
- **Uses:** `duel`, `cards`, `card_table`

## Secret Nine (`blind_bids`)

Secret Nine: a prize card lies on the table. Both choose one of the same nine
cards in secret; the higher one takes the prize, and both cards are gone. So
it is all about guessing what the other one will do.

- **Players:** 1 to 2. **One go:** ten minutes or so.
- **Uses:** `duel`, `cards`, `card_table`

## Tidy Hand (`tidy_hand`)

Tidy Hand: draw a card and put one away until the hand is tidy. Three or more
of the same number are a set, three or more in a row of one suit are a run.
Knock when what is loose counts seven or less. The game sorts the hand itself.

- **Players:** 1 to 2. **One go:** ten minutes or so.
- **Uses:** `duel`, `cards`, `card_table`

## Roll Again (`one_more_roll`)

Roll Again: every roll goes on your heap, and you may stop and keep it. A one
takes the heap away. Somebody at 60 gives each of the others one last turn.
Nothing is hidden, so the device just lies on the table.

- **Players:** 1 to 4. **One go:** ten minutes or so.
- **Uses:** `save`, `marks`, `shapes`, `cards`, `people`, `bare_table`, `dice`

## Nine Lids (`nine_lids`)

Nine Lids: roll, and shut lids that add up to the dice. When nothing fits,
every lid you shut gives its number. All nine shut give some more. With 7, 8
and 9 shut you may roll one die only. Three rounds, or five alone for your best.

- **Players:** 1 to 4. **One go:** ten minutes or so.
- **Uses:** `marks`, `shapes`, `cards`, `chairs`, `bare_table`, `dice`

## Under a Cup (`under_cup`)

Under a Cup: everybody rolls dice that only they may see. In turn you say how
many of one number lie under all the cups together, always more than was said
before, or you do not believe it and all the cups go up. Whoever was wrong
loses a die. As soon as somebody has none, the most dice win; with three people
or more, as soon as somebody has one.

- **Players:** 1 to 6. **One go:** ten minutes or so.
- **Uses:** `save`, `marks`, `shapes`, `cards`, `chairs`, `bare_table`, `dice`

## Trouble Deck (`deck_of_trouble`)

Deck of Trouble: the deck is a dungeon, and four cards make a room. Deal with
three, and the fourth waits next door. Swords go blunt with every fight, so
it can be wiser to take a small monster by hand.

- **Players:** 1. **One go:** ten minutes or so.
- **Uses:** `shapes`, `cards`, `save`, `level_kit`

## Spare Rooms (`spare_rooms`)

Spare Rooms: all cards lie open. Build down in alternating suits, park single
cards in four spare rooms and send every suit home from the ace up. A search
has won every deal before, and every move can be taken back.

- **Players:** 1. **One go:** long.
- **Uses:** `save`, `cards`, `shapes`, `level_kit`
