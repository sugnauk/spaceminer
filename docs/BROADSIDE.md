# Broadside

Angus's own space card game (brief of 25 December 2026). Code: `godot/src/broadside/`; how it is built: the `broadside/` row in `SYSTEMS.md`. This file keeps the rules as built and what was measured.

## Rules

- Two fleets, ship against ship. Each side starts with 3 ships and may have up to 7; the fleets are always equal.
- One pack of 52, shared and never shuffled again. 2 to 10, jack 11, queen 12, king 13, ace 14: 416 in all. Five cards in hand.
- A turn: play a card, or several of one rank, on one of your own ships, then draw back to five. A ship can't take any suit of its last play. All four suits at once lock it for good (the table asks twice).
- Reinforce: two cards face down instead of a play; both sides get a new ship in a new battle and one more Jettison.
- Jettison: once a turn, one card face down, draw one, then play. Three at the start. Not in the same turn as Reinforce.
- When the last card is drawn: Final Hand. No more Jettisons or reinforcements; both hands are played out. A card is thrown away for nothing only when nothing fits.
- Showdown from left to right. More battles won wins; level on battles, fleet power; level on both, a draw. Face-down cards are never shown.

Our reading where the brief left room: the ability "treat a card as another suit" became "one suit is never barred here" (Surveyor), which says the same to a player in fewer words.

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

## Measured (computer against computer, not people; December 2026)

About 13,000 matches went into setting the base powers. Then, with those powers:

| Matches | Result |
|---|---|
| Regular against Casual, 400 | 310 : 89 (78%) |
| Veteran against Casual, 400 | 353 : 46 (88%) |
| Veteran against Regular, 400 | 237 : 162 (59%) |
| Master against Veteran, 180 | 127 : 53 (71%) |

Veteran against Veteran, 1,500 matches, Galactic deck:

- The first player wins 53.8% (the aim was about 50%). Giving the second player a fourth Jettison made it 48.3% in 1,350 matches; it is not in the game, because the design says three each.
- Whoever plays last wins 58%.
- 35 turns a match, both sides together. 9.9 cards thrown away (aim 8 to 12), 7.5 Jettisons, 1.2 reinforcements, 8 plays of several cards, 0.08 forced discards, 21% decided on fleet power, 5 draws in 1,500.
- Two thirds end within one battle.
- Each ability wins 43 to 57% of its battles in the last calibration round (1,500 matches; about 200 to 700 battles each, so a few per cent of that is chance).
- A decision takes about 1.5 ms (Veteran) and 70 ms (Master, spread over frames) on the build machine. Not measured on a phone.

Run `tools/broadside_sim.gd` for the same report.

## Still to do

- Nothing has been tried by people, or on a real iPhone.
