# Space animals in the boss fights: plan, not built

Status 2026-12-25: paused by Angus. The land animals half is built in PR 808 (`planets/herd_life.gd`), not merged: it waits for Angus's yes. Nothing below is approved.

What Angus asked: "Can we add some synergy to the animal boss fights with this these and a similar depth to the land animals". "These" was read as the space animals of PR 800 (`flight/space_life.gd`).

**Open question, on a card in the project thread:** build warnings and baits, warnings only, baits only, or none of it? Claude recommended both. The same answer covers merging PR 808. Angus wants still pictures before a look is merged, and no videos.

## 1. Warnings
Small animals near each of the nine bosses react before it strikes, so watching them helps you dodge. Existing models only: new art costs memory on the iPhone.

- Ice kraken (`giants/kraken.gd`): fish under the ice flee from where an arm will come up.
- Stiltwalker (`giants/stiltwalker.gd`): birds burst out of its crown before a leg falls.
- Ring eel (`galaxy/deep/ring_eel.gd`): a shoal swims where it is safe.
- The other six (Great worm, Hillback, Storm ray, Volcano crab, Moon worm, Nebula leviathan) have no design yet.

These three were mocked up in the game and drew well. On foot: `FishBody.put()` (`art/fish_body.gd`) and `vx_an_fly_bird*` from the beast's draw in `giant_hunt.gd`; fish under ice use order -90 and a blue `v.energy()` tint. In space: `FishBody.put()` in `ring_eel.gd draw()`. The mock-up code was not kept.

## 2. Baits
Killing a space giant lets Hedda make a third bait at her camp (`BAITS` in `careers/big_hunts.gd`, `pots` in `giant_hunt.gd`). With it, that boss's openings last longer. How much longer is not decided. The three bosses in space have no camp, so where their bait is used is open too.

| Space giant | Bait for |
|---|---|
| Old Rime | Ice kraken, Ring eel |
| The Weathercock | Storm ray |
| Old Furnace | Volcano crab, Great worm |
| The Bride | Moon worm, Nebula leviathan |
| The Harbourmaster | Hillback, Stiltwalker |

The pairs are Claude's proposal. Kills are in `g.life.st().kills`.
