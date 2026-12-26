# Broadside

Angus's own space card game (brief of 25 December 2026). Code: `godot/src/broadside/`; how it is built: the `broadside/` row in `SYSTEMS.md`. This file keeps the rules as built and what was measured.

## Rules

Version 6 (26 December 2026): poker. Angus found the two orders a turn too much, was "worried about not having a great game mecanhic", and wanted it "more like real card games". He picked poker, played it as a small web page first ("Its pretty good. I want a limit on discards and two turns", "the ships need a different set of rules to add", "some ships felt OP", yes to moves that play around the cards), and then said "Go for it".

- A fleet is four ships, one of every size, each picked from three. The other player takes theirs from what is left.
- Every ship takes two hits. Three of theirs sunk wins.
- A round is dealt from a full pack of 52: three open cards that all ships share, eight in each hand. It has two turns. In each you may discard up to three cards for new ones, then put a card behind every ship: open in the first turn (both sides see them at once), face down in the second.
- The three open cards and a ship's own two are its hand of poker, the usual kinds in the usual order. An ace is high, or low in a straight. Suits never break a tie.
- Raising: first you, then they, may raise one battle. The loser there takes two hits instead of one. The other side may fold first, and then nobody is hit.
- All cards turn over, left to right. The better hand hits the ship opposite; level hands both miss.
- Ships that are left close ranks, so each faces the next of theirs, and a new round is dealt.
- Both sank their third in the same round: whoever sank more, then whoever has more hull left; level, they play on. After 15 rounds it ends the same way, and level is a draw.

A fold must cost nothing. When it cost a hit, bluffing never paid in the simulation.

## Ships

Twelve, three of every size, and no two do the same. A ship is no stronger than another; it has one special move, once a match, and a side makes one of them a round. The first version gave ships standing powers, and the Vharr Titan won six battles in ten.

| Size | Ship | Move | When |
|---|---|---|---|
| Small | Mistral | Slip away: trades places with another ship of yours, cards and all | from turn two |
| | Flint | Bomb run: another card for the open one opposite | from turn two |
| | Flenser | Steal: its open card and the one opposite change hands | from turn two |
| Medium | Grapnel | Hook: drags another ship of theirs in front of it | from turn two |
| | Headsman | Hunt: you see all their face-down cards | all cards down |
| | Aurelia | Trade: its open card for one of the three on the table | from turn two |
| Large | Culverin | Big gun: one hit more, and nobody can fold | any time |
| | Gallowglass | Smuggle: two extra cards | while cards are laid |
| | Cradle | Hatch: two more open cards, its best two count | from turn two |
| Capital | Worldbreaker | Smash: another card for one of the three on the table | from turn two |
| | Vharr Titan | Devour: its hand counts one kind better | any time |
| | Claymore | Broadside: also hits the ships beside its target | any time |

## Opponents

They get what somebody in their seat could see, and nothing else (`broadside.test_opponents`). Casual thinks through three discards and lays its cards loosely; Master thinks through seventy and hardly slips. People differ in how often they bluff and how late they fold (`WAYS` in `ai.gd`): Sable raises on nothing, Oda hardly ever does.

## Collection

Cards are looks only: every ship can be played by everybody, and `broadside.test_album` checks that owning them all changes nothing in a match. No real money anywhere; packs cost 400 credits for three cards, and one you have already pays 40 back.

| From | How often | Editions besides Standard |
|---|---|---|
| A match won | one card | Foil 8%, Manufacturer 4, Holographic 3, Full Art 3, First 0.6, Legendary 0.4; times 1.6, 2.4 and 3.6 against Regular, Veteran and Master |
| First win against somebody | their signed ship | Captain's Signature |
| Pack | three cards | about 45% are special |
| Pirates and warships you destroy | 5%, at most one in 4 minutes of play | Battle-scarred 35% |
| Derelicts stripped bare | 20% | Battle-scarred 60%, Blueprint 5 |
| Contracts done | 25% | Blueprint 14%, Manufacturer 8 |
| Landmarks and criminal bases found | 50% | Full Art 30%, Holographic 8, First 1 |
| A mothership you brought down | always | a capital ship, Battle-scarred |

Rarity follows the size: small ships are common, medium uncommon, large rare, capital epic, and the Vharr Titan legendary. Ten editions of twelve ships are 120 cards. 5 to 50 cards open card backs and tables, all of them the gold back.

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

Veteran against Veteran, about 220 matches with the rules in the game, by `tools/broadside_sim.gd`:

- Neither side of the table has an edge (110 : 105).
- 3.5 rounds a match. Each side raises about nine rounds in ten, and four raises in ten are met with a fold.
- Four to five discards a round from each side.
- Fleets with any one ship win 40 to 58% of their matches; with this few matches several per cent of that is chance. The web page's version of the same rules, over 920 matches, had every ship between 46 and 53%.

| Matches | Result |
|---|---|
| Regular against Casual, 190 | 136 : 54 (72%) |
| Veteran against Regular, 140 | 88 : 52 (63%) |
| Master against Veteran, 80 | 48 : 32 (60%) |

Those odds decide the other players' matches in a cup (`SKILL` in `cup.gd`).

## Still to do

- Angus played the web page, nobody the version in the game yet, and nobody on a real iPhone.
