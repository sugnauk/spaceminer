# Broadside

Angus's own space card game (brief of 25 December 2026). Code: `godot/src/broadside/`; how it is built: the `broadside/` row in `SYSTEMS.md`. This file keeps the rules as built and what was measured.

## Rules

Version 2 and 3 (25 December 2026). Angus asked for one card of each suit per ship, four ships at the start, a fair start for whoever goes second, and "satisfying, quick simple, but addictive in the way you attack". Firing is our answer to the last; the brief's Reinforce (calling new ships) went with it.

- Two fleets of four, ship against ship.
- Picking (version 3, "somewhat strategic not just luck of the draw"): ten ships from the deck lie on the table, and you see your hand. One of you puts a ship into a battle, the other answers it. Whoever plays the first card answers in battles 1 and 4 and leads in 2 and 3.
- Every size hunts another and is worth 8 more against it: small hunts capital, capital hunts large, large hunts medium, medium hunts small.
- One pack of 52, shared and never shuffled again. 2 to 10, jack 11, queen 12, king 13, ace 14. Five cards in hand.
- A turn: put a card, or several of one rank, on one of your ships, then draw back to five. A ship has one place for each suit.
- Broadside: the moment a ship has all four suits it fires at the ship opposite. If it is stronger, that ship is sunk, the battle is won and you go again. If not, it shoots off their best card there and that place is free again.
- Three ships sunk wins at once.
- Jettison: once a turn, one card face down, draw one, then play. Whoever starts has three, the other player five.
- Nothing fits: throw one card away, and that is your turn.
- A side that can add no more waits while the other plays on. When neither can, open battles go to the ship with more power; more battles win; level on battles, the power of the whole fleet; level on both, a draw.

Our reading where the brief left room: the ability "treat a card as another suit" became "takes any number of one suit" (Surveyor).

## Ships

180 cards: every hull you can buy, the factions' ships, pirates, police, titans, motherships, the Fermata and your fleet's units. 23 abilities, most with two strengths. The base power goes with the ability, not with the ship's size or price, so a Skiff can beat a mothership.

## Opponents

They see their own hand, what they threw away, the table and how many cards are left. A test swaps your hidden cards and checks that no level plays differently. Casual sees printed values and slips often; Regular knows abilities; Veteran also weighs Jettisons, reinforcements and what is left; Master deals the unseen cards out up to 20 times and answers for you.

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

With the numbers in the game, Galactic deck, 1,720 matches of Regular and 1,320 of Veteran against themselves:

- The first player wins 53% (Regular) and 48% (Veteran). With two Jettisons instead of three it was 50% and 43%.
- About 24 turns a match, both sides together, after eight picks. 4.1 broadsides, 3.6 ships sunk. Nearly half the matches end with a third ship sunk.
- 43% end level on battles and go to fleet power. That is more than we would like.
- 5.6 cards thrown away (Veteran 7.7), 4.2 Jettisons (Veteran 6.4).
- Each ability wins 43 to 58% of its battles (37 to 883 battles each, so several per cent of that is chance).

| Matches | Result |
|---|---|
| Regular against Casual, 230 | 165 : 63 (72%) |
| Veteran against Casual, 230 | 194 : 35 (85%) |
| Veteran against Regular, 230 | 152 : 77 (66%) |
| Master against Veteran, 80 | 54 : 26 (about 68%) |

Run `tools/broadside_sim.gd` for the same report.

## Still to do

- Nothing has been tried by people, or on a real iPhone.
