# Crew stories: what is done and what is left

A handover note, so the work can go on from the repository alone. How it works: `docs/SYSTEMS.md`, "Stories of your crew". Tests: `tools/test.sh mates crew tales`.

## Done (part 1, PR 809)

The bar of four steps, the talk (a strip along the bottom of the screen), lockers for all eleven hand-made people and all seven trades, crew who come along on foot, and one mission for each trade (`crew_tales.gd TRADE`). The tests run through every mission; nobody has played them by hand, and how fast the bar fills (`SETTLED`, `TRUSTED`, `PER_*` in `crew_bonds.gd`) is a first guess.

## Done (part 2)

Marlow, Tock, Sparrow and Gus: `crew_tales_own.gd OWN` (words, missions, the choice), `crew_deeds.gd` (what each ending changes). Test group `tales` plays every mission to its end and picks both endings. Nobody has played them by hand; how long the vault, the sale and the Little Auk's runs pay is a first guess (`VAULT`, `SALE`, `HAUL`, `HAUL_EVERY`).

## Decided

- Nobody ever leaves by themselves. They go only when the player picks it at the end of a story.
- Every story ends in a choice between two good things, and both change something lasting.
- Tie each to people, places and systems that exist. Stay off outposts, landmarks, the Clan war ending and the Oruun relic ships, and don't repeat the Fermata stories.
- Show still pictures of any new look before merging it.

## Done (part 3)

The other seven, from Bartholomew down. My figures, all a first guess: `LICENCE`, `REPAY`, `FOURTH` and `SALE_K` in `crew_deeds.gd`, the doctor's `OPERATE_T` in `prison_ship.gd`, the Bride's `RING_V` and `GAP` in `mate_song.gd`. All eleven have a story now, and nobody has played these by hand.

## The eleven stories

Each has three missions and a choice:

| Who (`SPECIAL` key) | Story | Missions | Choice |
|---|---|---|---|
| marlow, cook | The Same Stew Twice | Ask Old Harrow at Bannerhold; board a dead freighter for his half of the log; sit at Mother Slake's table in Slake's Kitchens and get out | Take his recipe book back, or leave it and take her youngest kitchen hand with you |
| tock, engineer | Nineteen Years Late | Cut the master clock out of a debris field; wake the machines in a dark time office; hold off scavengers as the clock reaches zero and the lights come on | Pay the wages to the Lights-On families, or stop the clock and keep the vault |
| sparrow, co-pilot | The Little Auk | Chase a Haddon hauler off Free Port; cripple and board the pirates' ship without breaking it; escort it home | She captains it and hauls for you (she leaves), or sells it and stays |
| gus, engineer | Fern Hears Everything | A Vharr ship follows you: follow it back; meet Hessil the Echo at Vharr Gate; get Fern home from the Swarm | Keep the line open and Hessil warns of patrols, or she is just a fern |
| bartholomew, medic | Forty Beds | Land on Severance (Abandoned Works) and search the bunker; wake the menders; follow the one lit tag to Shaftside, Haven, and a trapped miner | The menders go to Haven's miners, or run a sickbay at your base |
| hexley, medic | Second Opinion | Medicine rounds in the Aurora Expanse; take a sealed clinic file from a guarded facility; hold the door on a prison ship while he operates | Publish the file, or hand it to the man he saved |
| ginger, gunner (he) | The Bet | Win a pit fight at Last Call; find the dockers at Keelyard; hold the dock again | Tell the truth, or keep the legend (crowds repeat it) |
| solenne, navigator | Somebody Singing | Follow the Bride's song from rock to rock; drive off hunters; stay the night | The Bride never harms you, or Archivist Talbot marks giants on your map |
| fennel, medic | Grown, Not Made | Rounds to mining crews off Haven; find a wild plant; get a stolen pot out of a laboratory | Cuttings to every station (hurt crew mend faster), or a Meridian licence that pays for good |
| velvet, quartermaster | One Careful Owner | Get out of the auction house past the buyers' ships; land on the moon; meet three armed buyers | Pay everybody back, or sell it a fourth time, to Felix Haddon |
| nightshift, gunner (they) | Day Off | Marr stops you; find the person they let go before the syndicate does; break in for the proof | The evidence goes to Okafor, or stage a death and take a new name |

## How to add another

- Add the person's key to `OWN` in `crew_tales_own.gd`: three steps and a `choice` of two. Its header lists every field, `PEOPLE` holds whoever they send you to. Give the endings their effects in `crew_deeds.gd pick()` and a query there for whoever needs it.
- Ready to reuse: somebody to talk to on a station (`at` "meet"), a ship to chase, follow or get away from (`shadow`), a win in the pit (`way` "pit"), the Bride's song (`way` "song" and "night"), healer's rounds to any ship (`rounds` with `model`), one named ship to bring home (`lone`), a thing to fetch in a station or on a landing site (`item`), machines to wake in the dark (`wake`), holding out against a clock (`clock`) with people beside you (`with`), waves led by somebody who gives in (`buyers`), holding a door while somebody operates (`hulk` with `sv` "operate"), something to carry out of a nest (`carry`), a scene of its own (`scene`).
- Still pictures: `crew_tale_shot.gd` for any mission, `crew_story_shot.gd who=<key> page=end` for the choice. The machine draws slowly: two at a time at most (4 GB each), 1280x720, `--no-loading`.
