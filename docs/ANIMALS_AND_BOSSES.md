# Animals in the boss fights

Status 2026-12-25: Angus chose "Warnings only" (no baits), and no fish on planets: fish belong in space. The land animals (PR 808, `planets/herd_life.gd`) are merged. The warnings are built for all nine giants, with models the game already had: new art costs memory on the iPhone.

Small animals near each boss react before it strikes, so watching them helps you dodge. They only show what the beast has already decided to do. Attack orders, timings, openings and damage are untouched.

| Boss | Animals | What they tell you |
|---|---|---|
| Great worm | lizards | run from where it swims under the sand, and from where it will come up |
| Hillback | lopers | stop and stare as it squares up to you, then clear out of its lane |
| Ice kraken | waddlers on the ice | scatter from where an arm will come up |
| Storm ray | jellies | light up where lightning will fall, and hide behind a spire from the big one |
| Volcano crab | small crabs | run from claws and bombs, and get behind a column before the lava |
| Stiltwalker | birds in its crown | burst out before a leg falls, away from that side; back in the crown means it is safe |
| Moon worm | silkfin | leave the hole it will come out of |
| Nebula leviathan | cloud bream | keep off the light that swells, and take the gaps |
| Ring eel | frost sprats | swim ahead of you through every row, hole and gap |
| Black hole nautilus | silkfin | swim off the line of its arms, out of the way of rocks and fire, and away from where it comes up |
| Sunwing | cinder carp | keep to the shade, off its line, out of its dust and its eyes' light |
| Ship eater | rivet biters | swim off what it swings, out from under it, and away from its mouth |
| Moon drinker | kiln gurnards | swim off its cracks and from under what falls, and in under its dome when it is full |
| The Chain | silkfins | keep inside its ring, off the threads that light up and out of the way of its great bell |

On foot: `planets/giants/lookouts.gd`. In space: `galaxy/deep/shoal.gd`. How to add one: `docs/SYSTEMS.md`.
