# Galaxy redesign: balance targets

Part of the galaxy redesign plan. Start at [README.md](README.md).

Starting values to tune by playtest and probes (`--mission-bot`, `--balance`,
soak tests). Every number here lives in data or one constant block in its
module, never scattered through gameplay code.

## 1. Travel time targets (from the brief)

| Journey | Target | How it is made | Measured (4.6) |
|---|---|---|---|
| Station to nearby moon | 15-30 s | Cruise or a short lightspeed hop | 23 s (cruise, Terra to Selka) |
| Planet to neighbouring planet | 30-60 s | Lightspeed trip in system | 33 s (was 5 s, then a 2 min wait) |
| Inner to outer system | 1-3 min | Two trips, or cruise past hazards | 1:52 (was 2:11, 2 min of it waiting) |
| Gate traversal | 10-20 s | Approach, customs, spool, tunnel | 12-18 s (queue length varies) |
| Neighbouring capitals | 5-10 min | 2-3 jumps with a gate stop each | 5:34 (Kepler Reach to Cinder, 3 jumps) |
| Opposite ends of settled space | 20-30 min | 6-8 jumps, refuelling once | 10:08 (Cinder to The Narrows, 5 jumps, 1 refuel): open, see below |

Measured by `godot --headless --path godot -- --smoke --travel` (tests/travel_probe.gd),
which flies each journey through the real sim. The galaxy suite's
`test_travel_times` checks the four short ones stay within 25%.

Phase 4.6 found the 2-minute recharge was the dead time: a trip to another
planet took 5 s and then blocked the next one for 2 minutes. Now a trip
spools for `universe.TRIP_SPOOL` (6 s) in flight, then the tunnel lasts
`TRIP_TUNNEL + TRIP_PER_ORBIT x orbits crossed` (14 + 10 s per orbit, at most
50 s), and the shared recharge (`LIGHTSPEED_COOLDOWN`) is 20 s, so it runs
out during the trip. Gate times (`gates.QUEUE_STEP`, `SCAN_TIME`, `SPOOL`)
were already on target and are unchanged. A slow passage's catch keeps the
old 2 minutes (`routes.SLOW_RECHARGE`).

Open: the fixed atlas's longest settled route is 5 jumps, not the brief's
6-8, so end to end is about 10 minutes at roughly 2 minutes a jump. Meeting
20-30 minutes would need every jump to take about 3.5 minutes, which would
also put neighbouring capitals at the top of their range. Angus decides
which target gives.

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
