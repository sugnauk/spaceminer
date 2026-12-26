# Broadside

Angus's own space card game (brief of 25 December 2026). Code: `godot/src/broadside/`; how it is built: the `broadside/` row in `SYSTEMS.md`. This file keeps the rules as built and what was measured.

## Rules

Version 4 (25 December 2026). Angus: "i want more player input, less premade deicisons for you", "you cant discard cards, thats a good way of adding player input". He chose "Two orders a turn" from three sketches. Earlier asks still stand: one card of each suit per ship, four ships, a fair start, and "satisfying, quick simple, but addictive in the way you attack".

- Two fleets of four, ship against ship.
- Picking: ten ships from the deck lie on the table, and you see your hand. You take turns to take one for any battle you have free: against a ship of theirs, or to open a new battle. Whoever plays the first card picks 2nd, 3rd, 5th and 8th.
- Every size hunts another and is worth 8 more against it: small hunts capital, capital hunts large, large hunts medium, medium hunts small. After a swap this is worked out again.
- First hand: each may then change any cards of it, once.
- One pack of 52, shared and never shuffled again. 2 to 10, jack 11, queen 12, king 13, ace 14. Five cards in hand, drawn back to five after every order.
- A turn is two orders, any two, also the same twice. The very first turn of a match has one. You may stop after one.
  - Play: a card, or several of one rank, on one of your ships. A ship has one place for each suit.
  - Discard: any number of cards, and draw as many. The first of a turn costs no order and its cards go under the pack. Another costs an order and those cards are gone.
  - Fire: a ship with all four suits, at the ship opposite, once a turn for as long as it stays full. If it is stronger, that ship is sunk and the order is not spent. If not, you choose which card of theirs is shot off.
  - Swap: two of your ships change places, cards and all. Two a match.
- Three ships sunk wins at once. Otherwise, when neither side can do any more: more battles won, then more ships sunk, then the power of the whole fleet.

Our reading where the brief left room: the ability "treat a card as another suit" became "takes any number of one suit" (Surveyor).

## Ships

180 cards: every hull you can buy, the factions' ships, pirates, police, titans, motherships, the Fermata and your fleet's units. 23 abilities, most with two strengths. The base power goes with the ability, not with the ship's size or price, so a Skiff can beat a mothership.

## Opponents

They see their own hand, what they threw away, the table and how many cards are left. A test swaps your hidden cards and checks that no level plays differently. Casual sees printed values, slips often, never swaps or discards for a better hand, and one time in five leaves it at one order; Regular knows abilities and all four orders; Veteran also weighs what is left; Master deals the unseen cards out up to 20 times and answers for you.

## Collection

Cards are looks only: every deck can be played by everybody, and `broadside.test_album` checks that owning them all changes nothing in a match. No real money anywhere; packs cost 400 credits for three cards, and one you have already pays 40 back.

| From | How often | Editions besides Standard |
|---|---|---|
| A match won | one card, from the deck you played | Foil 8%, Manufacturer 4, Holographic 3, Full Art 3, First 0.6, Legendary 0.4; times 1.6, 2.4 and 3.6 against Regular, Veteran and Master |
| First win against somebody | their signed ship | Captain's Signature |
| Pack | three cards | about 45% are special |
| Pirates and warships you destroy | 5%, at most one in 4 minutes of play | Battle-scarred 35% |
| Derelicts stripped bare | 20% | Battle-scarred 60%, Blueprint 5 |
| Contracts done | 25% | Blueprint 14%, Manufacturer 8 |
| Landmarks and criminal bases found | 50% | Full Art 30%, Holographic 8, First 1 |
| A mothership you brought down | always | its own card, Battle-scarred |

Rarity follows the ship: small and medium ones are common, large ones uncommon, famous ones and capital ships rare, famous capital ships epic, titans, motherships, the Sixth and the Fermata legendary. Ten editions of 180 ships are 1,800 cards; the album counts ships, not editions. Collections of 10 to 150 ships open card backs and tables, all of them the gold back.

These numbers are first guesses. Nobody has collected with them yet.

## Cups

Angus, 25 December 2026: "Series of tournaments for a different number of wins inna row", with all three trophies and the enamel card. Lose once and you are out.

| Cup | Wins in a row | Players | Fee | Winner | Runner-up | Trophy | Champion card |
|---|---|---|---|---|---|---|---|
| Dockside | 2 | 4 | 200 | 800 | 200 | Orbit | uncommon or rare ship |
| Lanes | 3 | 8 | 1,000 | 8,000 | 2,000 | Gate | rare or epic |
| Captains' | 4 | 8 and the champion | 2,500 | 20,000 | 5,000 | Prow | epic or legendary |

Winning one opens the next. After every match won you take one of three cards from whoever you beat, in place of the usual card for a win; first wins still bring their signed ship. In a cup's cards about 46%, 66% and 86% are special (Foil 14, Holographic 6, Full Art 5, Manufacturer 6, First 1.2, Legendary 0.8, times 1.4, 2.0 and 2.6). The other players' matches follow the odds measured below, by level.

The fees, purses and odds are first guesses, and nobody has played a cup yet.

## Measured (computer against computer, not people; December 2026)

Before choosing, about 200 to 600 matches a rule, Veteran against Veteran:

| Rule | Turns | First player wins | Cards thrown away |
|---|---|---|---|
| Version 1 (any number of cards, three ships, Reinforce) | 35 | 54% | 10 |
| One of each suit, three ships, Reinforce | 34 | 57% | 17 |
| One of each suit, four ships, Reinforce | 34 | 50% | 15 |
| Four ships, a full ship fires | 24 | 53% | 8 |
| The same, and go again after sinking | 24 | 58% | 8 |

Then ships were picked instead of dealt, and one side of the table made to pick blindly, Regular against Regular. What picking well is worth:

| Rule | Who picks well wins |
|---|---|
| Ten on the table, no hunting | 60% |
| Hunting worth 5 | 61% |
| Hunting worth 8 (in the game) | 67%, and 75% once the base powers were set again |

Those are versions 1 to 3. Then came two orders a turn (version 4), Galactic deck.

What a discard should cost, Veteran against a Veteran who never discards: when it always cost an order, whoever discarded lost (110 : 86 and 121 : 75). With the first one of a turn free, discarding won 145 : 53, and 132 : 67 in the final rules. So it is free once a turn, and worth learning.

With the numbers in the game, Veteran against Veteran, 800 matches:

- The first player wins 49%.
- About 26 turns a match, both sides together. 14.5 broadsides, 3.5 ships sunk, 3.9 swaps, 21 discards of three cards each. 35% end with a third ship sunk.
- 47% end level on battles and go to ships sunk, then to fleet power.
- Each ability wins about 40 to 60% of its battles (20 to 429 battles each, so several per cent of that is chance).

| Matches | Result |
|---|---|
| Regular against Casual, 200 | 148 : 50 (75%) |
| Veteran against Casual, 200 | 176 : 24 (88%) |
| Veteran against Regular, 200 | 122 : 76 (62%) |
| Master against Veteran, 48 | 29 : 19 (about 60%) |

Run `tools/broadside_sim.gd` for the same report.

## Still to do

- Nothing has been tried by people, or on a real iPhone.
