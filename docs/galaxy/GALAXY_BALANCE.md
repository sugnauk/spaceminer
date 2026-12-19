# Galaxy redesign: balance targets

Part of the galaxy redesign plan. Start at [README.md](README.md).

Starting values to tune by playtest and probes (`--mission-bot`, `--balance`,
soak tests). Every number here lives in data or one constant block in its
module, never scattered through gameplay code.

## 1. Travel time targets (from the brief)

| Journey | Target | How it is made |
|---|---|---|
| Station to nearby moon | 15-30 s | Cruise or a short lightspeed hop |
| Planet to neighbouring planet | 30-60 s | Lightspeed trip in system |
| Inner to outer system | 1-3 min | Two trips, or cruise past hazards |
| Gate traversal | 10-20 s | Approach, customs, spool, tunnel |
| Neighbouring capitals | 5-10 min | 2-3 jumps with a gate stop each |
| Opposite ends of settled space | 20-30 min | 6-8 jumps, refuelling once |

Today every lightspeed trip shares one 2-minute recharge. Phase 4.6
measures whether that recharge or the gate stops dominate, and tunes them.

## 2. Security label from local numbers (Phase 6)

Each system holds coverage, crime and customs on 0-100.

| Label | Rule (first pass) | Maps to existing key |
|---|---|---|
| Secured | coverage >= 70 and crime < 30 | `core` |
| Patrolled | coverage >= 45 | `patrolled` |
| Frontier | coverage >= 15 | `frontier` |
| Lawless | coverage < 15 | `outer` |

Starting coverage by territory: Concord capitals 90, Concord core 70-80,
Vharr core 80 (for Vharr), Clan core 55, The Narrows 60 on lanes and 25
off them, Crossroads 50, Haven 35, Abandoned Works 10, Outlaw Port 0 for
outside law (its own syndicate rules apply), Uncharted 0.

## 3. Route classes (Phase 4)

| Class | Fuel x | Toll | Customs chance | Notes |
|---|---:|---:|---:|---|
| Highway | 0.8 | yes | high | Gates, patrols, fast |
| Lane | 1.0 | sometimes | medium | |
| Local | 1.1 | no | low | |
| Passage (hidden or unstable) | 1.5 | no | none | Needs knowledge or gear, has a catch |
| Corridor (restricted) | 1.0 | no | military | Trespass without clearance |

## 4. Economy (Phase 8)

- Price floor 0.6x and ceiling 1.6x base (same as today's ore market);
  extra 0.4x allowed only during events.
- A single sale moves price by at most 2 percent per 10 percent of stock.
- Recovery to equilibrium in about 15 minutes (as merchant.gd today).
- Starting set: 4 raw (ore, ice, hydrogen, crystal), 4 processed (metal,
  fuel, alloy, polymer), 4 manufactured (machinery, electronics, ship
  parts, food), plus existing contraband.
- No faction self-sufficient: each needs at least two commodities it does
  not make.

## 5. Factions (Phase 9)

- Upkeep grows with the number of held systems (administrative cost), so
  the fifth captured system costs more than the first.
- Capturing needs sustained control for at least 30 game minutes.
- Capitals cannot be captured by the simulation alone.
- Offline: no captures from the player, no destruction of player assets,
  economy paused or bounded to 2 hours of catch-up.

## 6. Soak tests (pass conditions)

| Test | Length | Pass |
|---|---|---|
| Economy soak | 50 accelerated hours | No negative stock, median price within 0.8-1.25x base, no commodity stuck at floor or ceiling for more than 5 hours |
| Faction soak | 50 accelerated hours | All three major factions hold at least 3 systems; borders changed at least once |
| Disruption recovery | Destroy Ironwake output for 2 hours | Metal price rises within 30 min and returns within 3 hours of restoration |
| Save size | After 50 hours | Under 2 MB uncompressed |
