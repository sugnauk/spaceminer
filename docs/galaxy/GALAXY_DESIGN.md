# Galaxy redesign: design

Part of the galaxy redesign plan. Start at [README.md](README.md).

This file says **what** the new galaxy is and why. How it is built is in
[GALAXY_ARCHITECTURE.md](GALAXY_ARCHITECTURE.md), the order of work in
[GALAXY_ROADMAP.md](GALAXY_ROADMAP.md), the numbers in
[GALAXY_BALANCE.md](GALAXY_BALANCE.md) and the live checklist in
[GALAXY_PROGRESS.md](GALAXY_PROGRESS.md).

The source brief is Angus's "Galaxy Redesign and Living Universe Simulation"
master prompt (December 2026). The geographical reference is
[reference_map.png](reference_map.png).

---

## 1. Goals in one paragraph

A small, hand-shaped galaxy of 25 systems that reads like a continent:
civilisations sit where geography lets them, a few passes and chokepoints
matter, the far east is wilderness. Security comes from who governs a place
and how well, not from distance to a centre. The player's main long-term
progression is **knowledge**: where things are, which routes are hidden,
what sells where, who to talk to. The map stays recognisable forever; the
civilisation on it changes through simulation.

## 2. Design pillars (from the brief, kept short)

1. **Knowledge is progression.** A veteran in a starter ship beats a rich
   newcomer because they know routes, prices, laws and hidden places.
2. **Geography matters.** Nebulae, dust banks, asteroid complexes and
   chokepoints change travel, detection, combat and settlement.
3. **Security and danger are separate.** Danger depends on local
   jurisdiction, infrastructure, crime and *your* reputation.
4. **The universe runs without you,** but never ruins you while you are
   offline.
5. **Permanent geography, evolving civilisation.**
6. **Many careers, no dominant strategy, respect the player's time.**

## 3. The map

### 3.1 Territories (25 systems)

| ID | Key | System | Territory | Map X | Map Y | Existing system it reuses |
|---:|---|---|---|---:|---:|---|
| 01 | `concord_prime` | Concord Prime | Concord (capital) | 36 | 34 | new |
| 02 | `free_port` | Central Free Port | Concord | 27 | 44 | new |
| 03 | `kepler` | Kepler Reach (start) | Concord | 37 | 47 | home system 0 |
| 04 | `ember` | Ember Verge | Concord | 28 | 56 | home system 1 |
| 05 | `glacier` | Glacier Drift | Concord | 44 | 56 | home system 2 |
| 06 | `aurora` | Aurora Expanse | Concord | 37 | 63 | home system 3 |
| 07 | `highbank` | Highbank | Concord | 46 | 42 | new |
| 08 | `clan_hold` | Clan Hold | Rustbanner (capital) | 8 | 49 | new |
| 09 | `anvil` | Anvil | Rustbanner | 16 | 54 | new |
| 10 | `cinder` | Cinder | Rustbanner | 19 | 65 | new |
| 11 | `ironwake` | Ironwake | Rustbanner | 9 | 72 | new |
| 12 | `foundry` | Foundry | Rustbanner | 21 | 76 | new |
| 13 | `vharr_hive` | Vharr Hive | Vharr (capital) | 67 | 10 | new |
| 14 | `keth` | Keth | Vharr | 60 | 21 | new |
| 15 | `silith` | Silith | Vharr | 75 | 17 | new |
| 16 | `broodfall` | Broodfall | Vharr | 83 | 25 | new |
| 17 | `vharr_gate` | Vharr Gate | Vharr | 70 | 33 | new |
| 18 | `haven` | Haven | Independent | 58 | 68 | new |
| 19 | `crossroads` | Crossroads | Independent | 65 | 62 | new |
| 20 | `outlaw_port` | Outlaw Port (Gallows Rock, see 5.4) | Independent | 72 | 74 | new |
| 21 | `narrows` | The Narrows | Contested | 55 | 42 | new |
| 22 | `abandoned_works` | Abandoned Works | Contested | 51 | 26 | new |
| 23 | `eidolon` | Eidolon Rift | Uncharted | 91 | 33 | home system 4 |
| 24 | `pale_reach` | Pale Reach | Uncharted | 94 | 46 | new |
| 25 | `farwatch` | Farwatch | Uncharted | 89 | 57 | new |

Coordinates are on a 100 x 62.5 map (16:10), X right, Y down. The five
existing hand-built home systems keep their system indices 0 to 4 and their
planet indices 0 to 29, so every save that references them stays valid.
Eidolon Rift moves from the home cluster to the uncharted east; that suits
it, because its planets are already the hardest of the home cluster and its
theme is "where space folds".

### 3.2 Connections

Established (40, all known at the start except where noted):

- **Concord (12):** Prime–Free Port, Prime–Kepler, Prime–Highbank,
  Free Port–Kepler, Free Port–Ember, Kepler–Ember, Kepler–Glacier,
  Kepler–Aurora, Kepler–Highbank, Ember–Aurora, Aurora–Glacier,
  Glacier–Highbank.
- **Rustbanner (7):** Clan Hold–Anvil, Clan Hold–Ironwake, Clan Hold–Cinder,
  Anvil–Cinder, Cinder–Ironwake, Cinder–Foundry, Ironwake–Foundry.
- **Vharr (7):** Hive–Keth, Hive–Silith, Hive–Vharr Gate, Keth–Vharr Gate,
  Silith–Vharr Gate, Silith–Broodfall, Broodfall–Vharr Gate.
- **Independent (3):** Haven–Crossroads, Haven–Outlaw Port,
  Crossroads–Outlaw Port.
- **International (10):** Clan Hold–Free Port (highway), Anvil–Ember,
  Highbank–Narrows (highway), Highbank–Abandoned Works,
  Prime–Abandoned Works, Abandoned Works–Keth, Abandoned Works–Narrows,
  Narrows–Vharr Gate (highway), Narrows–Keth, Narrows–Crossroads (highway).
- **Eastern Gulf (2, charted only by explorers):** Farwatch–Pale Reach,
  Pale Reach–Eidolon Rift.

That is 41; the brief says "about 40", so the list is kept as written.

Hidden or specialist passages (10, unknown until discovered):

| Passage | Through | How you find it | Catch |
|---|---|---|---|
| Ember Verge – Outlaw Port | The Veil | Buy the chart at Outlaw Port, or ping it from Ember's edge | Sensor blackout, pirate ambush chance |
| Foundry – Haven | South Dust Bank | Salvage a Clan survey log in the Bank | Slow, hull wear for L hulls |
| Ironwake – Aurora Expanse | Crucible edge | Mining survey contract | Small and medium hulls only |
| Outlaw Port – Farwatch | Eastern Gulf | Smuggler contact (reputation) | Long jump: extra drive fuel, no rescue |
| Broodfall – Eidolon Rift | The Maelstrom | Vharr standing or relic beacon | Gravity shear, needs a stabiliser |
| Glacier Drift – Haven | The Veil fringe | Explorer ping | Drive fuel x1.5 |
| Anvil – Abandoned Works | North Dust Bank | Graveyard salvage data | Unstable: open some hours, closed others |
| Keth – Highbank | Military corridor | Concord military rank | Restricted: crossing without clearance is trespass |
| Farwatch – Vharr Gate | Eastern Gulf | Long-range jump drive only | Range-limited, Vharr customs on arrival |
| Aurora Expanse – Crossroads | The Veil | Buy from an information broker | Patrol-free, so piracy is high |

The brief's rule is kept: no hidden route is better at everything than the
established one it bypasses.

### 3.3 Chokepoints the layout guarantees

- **The Narrows** is the only highway between Concord and both Vharr and
  independent space. Whoever holds it taxes the east.
- **Central Free Port – Clan Hold** is the only highway into Clan space;
  Anvil–Ember is the back door.
- **Abandoned Works** is the northern bypass of the Narrows, through the
  Graveyard.
- **The Eastern Gulf** has no established link to settled space at all.
  Explorers reach it through hidden passages or a long-range jump drive.
  Tests check that it is reachable "through intended gameplay" (with the
  right chart, equipment or reputation), and that nothing else is cut off.

### 3.4 Geographical regions

| Region | Where | Mechanical identity |
|---|---|---|
| The Crucible | Rustbanner south-west belt | Very dense rocks; big hulls slow and take collision wear, small hulls hide; best metal ores |
| The Veil | Between southern Concord and Outlaw Port | Scanner range and detection cut; hidden routes; pirates; customs blind |
| Eastern Gulf | Between settled space and the east | No fuel, no rescue; long-range drives; rare finds |
| The Narrows | Centre | Tolls, customs, convoys, military stations, blockades |
| North Dust Bank | Across the north | Barrier: blocks conventional routes, hides research sites |
| South Dust Bank | Across the south | Barrier: hull wear, hidden industry, wrecks |
| The Graveyard | Around Abandoned Works | Wrecks, salvage, unexploded ordnance, scavengers |
| The Maelstrom | Around Eidolon Rift | Gravity shear, unstable passages, anomalies |

Every effect must be visible before it hurts (a HUD warning and a map
tint), and every one has a counter: gear, hull choice, route choice or
local knowledge. No unavoidable deaths.

## 4. Security, law and danger

The four familiar labels stay, as a **readout** rather than a rule:
Secured, Patrolled, Frontier, Lawless. Each system (and, later, each
planet's space inside it) has a few numbers, and the label is computed from
them. Danger to *you* is computed separately from security and your
standing with whoever is around:

- A Concord capital is Secured for a citizen in good standing and deadly
  for someone wanted by the Concord.
- Outlaw Port is Lawless to the Concord but runs strict rules of its own.
- Crossroads is busy and safe inside its patrolled lanes and dangerous a
  few km off them.

The existing law code (wanted levels per system, fines, Gravelock prison,
bounties, customs scans, black markets) is kept and fed from the new
numbers.

## 5. Decisions to confirm with Angus

These are big or game-changing, so the plan does not decide them. Each has
a recommendation; the roadmap is written so work can start on Phase 1
before they are settled, except where marked.

1. **Who the Concord are.** In the game today the "Aurelian Concord" are
   ancient aliens who guard relics. The brief describes the Concord as a
   human-style civilian government with flight schools, banks and resorts.
   *Recommendation:* keep the name and colours; make them the settled,
   civilian power the brief describes, with the relic-guardian order as one
   institution inside it. **Needed before Phase 5 (system identities).**
2. **Whether the Vharr trade.** Today the Vharr are hostile aliens who never
   sell and only accept tribute. The brief gives them Vharr Gate, a trading
   gateway with diplomats and customs. *Recommendation:* the Swarm stays
   hostile by default, and Vharr Gate is the one place they trade, behind
   heavy customs and only above a standing threshold. **Needed before
   Phase 5.**
3. **Bringing territory back.** v0.71 removed the territory strategy layer
   ("the late game is a network of stations, not territory"). Phase 9 brings
   faction territory, sieges and colonisation back. *Recommendation:* the
   factions fight each other over territory in the simulation, and the
   player influences it through contracts, supply and reputation rather than
   by owning territory directly. Player stations stay as they are. **Needed
   before Phase 9.**
4. **Old saves.** *Recommendation:* existing saves keep their current
   seeded galaxy and stay fully playable; new games get the atlas; an
   opt-in "move to the new galaxy" migration is offered once the atlas is
   stable (Phase 1.7). **Needed before Phase 1.7.**
5. **Outlaw Port's name.** The outlaw station already in development is
   Gallows Rock (PR 235). *Recommendation:* the system is "Outlaw Port" on
   the map in the brief's terms, named in game after its station, Gallows
   Rock, and the station moves there in Phase 1.
6. **Release numbering.** The brief names releases 0.1 to 0.4, but the game
   is already past v0.90. *Recommendation:* treat them as milestone names
   (Galactic Atlas, The Frontier, Underworld, Living Galaxy); the version
   number keeps following the changelog convention.

## 6. Out of scope for now

Kept for later, on purpose, because the brief says so: more systems beyond
25, new factions, planetary settlements beyond today's landing sites,
multiplayer or any online service.
