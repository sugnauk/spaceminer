# Broadside

Angus's own space card game (brief of 25 December 2026). Code: `godot/src/broadside/`; how it is built: the `broadside/` row in `SYSTEMS.md`. This file keeps the rules as built and what was measured.

## Rules

Version 7 (26 December 2026). Version 6 was the first with poker: Angus was "worried about not having a great game mecanhic" and wanted it "more like real card games". He then asked: "Simplify the poker game a bit. I think the ships need to be distributed differently. More raising." He was given version 7 as a web page to try, and said "Start it all".

- The ships are dealt. Of the three of every size one goes to each player and one is left over; each may throw one of its four back for the one left over, unseen.
- Every ship takes three hits. Three of theirs sunk wins.
- A round is dealt from a full pack of 52: three open cards that all ships share, eight in each hand. Once a round you may discard up to three cards for new ones.
- Two turns: first an open card behind every ship (both sides see them at once), then one face down. After each turn there is raising: first you, then they, raise as many battles as you like.
- A battle is worth one hit, and one more for each turn in which it was raised, so three at most. Whoever is raised stays in or folds. A fold costs one hit, and that battle is over for the round.
- The three open cards and a ship's own two are its hand of poker, the usual kinds in the usual order. An ace is high, or low in a straight. Suits never break a tie.
- All cards turn over, left to right. The better hand hits the ship opposite; level hands both miss.
- Ships that are left close ranks, so each faces the next of theirs, and a new round is dealt.
- Both sank their third in the same round: whoever sank more, then whoever has more hull left; level, they play on. After 15 rounds it ends the same way, and level is a draw.

What a fold costs was tried several ways in the simulation. With one raise a side it had to be free, or bluffing never paid. With two turns of raising a free fold made it pointless to raise a good hand, and six battles in ten were folded; at one hit, raising good hands, bluffing and holding back all do about as well.

## Ships

Twelve, three of every size, and no two do the same. A ship is no stronger than another; it has one special move, once a match, made when all cards are down (before the last raise), and a side makes one of them a round. The first version gave ships standing powers, and the Vharr Titan won six battles in ten.

| Size | Ship | Move |
|---|---|---|
| Small | Mistral | Slip away: trades places with another ship of yours, cards and all |
| | Flint | Bomb run: another card for the open one opposite |
| | Flenser | Steal: its open card and the one opposite change hands |
| Medium | Grapnel | Hook: drags another ship of theirs in front of it |
| | Headsman | Hunt: you see all their face-down cards |
| | Aurelia | Trade: its open card for one of the three on the table |
| Large | Culverin | Big gun: one hit more, and nobody can fold |
| | Gallowglass | Smuggle: its face-down card goes for the best of three new ones |
| | Cradle | Hatch: two more open cards, its best two count |
| Capital | Worldbreaker | Smash: another card for one of the three on the table |
| | Vharr Titan | Devour: its hand counts one kind better |
| | Claymore | Broadside: also hits the ships beside its target |

## Opponents

They get what somebody in their seat could see, and nothing else (`broadside.test_opponents`). Casual thinks through three discards, lays its cards loosely and misjudges a raise; Master thinks through seventy and hardly slips. People differ in how often they bluff and how late they fold (`WAYS` in `ai.gd`): Sable raises on nothing, Oda hardly ever does.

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

Fees and prizes are for a pilot in the first ship. They grow with the best ship you own as job pay does (`payscale.gd grown()`), ten times these with a capital ship, and stay as they were once you have paid in.

The fees, purses and odds are first guesses, and nobody has played a cup yet.

## Measured (computer against computer, not people; December 2026)

Veteran against Veteran, 1,500 matches with the rules in the game (version 7), by `tools/broadside_sim.gd`:

- Neither side of the table has a real edge (718 : 782).
- 3.5 rounds a match. A round has four to five battles raised in it, three by whoever raises first (you) and one or two by the other. A third of them are folded.
- Two to three discards a round from each side.
- Fleets with any one ship win 46 to 53% of their matches.

| Matches | Result |
|---|---|
| Regular against Casual, 500 | 325 : 175 (65%) |
| Veteran against Regular, 500 | 308 : 192 (62%) |
| Master against Veteran, 500 | 291 : 209 (58%) |

Those odds decide the other players' matches in a cup (`SKILL` in `cup.gd`).

## Still to do

- Nobody has played version 7 in the game yet, and nobody on a real iPhone.
