# Galaxy redesign: progress

Part of the galaxy redesign plan. Start at [README.md](README.md).

The live checklist. Tick a box in the same PR that finishes the task, and add
the PR number. Claim a task by writing the thread or branch next to it, so
parallel work doesn't collide.

Status: `[ ]` not started, `[~]` in progress, `[x]` done (merged and tested).

## Planning

- [x] Repository audit, design, architecture, roadmap and balance docs (this PR)
- [x] Angus answers the design questions in GALAXY_DESIGN.md section 5
  - [x] 1. Who the Concord are: civilian government, relic order inside it
  - [x] 2. Whether the Vharr trade: hostile, trade only at Vharr Gate
  - [x] 3. Late game: missions, story chains, bases across systems, unlock every ship; no player territory
  - [x] 4. Old saves: not kept, a pre-atlas save starts a new game
  - [x] 5. Outlaw Port is Gallows Rock in game
  - [x] 6. Release names are milestones

## Milestone A: Galactic Atlas

- [x] 1.1 Atlas data (PR #237)
- [x] 1.2 Old saves start fresh (PR #237)
- [x] 1.3 Atlas builder (PR #237)
- [x] 1.4 Remove generated-galaxy assumptions (PR #237)
- [x] 1.5 Switch the game to the atlas (PR #237)
- [x] 2.1 Atlas map drawing (PR #238)
- [x] 2.2 Organic territory borders (PR #240)
- [x] 2.3 Map controls (PR #244)
- [x] 2.4 Overlays (political, geography, resources, discoveries first) (PR #244)
- [x] 2.5 System information panel (PR #244)

## Milestone B: The Frontier

- [x] 3.1 Region modifier module (PR #243)
- [x] 3.2 Regions in play
- [x] 3.3 Region content (PR #247)
- [x] 3.4 Hull and gear counters (PR #246)
- [x] 4.1 Route records and status
- [x] 4.2 Jump gates as places
- [x] 4.3 Jump drive and natural passages
- [x] 4.4 Route planner
- [x] 4.5 Fuel economy
- [x] 4.6 Travel time pass (PR #252; end-to-end target set to 10-15 min)
- [x] 5.1 Identity data model
- [x] 5.2 Concord batch
- [x] 5.3 Rustbanner batch
- [x] 5.4 Vharr batch
- [x] 5.5 Independent and contested batch
- [x] 5.6 Uncharted batch
- [x] 5.7 Station regional identity

## Milestone C: Underworld

- [x] 6.1 Authorities and laws
- [x] 6.2 Local security numbers (and overlay 2.4)
- [x] 6.3 Danger to you
- [x] 6.4 Records and response
- [x] 6.5 Smuggling career
- [x] 6.6 Reputation with organisations
- [x] 7.1 Intel store
- [x] 7.2 Hidden routes and places discovered
- [x] 7.3 Information trading
- [x] 7.4 Personal map tools

## Milestone D: Living Galaxy

- [x] 8.1 Commodities and inventories
- [x] 8.2 Production and consumption
- [x] 8.3 Freight flows and NPC traffic
- [x] 8.4 Ore market regionalised
- [x] 8.5 Economic contracts
- [x] 8.6 Mining concessions
- [x] 9.1 Sovereignty vs control (faction home regions stay protected; whether armies may occupy them is a design call for Angus)
- [x] 9.2 Supply-limited militaries (garrisons sized by war goods from reachable works; overextension and blockades thin them)
- [x] 9.3 Faction diplomacy (relations from measured causes: weariness, occupation, borders, common enemy; ceasefires, embargoes, alliances; every change logged with its reason)
- [x] 9.4 Conflict events (blockades, raids, sieges and liberations from the sim, announced with warnings; a Narrows blockade shuts the highway and jumps and freight go round)
- [x] 9.5 Faction colonies (survey, outpost, settlement; each stage grows only with goods delivered as freight lots)
- [x] 9.5i Mission influence: the missions you pick shift faction power (plan step 1 of "Galaxy systems: what the player actually does")
- [x] 9.5j Conflict contracts: live blockades, raids, sieges and growing colonies post real board work (plan step 2)
- [x] 9.5k Player cargo counts as freight: war-supply and colony-supply runs land as real lots (plan step 3)
- [x] 9.5l Loyalty and envoy jobs: resistance and pacification work moves an occupied system's loyalty, envoy and proof couriers move faction tension (plan step 4)
- [x] 9.5m Show the why: cause lines on shortages, cargo runs and conflict warnings, a law countdown for occupied systems, and the systems that changed hands partly because of you (plan step 5)
- [ ] 9.5b Late-game loop: story chains, base network, ship collection
  - [x] (a) first story chains: Okafor's The Leaky Lane (Concord customs) and Kell's Cold Forges (Clans), `careers/story.gd`, data in `tools/content_story.py`; more chains and (b) base network still to do
  - [x] (c) ship collection: every ship by maker with rewards, moored in a ring round the home base, `careers/harbour.gd`
- [x] 9.6 Anti-snowball and soak: 50-hour soak (`tests_galaxy.gd test_soak`) alone and with a one-faction loyalist; fixes and tuning below
- [x] Galaxy dev tools (with the phases): `--devtools` launch flag only; F9 atlas graph view, economy and faction inspectors; F10 galaxy time acceleration and a one-hour skip (`core/devtools.gd`, screenshots with `godot/tools/devtools_shot.gd`)
- [x] 10.1 News feed: delayed reports from real sim events, with source, under Home > News
- [x] 10.2 History log: wars, changes of hands, colonies, crises and your discoveries, folded into era lines past 120 entries
- [x] 10.3 Named characters: 32 persistent leaders, admirals, organisation heads, fixers, brokers and rivals tied to the news, the sim, brokers, smuggling and the wanted list (Home > People)
- [x] 10.4 Purpose-driven traffic: war patrols, refugees and salvagers called up by battles, sieges, blockades, raids and occupations, sized by security (`flight/purpose.gd`)
- [x] 10.5 Scenario checks: industrial disruption, Narrows blockade, Pale Reach discovery and Veil pirates as live-sim tests that check the chain of consequences (`tests_scenarios.gd`, group `scenarios`)

## Notes for the next session

- The shelved four-ring prototype (a `patrolled` security key in every
  balance table, a `gsim.live` refresh fix) is saved as
  `galaxy-remap/shelved_ring_layout.patch` in the project files. Tasks 1.2
  and 6.2 can reuse those parts; the ring layout itself is not wanted.
- Gallows Rock (merged in PR 235) finds its system by `outlaw_port: true`;
  done in 1.4: the Outlaw Port system is named Gallows Rock in game.
- Phase 1 notes: the atlas lives in `tools/content_atlas.py` (data) and
  `godot/src/galaxy/atlas.gd` (builder; same output shape as
  `galaxy_gen.gd generate()`, which is kept for `--galaxy-size N` dev
  galaxies and the 300-system benchmark). Atlas x and y are percent of the
  16:10 frame (y is not on a 62.5 scale). `db.is_home()` now means the
  starting region (Kepler, Ember, Glacier, Aurora); Eidolon Rift is in the
  uncharted east. Security is no longer atlas data: 6.2 computes it. Hidden passages are in `db.routes` but are not lanes, so
  the Eastern Gulf (Eidolon, Pale Reach, Farwatch) is unreachable in play
  until 4.3 makes passages usable.
- 4.1 notes: `galaxy/routes.gd` (`g.routes`) holds a record per route
  (atlas data, or plain lanes in a seeded dev galaxy). Class defaults for fuel
  and toll are in `routes.gd CLASS`; per-route overrides (`fuel`, `unstable`)
  are in `tools/content_atlas.py _FX`. `galaxy.route()` walks
  `routes.neighbours()`, so blockades and closed routes reroute every jump,
  fuel estimate and map preview. `routes.blockade(id, secs, by)` is the hook
  for conflict events (9.4). Hidden passages can be discovered
  (`routes.discover`, stored in the galaxy state's `passages`) but stay
  unjumpable until 4.3 flips `HIDDEN_JUMPABLE` and adds the jump drive.
- 4.3 notes: known passages are jumpable, with catches from `_FX` keys
  (`ambush`, `wear`, `slow`, `max_cls`, `stabiliser`, `drive`, `ping`) checked
  in `routes.catch_lock()` and rolled on crossing in `routes.cross()` (called
  by `universe.go`). Jump drives are aux items (`jump` tier, `jrange` in
  galaxy units, `spool` s): Jump drive 0.26, Long-range 0.5 (reaches Farwatch
  from Vharr Gate, Outlaw Port or Crossroads), plus a Gravity stabiliser
  (sold in Vharr space) for any jump touching the Maelstrom. With no known
  route, `galaxy.drive_jump()` lets the drive jump straight to a system in
  range (fuel `DRIVE_JUMP x 1.5 x dist/0.2`, at least one lane), after a
  spool (`universe.spool`). The drive marks systems in range on the map and
  pings `ping` passages (Ember to Gallows Rock, Glacier to Haven); a tier 2
  drive plots Farwatch to Vharr Gate. The Keth to Highbank corridor waits for
  clearance in 6.1. Other finds (charts, contracts, standing) are 7.2.
- 4.2 notes: `galaxy/gates.gd` (`g.gates`) puts a gate at each end of every
  highway and lane (`gates.GATED`) in the station planet's space, on the
  bearing of the far system (24 slots, clear of orbital sites). A cross-system
  `universe.go` whose first leg is gated becomes a trip (`gates.begin_trip`):
  waypoint to the gate, or a lightspeed hop to its approach first. In the ring
  the sequence runs queue (NPC freighters, runtime), customs (`gates.CUSTOMS`
  by territory: Vharr 1.0, Clan and Gallows Rock 0; finds go through
  `contraband.resolve_scan`), spool, then `fire()` pays the toll and burns
  fuel once. Gate jumps skip the lightspeed recharge. Arrival (`game.travel`
  calls `gates.arrived`) puts you at the far gate, raises `border_crossed`
  and an arrival scan on a territory change, and sets a waypoint to the next
  gate of a long trip. 6.1 should feed real customs rules into `CUSTOMS`, 6.5
  adds declare, conceal and bribe at the gate, 4.6 tunes `QUEUE_STEP`,
  `SCAN_TIME` and `SPOOL`. Gates are drawn from existing voxel parts (beacon
  pylons and a drawn ring); a dedicated gate model is art work for later.
- 7.4 notes: `galaxy/map_notes.gd` (`g.mapnotes`, store S.mapnotes {marks,
  routes, trips, last}). Marks: one per known system, a kind from `ICONS`
  (pin, trade, mining, danger, explore, base) and a one-line note
  (`NOTE_LEN`), at most `MAX_MARKS`. Saved routes keep the plotted stops,
  planner profile and avoid (`MAX_ROUTES`; same stops replace);
  `load_route` plots only stops still known. Journeys: bus
  `location_entered` with how jump, gate or lightspeed into another system
  (`MAX_TRIPS`). History: intel chart, passage and place records learned in
  play, labelled by `brokers.label`. Map: pins on every overlay (note on
  hover or select), the "Your notes" overlay adds full notes and the
  journey trail; the panel edits marks and lists saved routes, and on that
  overlay opens with the journal.
- 7.3 notes: `careers/brokers.gd` (`g.brokers`, store S.brokers {sold,
  spread, earned, spent}). Brokers in six systems (`BROKERS`: crossroads,
  outlaw_port, free_port, anvil, vharr_gate, farwatch); their desk is the
  INTEL tab of the contract board (replaces CHARTS there). `worth(rec, b)`:
  `VALUE` by kind x `rarity(si)` (rank, uncharted, region) x
  `intel.confidence` x `SPREAD`^brokers already sold to x `LOCAL` within one
  lane x `pay.found_mult`. Zero for common sources (`COMMON`, any `broker:`
  source), expired intel, the broker's own prices, or a sale key
  (`id#grade`; chart level, price period of merchant.STALE) already sold to
  that broker; a survey after its chart pays the difference. Stock: the
  `finds` passage charts, surveys, region site charts (`places`) and market
  readings within `HOPS`, at `MARKUP`. Bought readings carry their source
  (`merchant.observe(si, src)`). Later: named brokers (10.3), org standing
  on broker prices.
- 7.2 notes: `galaxy/finds.gd` (`g.finds`, store S.finds {logs}). Each
  hidden route's ways are atlas data (`how`, content_atlas.py `_HOW`,
  validated: every hidden route has one, `sweep` pairs with `ping`, `drive`
  with the drive catch). Hooks: `explore.ping` -> `on_ping` (scan, past the
  belt), `explore.resolve` -> `on_signal`, `salvage._stripped` and
  `discoveries.claim` (derelict, warwreck) -> `on_salvage` (survey logs per
  system), bus `contract` done (plot contracts now carry `wi`), `step` checks
  standing and contact trust. `buy` ways sell at that system's contract board
  CHARTS tab, listed by region only. The corridor clears at Concord Trusted
  (`CLEARANCE_RANK`, `routes.catch_lock`). Places: region-only POIs
  (`discoveries.REGION_ONLY`) show (`discoveries.shown`) only once an intel
  `place` record exists (key "wi:id"): a ping in range or a pass within
  `SIGHT_R`. galaxy_map reads passages only through intel now. 7.3 can sell
  charts and place records through brokers (records carry `value`).
- 7.1 notes: `careers/intel.gd` (`g.intel`, store S.intel {recs, meta}).
  Records `{id, kind, key, si, src, t, ttl, conf, value, data}`; ttl 0 is
  permanent. Wrapped kinds read live from their stores: `chart`
  (S.galaxy.known; source and time from `meta`, written by
  `galaxy.reveal(si, lvl, src)` and `_chart_neighbours` "nav beacon"),
  `passage` (S.galaxy.passages, `routes.discover(id, src)`, or "jump drive"
  when plotted by drive tier), `sighting` (S.galaxy.seen), `prices`
  (merchant readings, ttl `merchant.STALE`), `signal` (explore contacts,
  confidence from doubt). Anything else is stored with `learn()` and pruned
  once expired; a permanent record is never replaced by a weaker one.
  Confidence fades linearly to `FADE` over a timed record's life, then
  `STALE_CONF`. Route knowledge rules moved into `intel.route_known()`
  (`routes.known()` forwards). galaxy_map, win_galaxy, borders and planner
  read only `intel.level/route_known/seen_age`; the planner cache keys on
  `intel.sig()`. Bus `intel_learned`. `value` is for 7.3 brokers.
- 6.6 notes: `factions/orgs.gd` (`g.orgs`), data in content.json `ORGS`
  (content_law.py, validated). Nine organisations (authority, guild,
  syndicate, settlement), each with `docks` (runs the station dock), `reach`,
  `trade`, `earns`, `minds` and `access` perks. Rep points per org in
  S.orgs on reputation.gd's six ranks (`STEPS`). Effects where it works:
  Hostile dock refuses clearance (`dock_refusal`, interact.gd `held`; also
  `reputation.refusal`), `buy_mult`/`sell_mult` by rank on shops
  (`reputation.discount` takes the better), drive fuel (`fuel.unit_price`),
  gate tolls (`gates.toll`), cargo sales (`merchant.sell_price`), fence
  (`contraband.price`); `tag_offers` stamps `org` on cargo board offers
  (contact's org for runs, the dock's org if it earns hauls), scales pay and
  drops a Hostile org's work; perks `fast_lane` (`scan_mult` on gate and
  dock customs), `queue_skip` (`gates.start`), `inner_circle`
  (`smuggling.tier_cap`). Events: bus.contract (hauls carry `org` and
  `contact`), cargo_sold, `reputation.on_crime` -> `on_crime` (only
  witnessed crimes), `smuggling.declare` -> `on_declare` (betrayal of a
  fixer's load), `law.pay_record` -> `on_fines`, board missions via
  `reputation.on_board_mission`. The old morality links are gone: black
  market sales and hidden hauls no longer cost the law's faction rep, and
  contact runs no longer pay rep to the drop station's faction. Later:
  orgs as mission-chain posters (9.5b), named leaders (10.3), reputation as
  a discovery condition (7.2).
- 6.5 notes: `careers/smuggling.gd` (`g.smuggling`). Customs hail: when
  `contraband.start_scan()` or a gate's customs roll (`gates._begin_scan`,
  new `hail` phase) would scan you with goods banned in that system aboard,
  `open_hail()` holds the scan and the comms card (`ui/event_prompt.gd`, src
  `customs`, third button `comms_alt`) offers Declare (goods seized, no
  record), Stay quiet (the old scan; the default after `HAIL_TIME`) and,
  where `authority.corruption(si)` >= `BRIBE_MIN`, a bribe (`odds()`:
  corruption, less per wanted level, more per contact trust). A refused
  bribe is the new `bribery` act (content_law.py) and scans at once. The
  arrival-gate border scan uses `contraband.start_scan` when you carry
  banned goods, so it hails too. Contacts: content.json `CONTACTS`
  (content_law.py, validated: each deals goods legal on their own dock),
  met when you dock (`merchant.step` -> `meet()`), post `RUNS` runs on the
  cargo board (`merchant.offers` -> `runs_for()`, cooldown `RUN_COOL`) to
  open stations where the good is banned, up to tier trust + 1. Pay:
  `run_pay()` = haul pay x (`RUN_BASE` + `RUN_RISK` x `exposure()`) x trust;
  `route_risk()` multiplies the clean chances of every customs check on the
  planner's quiet path where the good is banned (departure gate, arrival
  gate on a border, the drop's station customs). The open board no longer
  rolls the `smuggle` twist. Insurance: `merchant.insure_lock()` refuses
  while contraband is aboard; a `scanned` event with finds voids the policy.
  Paperwork: `paper_price()` / `lose_paperwork()` cancel a pending
  faction-wide spread where corruption >= `PAPER_MIN` (Clan space today),
  on the Wristlink law page with the contacts list. Gate customs chances
  still come from `gates.CUSTOMS` by territory. Later: contacts as named
  characters (10.3), standing with syndicates (6.6), smuggling routes as
  intel (7.x).
- 6.4 notes: `careers/law.gd witness(wi, p)` names who saw a crime ("" for
  nobody): a police ship within `POLICE_EYE`, station sensors within
  `STATION_EYE`, gate cameras, a working relay within `RELAY_EYE` (relays no
  longer see the whole planet), a passing traffic ship half the time, else a
  patrol sweep at `coverage_at()` that fades to nothing at
  `authority.LANE_FAR` from the station and gates (`authority.lane_dist()`).
  Records carry `by` and `auth`. Faction-wide records: `S.law.wide[law key]`
  {lvl, from, since} and pending `S.law.spread`; a local warrant of
  `SPREAD_MIN`+ under a law with a faction (concord, clans, swarm) spreads
  one level lower after `SPREAD_TIME` (x `SPREAD_SLOW` with no working relay;
  a relay hack adds `SPREAD_TIME`). `wanted(si)` is the higher of the local
  and wide records, so danger, traffic police and arrests read it;
  `local_wanted()` is the system's own. Paying the home record clears its
  copies for no extra fee (`wide_fee`). Response: `step_response()` replaces
  the old fixed police timer; `response_eta()` from coverage, `lane_dist`
  and the station planet, 10% faster per level over 2, warning at
  `RESP_WARN`; `responds(si)` adds Clan and Swarm space (their own faction's
  ships). 6.5 can hook bribes into `resp` and the spread.
- 6.3 notes: `careers/authority.gd danger(si)` gives {level, why}: the 6.2
  label read through your standing with the authority's faction
  (`faction` in content_law.py) and your wanted level there. Wanted 2+ or a
  faction that attacks you on sight (Hostile standing; the Swarm always) is
  `hostile`; patrols that do not protect outsiders (Clans, Swarm) guard you
  only from Friendly up, else `lawless`; Unfriendly or wanted 1 is one step
  worse. `danger_key()` maps it to core / frontier / outer (Hostile is
  outer) for travel events, ambushes (`pilot._danger`), freight
  interdiction and `planner.sec_risk()`. `universe.security()` stays the
  system's own key (sites, services, `lawful()`, rent, pay). For a new
  pilot every system's danger key equals its security key, so the opening
  balance is unchanged. Shown on the HUD (under the system name), the map
  panel, the Wristlink law page and the Security overlay (now coloured by
  danger to you).
- 6.2 notes: `careers/authority.gd numbers(si)` gives coverage, crime and
  customs (0-100) and the derived label (`level_of`, GALAXY_BALANCE.md
  section 2). Coverage = authority `patrol` (content_law.py) + `POSTS`
  (per-system police posts, with the reason shown in the Wristlink law page)
  + capital and staffed station, times the region's detect factor; then the
  ruling faction's garrison and enemies at war next door (gsim), then
  working comms relays, customs checkpoints and gates. Orbital sites are
  picked from `static_numbers()` (no sim, no sites), so they stay put.
  `universe.security()` is now `authority.sec_key()`: Secured is `core`,
  Patrolled and Frontier `frontier`, Lawless `outer`; an authority with
  `protects: false` (Clans, Swarm, syndicate) is `outer` whatever its
  coverage, until 6.3 rates danger by standing. Every system keeps its old
  key except Abandoned Works (now Lawless, as section 2 asks). No `patrolled`
  balance key was added: the tables still read three keys.
  `law.witnessed()` uses `coverage_at(wi, p)` (thins off the station planet
  and away from the station and gates), so Clan and Swarm law are seen in
  their own space. Station customs scans use `customs(si)`; the planner's
  safest and quiet profiles use `planner.sec_risk()` / `sec_watch()`. The map
  has a Security overlay. Gate customs (`gates.CUSTOMS`) still go by
  territory; 6.5 can feed `customs(si)` in with declare and bribe.
- 6.1 notes: `tools/content_law.py` holds the law table per authority
  (`concord`, `free_port`, `colony`, `clans`, `swarm`, `syndicate`, `none`:
  act -> [wanted, fine], banned goods, `customs` and `corruption` numbers),
  validated by `validate_law()` and shipped as content.json `AUTHORITIES`.
  `careers/authority.gd` (`g.authority`) is the only reader: `key_of(si)`
  (identity authority; a faction that took the system from its territory, or
  holds an unruled one, brings its own law), `penalty(kind, si)`,
  `illegal_good(k, si)`. `law.on_crime` asks it first and drops legal acts;
  `contraband.resolve_scan` takes only banned goods; salvage reports the
  first cut of a hulk as `salvage` (a crime only under Swarm law). Who sees a
  crime is still `law.witnessed()` (lawful security only), so Clan and Swarm
  laws bite at gates today and everywhere once 6.2 gives them coverage.
  `customs`/`corruption` are unused until 6.2 (feed `gates.CUSTOMS`) and 6.5
  (bribes). The Keth to Highbank corridor clearance is still open.
- 5.1 notes: `tools/content_identity.py` holds every system's identity
  (government, authority, economy, exports, imports, population, landmark,
  flavour, traffic mix, music, ambience), validated by `validate_identity()`
  and shipped on each ATLAS system as `identity`; `galaxy.identity(si)` reads
  it ({} in seeded dev galaxies). Used now by `merchant.profile()` (exports
  and imports are the station's market), `traffic.roles_for()` /
  `identity_roles()` (fleet mix; police only from a lawful main station) and
  `traffic.load_cargo()` (freighters carry the loading system's exports as
  `goods:` items), and the map panel (government, economy, population,
  landmark, trade). `authority` is the key 6.1 hangs law tables on; `music`
  and `ambience` are mood keys the 5.2-5.6 batches score and record.
- 5.2 notes: `tools/content_showcase.py` holds each batch's showcase
  (generated systems' world names and types, capital first; station name;
  capital city [name, maker, line]; landmark [voxel model, scale]; two or
  three signature contracts), validated by `validate_showcase()` and shipped
  on ATLAS systems as `showcase`; `galaxy.showcase(si)` reads it. Applied in
  `atlas.gd` (worlds), `universe.station_name()`, `capitals.gd` (city, maker
  before `HOME_CITIES`). `galaxy/landmarks.gd` (`g.landmarks`) draws the
  landmark round the station planet on the bearing furthest from sites and
  gates, logs a first visit (`landmark_seen` on the bus), and posts the
  signature contracts: a haul is an extra offer on `merchant.offers()` (no
  dice), an escort or bounty relabels one of `merc.offers()` own offers; they
  take turns per system. `audio.gd MOODS` lean the space layers by identity
  `music`; `SYS_BEDS` play a bed by identity `ambience` in space (busy, quiet
  and forge recorded by `tools/audio.py --system-beds`; hive, void and storm
  wait for their batches). 5.3-5.6 add SHOWCASE entries and their beds.
  Screenshots: `godot/tools/landmark_shot.gd`.
- 5.3 notes: Rustbanner SHOWCASE entries for Clan Hold, Anvil, Cinder,
  Ironwake and Foundry (worlds, cities Bannerhold, Smeltgate, Ashport,
  Grindhollow, Keelyard; makers WarTech, Atlas, Optimus, Umbra, Optimus) and
  the storm bed (`amb_sys_storm`, Ironwake). Landmarks reuse existing
  `vx_lm_*` models (bastion, forge, solarfarm, rockhold, logihub); dedicated
  Banner Wall, Burning Fields and Slipways models are art work for later.
  Codex `sys_` entries for all five. No new Clan maker: the six MAKERS stay.
- 5.4 notes: Vharr SHOWCASE entries for Vharr Hive, Keth, Silith, Broodfall
  and Vharr Gate (worlds; stations Crown Spire and Customs Maw; cities
  Thousandvoice, Kethmaw, Prismhollow, Warmcomb, Gatecomb; makers Umbra,
  WarTech, Helix, Corvane, Atlas, each framed as the one outsider maker the
  Swarm tolerates there) and the hive bed (`amb_sys_hive`, all five;
  `tools/audio.py --system-beds amb_sys_hive` records one bed). Landmarks
  reuse megadish, forge, icetower, greenhouse and bastion; grown Swarm
  landmark models and a Swarm ship maker (Vharr Gate tech hulls) are for
  later and need Angus. Codex `sys_` entries for all five.
- 5.5 notes: SHOWCASE entries for Haven, Crossroads, Gallows Rock, The
  Narrows and Abandoned Works (worlds; stations Four Lanes Exchange, Toll
  Line Station, Receivers' Dock; cities Shaftside, Lanesend, Lowtown,
  Tollmarket, Lights-On; makers Optimus, Helix, Umbra, WarTech, Atlas).
  Gallows Rock's identity landmark is now the Lantern Market (the rock is
  already drawn as the den), and landmarks.gd keeps it clear of the rock.
  Abandoned Works gets a new `wreck` bed (`amb_sys_wreck`); the `void` bed
  waits for 5.6. Landmarks reuse rockhold, logihub, bazaar, megadish and
  elevator; dedicated Toll Line and Dead Works models are art for later.
  Codex `sys_` entries for all five.
- 5.6 notes: SHOWCASE entries for Eidolon Rift, Pale Reach and Farwatch,
  so all 25 atlas systems are showcased (tested). Kept small by design:
  stations Rift Watch, Arch Camp and Listening Post; cities Last Light
  (Eidolon keeps its home-cluster name, now with the relic order and a
  Vharr brood camp), Archfoot and Earshot; makers Umbra, Helix, Atlas.
  Landmarks reuse statue (the Fold), habring (the Pale Arch) and megadish
  (the Farwatch Dish); dedicated Fold and Arch models are art for later.
  The `void` bed (`amb_sys_void`) is recorded, so every ambience key now
  has a file. Codex `sys_` entries for Pale Reach and Farwatch (Eidolon's
  already existed).
- 5.7 notes: `factions/faction_style.gd` STATIONS holds one style per
  authority (concord, clans, swarm, free_port, colony, syndicate, none):
  hall kit, backdrop, ambient and lamp colours, floor light pools, hall
  paint, floor names, tagline, crowd mix, decor stand-ins, set dressing and
  shuttered shops. `station_key(g, si)`: a big faction holding the system
  wins (a Vharr-held Highbank is a Swarm station), your own space keeps the
  plain hall (Kepler), else the identity's authority. New hall kits `_clan`,
  `_hive` and `_gilt` are recolours of the hall kit (interior.py
  REGION_KITS, station_hall.py for the atrium plating). In lawless space the
  Back Room opens as a black market fence (`fence` item, contraband
  `sell_all`); Gallows Rock keeps it for the fixers' jobs. Tested in
  `area.test_station_identity`; `godot/tools/station_shot.gd` screenshots
  any system's station.
- 4.6 notes: `tests/travel_probe.gd` (`--travel`, `--tp-only moon,planet`,
  `--tp-verbose`) flies the balance doc's journeys through the sim and prints
  them against their targets; `measure()` feeds `test_travel_times`. A trip
  to another planet spools in flight (`universe.spool`, `TRIP_SPOOL`, off in
  smoke tests via `universe.trip_spool`), then `scenes.jump(pi, dur)` plays
  a tunnel of `universe.trip_tunnel()` seconds; `Seq.shape()` keeps a long
  tunnel's ramp in and out at the usual length. Nothing hits the ship while
  the tunnel plays (`scenes.jumping()`, `pilot.take_hit`).
- 2.3 to 2.5 notes: map input lives in `galaxy_map.gd` (section
  "controls"); rebindable map actions are the "Galaxy map" category in
  `controls.gd` (context `map`). The plotted route is `galaxy.gd plan()`
  (stops in order, saved in the galaxy state's `plan`, a stop drops when you
  arrive); 4.4 should extend it, not replace it. `galaxy.seen_age()` feeds
  the panel's "last update" (stamped on arrival in `seen`). Overlay fog goes
  through `galaxy_map.gd ov_shows()`: new overlays (security 6.2, trade 8.x,
  crime 6.x) must use it. The panel's rows come from
  `win_galaxy.gd system_facts()`; fill "Imports, exports" from 8.x and add
  region hazards from 3.1 in `hazards_text()`.
- 3.1 notes: `galaxy/regions.gd` (`g.regions`) answers "what environment
  is here": `of_system(si)`, `of_planet(wi)`, `here()` and `at_atlas(p)`
  (a 40x25 grid built from the ATLAS.regions blobs). Shapes and system
  membership come from the atlas data; the modifier values (scan, detect,
  fuel, speed, wear, hazard, rocks, rescue), HUD warning and counter text
  per region are in `regions.gd MODS`.
- 3.2 notes: `flight/region_fx.gd` (`g.rfx`) applies them. Entering a
  region's system shows a banner and an alert card; effects wait `WARN_T`
  (8 s), then ramp in over `RAMP` (4 s). Speed and fuel in `ship.fly`
  (Crucible speed loss and all wear scale with hull size, `SIZE_K`), scan in
  `explore.ping_range()`, detect in `contraband.scan_range()` and hostile
  sight (`combat.gd`), wear adds structural damage (`damage.gd` scar),
  Maelstrom `shear` drifts the ship unless a gravity stabiliser is fitted,
  the Gulf's tug is long-haul (`RESCUE_FAR` x fee), jumps into or out of a
  region pay its fuel multiplier (`rfx.jump_fuel`), belts use `rocks`. The
  galaxy map's system panel lists each region's warning, effects and counter.
  3.4 adds the other counters (shielding, sensor booster).
- 3.4 notes: `rfx.fit()` says what share of each penalty your ship cancels:
  Hull shielding (aux, `shielding` 0.7) cuts wear and half that share of
  speed loss; Sensor booster (scanner, `fog` 0.75) and the hull `scan` stat
  cut scanner-range loss; stealth hulls cancel raised detection; the
  stabiliser cancels shear. `speed_full`/`scan_full`/`detect_full` give the
  at-full-strength numbers; `fit_line()` is shown on the alert card. Aux is
  one slot, so shielding competes with the jump drive and stabiliser.
- 4.5 notes: drive fuel price per system is `fuel.gd price()` (security
  default `PRICE_SEC`, overrides `PRICE_AT` by atlas key, none in
  `DRY_REGIONS`, the Eastern Gulf); `universe.refuel_drive()` charges
  `fuel.unit_price()`. `DEPOTS` force a Fuel stop site on those systems'
  station planets (`universe.sites()`), and dry systems get no fuel stops.
  Fuel cells and hydrogen in the hold burn as drive fuel (`fuel.harvest()`,
  `HARVEST`). `fuel.drive_stranded()` (no pump you can reach or pay, less
  than `exit_cost()`) shows a HUD card with "Burn hold fuel" and "Call fuel
  courier" (full tank after `COURIER_T`, on credit), so a drive never
  softlocks; the thruster tug stays the floor. Map panel: "Fuel price" row,
  and `fuel_text()` warns before a jump into a dry system you could not
  leave. Thruster fuel stays free. 4.4's planner should use
  `fuel.sells()`/`exit_cost()` for refuel stops.
- 4.4 notes: `galaxy/planner.gd` (`g.planner`) plans `galaxy.plan()` with a
  profile (`ORDER`: fastest, cheapest, safest, quiet) and an optional faction
  to avoid (`plan_mode`, `plan_avoid` in the galaxy state). Edge weights are
  `weight()`; safest and quiet read 6.2's numbers (`sec_risk()`,
  `sec_watch()`). `_cut()` splits the path into jumps the
  tank can make (same fuel sum as `universe.drive_cost()`), with refuel
  stops at `fuel.sells()` systems. `galaxy.route()` returns
  `planner.slice()` for systems on the plotted path, so jumps fly the plan;
  `galaxy.plan_hop()` is the next jump's end. 4.2 gates: if a gate adds a
  per-route time or customs cost, add it to `weight()` (fastest, quiet).
- 3.3 notes: what each region holds is `regions.gd CONTENT` (`content(key)`,
  `content_of_planet(wi)`, `finds(key)` for the map panel's "Finds" line).
  `discoveries.gd` mixes in region-only POI kinds (`REGION_ONLY`: Graveyard
  war wrecks, Crucible deposits, Veil smuggler hideouts, Gulf and Maelstrom
  void rifts); the first `REGION_FORCED` POIs of a region planet are its own.
  `explore.gd signals()` adds `extra` signals and leans the mix to the
  region's kinds (Gulf anomalies, Graveyard derelicts), with `sig_mult` on
  scanner data. `plots.gd` shifts Crucible grades towards A and adds
  cindrite; `salvage.gd` raises the Graveyard's black-box chance (`box`).
- 8.1 notes: `careers/market.gd` (`g.market`, store S.inventory {stock
  {si: {good: units}}}). Twelve goods in content.json COMMODITIES
  (`tools/content_market.py`: four raw, four processed, four manufactured);
  a station trades its identity's exports and imports plus its economy's
  goods (`ECONOMY_TRADE`), read through `merchant.profile()`. Sellers sit at
  `TARGET_SELL` of capacity, buyers at `TARGET_BUY`; capacity (liquidity)
  comes from population. Price factor `(target/stock)^ELASTIC` in
  [`FLOOR`, `CEIL`]; `take`/`put` never go below 0 or above capacity. The
  drift back to target in `market.step` is the stand-in 8.2 replaces with
  recipes. The old `S.merchant.markets` stock and demand are dropped on load.
- 8.2 notes: `careers/market.gd` replaces the drift with a real economy
  ticked every `STEP` s (`sim(dt)`). Makers top up to target at
  cap/`PROD_T`; raw goods from nothing, made goods from content.json
  `MAKES` (`tools/content_market.py`): one unit of each input the station
  trades, down to `RESERVE` of that input's target, else `short()` names
  the missing input (trade terminal "no bulk ore"). Salvage yards
  (`LOCAL_WORKS`) need no inputs. Buyers use target/`USE_T` and work off any
  surplus in `ABSORB_T`. Supply: a buyer below target draws from the
  nearest maker with stock over open routes (hidden passages count
  `PASSAGE_HOPS`; blockaded or closed carry nothing), at
  cap/(`FLOW_T` * hops^`HOP_EXP`); a drained maker counts `FILL_W` hops
  further. `disrupt(si, secs)` stops a system's works (saved in
  S.inventory.down). Measured: Ironwake down puts ore at Cinder up about
  28% within 30 min and back within 15 min of reopening; 50-hour soak
  median 1.00, nothing pinned at floor or ceiling (Keth plating sits near
  1.4x: the Swarm imports its ore). Offline the economy is paused.
  `ECONOMY_TRADE` gained inputs so every maker trades one: settled buys
  alloys, capital coolant, trade biomass, military water. 8.3 swaps the
  abstract flow for visible haulers.
- 8.3 notes: `careers/market.gd` swaps 8.2's instant supply for lots in
  transit (S.inventory.freight: id, good, from, to, units, eta, the route
  ids crossed, hauler). A buyer under target orders from the maker with the
  best price gap less `FREIGHT_COST` a hop, up to target plus its smoothed
  use (`_use`) times the transit time, at most `LOT` of its capacity per
  order and one order per `ORDER_T` * hops^`HOP_EXP`, which keeps 8.2's
  throughput. Transit is `TRANSIT_T0` + `TRANSIT_HOP` * hops^`HOP_EXP`.
  `flight/traffic.gd`: a docked hauler `claim()`s a lot leaving its system
  and flies it to the buyer's main station; docking there `deliver()`s it
  (and it may claim a lot back home). A lot no hauler carries lands at its
  eta; a carried one waits for its hauler up to `LATE`. `traffic.remove()`
  (ambush, raid) `lose()`s the lot; `traffic.build()` (a load) unbinds every
  lot, so a lot lands once. Haulers with no lot carry ore (not a commodity),
  so no market goods come from nowhere. Piracy: `raid(route id, secs)`;
  lots crossing a raided route lose `PIRACY_LOSS`, tallied in
  S.inventory.lost. Measured: pirates on Ironwake-Cinder take ore at Cinder
  from 1.08x to 1.34x; soak median stays 1.00. The live order book resets
  when the game state changes (`_check_game`). 8.5 can read `freight()` and
  `inbound()` for real needs; 9.4 conflict events can call `raid()`.
- 8.4 notes: `careers/economy.gd` `region_si()` scales mined-ore prices
  by system on top of the global market, from what the station does with
  bulk ore in `careers/market.gd`: a buyer (refining, industry, trade,
  brood) pays 0.85 + 0.35 x its live bulk ore price factor (+20% at
  target, up to +48% when its yard runs dry, so a raided ore line makes
  the foundry dearer), a mining system pays 0.75 + 0.1 x factor (-15%),
  others the plain rate. Cinder pays about 1.2x, Concord Prime 1.0,
  Ironwake 0.85. The market tab says why; the map panel has an Ore price
  row (the usual rate, not today's). Selling ore does not fill the
  station's bulk ore shelf: mined ore stays in its own global market.
- 8.5 notes: cargo contracts on the trade terminal come from
  `careers/market.gd` `needs_from(si, dests)`: every buyer of a good this
  station makes, reachable over open routes, whose `need()` (target plus
  `NEED_T` of its smoothed use, less stock, lots inbound and loads on
  contract) is at least `NEED_MIN`, ranked by the buyer's price factor
  less freight. `merchant.offers()` posts the top `OFFERS`, at most two to
  one drop, and withdraws a run once `still_needed()` is false; fewer
  needs, fewer runs. Accepting `take()`s the load from the maker (keeping
  `SPARE_KEEP` of its target), delivering `put()`s it into the buyer (a
  full store spills to `lost`), a failed or lost run is tallied lost.
  Loads on contract (`econ` jobs) count as inbound in `sim()`, so NPC
  buyers don't order them twice. Pay scales the load part by the buyer's
  price factor. Signature runs (5.2) are real freight when their origin
  makes the goods and the drop buys them (then posted only while needed);
  the rest stay named consignments (about two thirds of them: their drop
  doesn't import the good). Ore orders (`economy.make_contract` deliver)
  name `ore_client()`, the open ore buyer paying the most (8.4), and pay
  its rate. Station shortage and glut events pick the good the station is
  really shortest or fullest of.
- 8.6 notes: `careers/plots.gd`. A plot an AI faction holds is a
  concession (`concession()`); `buy_licence()` gives rights for `LIC_TIME`
  (2 h play time), so `has_rights()` (contracts, home, licence) clears
  illegal mining, poaching and drone limits. Fee `LIC_FEE[grade]` x
  (0.4 + 0.6 x richness) x standing discount; the Swarm (`sells` false)
  never licenses, Unfriendly and worse are refused. Every plot's wear
  rises by ore cut / `RESERVE[grade]`, decays by half in `DEP_HALF` (4 h),
  stored lazily as [wear, time] and dropped once recovered. `richness()` =
  1 - wear, never below `RICH_FLOOR` (0.35); it scales the grade bonus and
  the fee. `yield_si(si)` averages richness over a system's plots and
  scales its mines' bulk ore output in `market.gd sim()`, so a worked-out
  system runs at 35% and recovers; faction NPC miners don't add wear.
- 9.4 notes: `galaxy/conflicts.gd` (`g.conflicts`), stepped at the end of
  `galaxy_sim.strategy()` with the sim's seeded rng and its own clock
  (S.galaxy.conflicts.t, so offline catch-up ages events). Blockades: a
  faction at war picks the best route into its enemy's space from a system
  it holds or an unclaimed one next to its own, backed by a garrison of at
  least `BLOCK_MIN` of its cap (`targets()`: highways 3x, chokepoints and
  junctions 1.5x, enemy system value); announced `BLOCK_WARN` ahead with the
  detour, then `routes.blockade()` (refreshed each step, tagged with the
  event id) for `BLOCK_T`; lifts early when the war ends or the backing
  garrison drops under `BLOCK_HOLD`. At the start the Concord's best is the
  Narrows highway to Vharr Gate. Raids: factions at war (or rivals over
  `RAID_TENSION`) and Gallows Rock pirates call `market.raid()` on the route
  with the most freight. Sieges and liberations: every fleet gets a record
  at launch (`fl.cid`, a warning with its eta) and every battle one
  (`c.cid`); after `SIEGE_AFTER` the system's works are disrupted; a
  sovereign attacking its occupied system is a liberation. Attacks on
  protected home regions get no record (they cannot fall; the Vharr hit
  Highbank every minute or so). Warnings go to notifications only for
  systems you know within `MAX_JUMPS` or on your plotted route, with a
  banner when it touches your system or route. Log in
  S.galaxy.conflicts.log for 10.1 and 10.2; the Factions window Standing
  page lists live conflicts, the map panel has a Conflict row. Measured: a
  3 h free run announces 7 blockades (two called off), 8 faction raids and 5 pirate raids.
- 9.5 notes: faction colonies live in `factions/colonies.gd` (second half,
  `fcol*` / `f*` names) beside your own stations, with three stages under
  their own names (`FSTAGES`: Survey, Outpost, Settlement). `galaxy_sim.expand()`
  no longer claims a system outright: it pays the same credits for a survey
  (`colonies.survey()`), and a faction grows one colony at a time
  (`growing()`). Each stage needs a bill of goods (`FNEEDS`: plating, parts,
  coolant for an outpost; alloys, food, meds, parts for a settlement).
  `faction_step()` (called from `strategy()`) orders lots of what is still
  missing from the nearest works the faction may use (its own, unclaimed,
  an ally's; not embargoed, not disrupted; at most `FMAX_HOPS`), taking them
  out of the maker's stock above `FKEEP` of its target, and ships them with
  `market.ship()` tagged `col`. They fly, get claimed by haulers and raided
  like any lot; `market._land()` hands them to `colonies.receive()` instead of
  the station store, and `inbound()` and the order book skip them. Only what
  lands counts. Outpost: control and sovereign change together (a peaceful
  claim), garrison at 15% of cap; `fmult()` gives 0 / 0.5 / 1 of a system's
  garrison cap and income by stage (no record = 1, so home systems and older
  saves are unchanged). A survey nothing reaches for `FABANDON_T` of play
  time, or one another faction takes, is abandoned; a conquered outpost grows
  for its new holder. Offline there is no economy, so lots ordered wait in
  transit and no play time passes. Log in `S.galaxy.fcol_log` for 10.1/10.2.
  Measured: a Concord colony at the Narrows is an outpost after 5 min and a
  settlement after 20 min with the economy running. `market.short()` now
  checks for a new game first (it could read the last game's shortages).
- 9.5i notes (mission influence, Angus's rule of 20 Dec 2026: every faction
  offers missions, the ones you work for gain power, the ones you work
  against weaken slightly, none is ever eliminated): `factions/influence.gd`
  (`g.influence`, store `S.influence`). A finished contract helps its poster
  (AI factions only) and hurts its target (`reputation.rival_of()`, now with
  blockade foe and convoy Clans; other careers via `reputation._on_contract`).
  Help pays `MINUTES` (3) of the poster's income into its treasury; hurt takes
  the same value of garrison off the target in the mission's system (else
  spread), never below `FLOOR` (50%) of a garrison's cap or of the faction's
  home baseline. Pushes taper after `TAPER` (5) per faction per hour.
  `pay_mult()` adds up to 30% board pay for a faction holding less galaxy
  than average. The Vharr post work (deliver, salvage, convoy; Standard at
  most) once you are not Hostile to them. Contract cards show "Faction power:
  Helps X · Hurts Y"; the Factions window has a Your influence section.
  Measured: six Concord missions in 30 min leave the Concord measurably
  stronger and the Vharr a little weaker than the same galaxy left alone.
- 9.5j notes (conflict contracts, plan step 2): `careers/conflict_jobs.gd`
  (`g.cjobs`, store `S.cjobs`, synced every 10 s from `economy.step`). Each
  live conflict near you or on your plotted route (`conflicts.relevant`)
  posts board work for the factions in it: blockade = break (ends it via
  `conflicts.resolve()`) + run; raid = hunt (ends it) + freight escort;
  siege/liberation = defend + attack + relief; a growing faction colony =
  colony escort. They are the board's own jumpers, blockade and convoy jobs
  moved to the conflict's capital planet, at the poster's tier (Vharr
  Standard at most), +25% pay, up to 4 on top of the ordinary board, gone
  when the cause ends. Done, they go through `influence.push`; defend and
  relief hit the attacking fleet (`influence.hit_force`, at most half of it)
  instead of garrisons. The random blockade job is gone from the board, and
  a cargo run's blockade twist needs a real blockade or siege at the drop
  (`merchant.real_blockade`).
- 9.5k notes (player cargo as freight, plan step 3): `careers/supply_runs.gd`
  (`g.sruns`, store `S.sruns`). Trade terminals at stations that make the
  goods post up to two supply runs beside the 8.5 cargo runs: war goods
  (plating, parts or coolant) for a faction system below full supply or
  under siege, and the goods a growing faction colony still needs. Posted
  by the faction (no org tag), +15% pay and underdog pay. Accepting puts a
  real lot in transit with `market.carry()` (hauler `market.PLAYER`: never
  arrives on its own, never claimed by NPC haulers, no piracy share), tagged
  `col` or `war`, so colonies and the front's need count it as inbound.
  Docking at the drop lands it via `market.deliver()`: a colony lot builds
  the stage (`colonies.receive`), a war lot goes into the front's stockpile
  (`sruns.receive`), which adds to `galaxy_sim.supply(si)` (1.5 units per
  point of garrison cap fill it, a full one lasts 40 min, lost if the
  system changes hands). Done, the run is a cargo haul for the posting
  faction (`reputation._on_contract` reads `fac`), so it goes through
  `influence.push`.
- 9.5l notes (loyalty and envoy jobs, plan step 4): more causes in
  `careers/conflict_jobs.gd`. Every occupied system near you posts
  resistance work for its legal owner (sabotage = jumpers on the
  occupier's picket, smuggle = blockade run) and pacification work for the
  occupier (patrol = jumpers on resistance fighters, aid = convoy). Done,
  each moves `S.galaxy.loyalty` by `LOYAL_PUSH` (8, about five minutes of
  occupation) up or down; at 0 `galaxy_sim.sovereignty` hands the system
  over on its next step. Each faction pair posts an envoy escort (convoy,
  from the weaker side, in war, ceasefire or rivalry: tension -`ENVOY_T`,
  plus `ENVOY_WEARY` weariness in a war; hurts nobody) and a proof courier
  (blockade run, from the stronger side, in ceasefire, rivalry or peace:
  tension +`ENVOY_T`, works against the other side). Tension still drifts
  back to its measured target over about 30 min. Both scale with tier and
  the poster's influence taper, repost every 15 min while the cause lasts
  (`cbase` keeps one of each on the board), and the board holds up to 6
  conflict offers. Cards add the loyalty or tension line (`sway_note`).
- 9.5m notes (show the why, plan step 5): `market.cause(si, good)` reads the
  live sim for why a store is short: a siege that stopped the works, a
  maker out of an input, or a blockade, raid, closed route or embargo/war
  on the way from the nearest maker (breadth first over every route, open
  or not), else that maker's own trouble. Shown as a "Why:" line in the
  trade window and at the end of `need_text` (cargo runs).
  `conflicts.reason(e)` ("the Vharr are at war with the Concord over
  fighting at Ironwake") goes on every warning and map panel line.
  `galaxy_sim.law_eta(si)` (-1 not occupied, -2 clock stopped) shows on the
  map panel, and a warning fires `LAW_WARN` (5 min) ahead of the handover
  (`S.galaxy.law_warn`). `influence.touch()` notes your work in a system
  (every push, galaxy-event kills, loyalty jobs); `influence.on_flip()`,
  called from battles, law handovers and colony claims, records a flip
  when you worked for the winner or against the loser there within 30 min
  (60 for law), notifies "Partly your doing", and the Factions window
  lists the last five.
- 9.6 notes (anti-snowball and soak): `test_soak` runs the whole galaxy
  (economy, freight, colonies, sovereignty, supply, diplomacy, conflicts,
  mission influence, conflict and loyalty jobs, supply runs, piracy) for 50
  accelerated hours in 20 s strategy steps, once alone and once with a
  scripted loyalist who finishes a job every 6 min for the faction that did
  worst alone (conflict job, supply run, piracy on its rival's freight, plain
  contract, all at one front). First run found: the Vharr settled all
  independent space in 75 min, then the map froze for 48 h; treasuries piled
  up to millions and garrisons refilled at 5% of cap a second, so missions
  changed nothing; the AI judged its edge on its whole garrison but sent 60%,
  so most attacks were hopeless and drained border garrisons; the Narrows
  (value 147, cap 409, x1.6 defence) was a fortress nobody could retake;
  expansion and attack odds were per step, so offline catch-up in 60 s steps
  expanded 30x less. Fixes in `galaxy_sim.gd`: `chance()` scales odds by
  step, battles run in `STRAT_DT` slices, `REBUILD_T` 900 s from empty to cap,
  `COLONY_CAP` 160 outside home regions, combined offensives from every
  bordering system (`SEND` 0.6 of each) judged on what is sent, protected
  systems never targeted, `lead_vs()` (a bigger faction needs a bigger edge,
  0.85-2.0) and `lead_mult()` on expansion, `overreach()` (each system held
  outside the home region raises garrison need, 1 + 0.08 n^2). Outposts open
  at `colonies.OPEN_GARRISON` 0.6 of cap. Mission help also lands as war
  stores at the poster's worst-supplied front (`influence.HELP_STOCK` 0.1 of
  a full stockpile, `sruns.help()`). Result: alone, Concord 39% / Vharr 18% /
  Clans 10% on average, every faction keeps its home region; a Vharr
  loyalist lifts the Vharr to about 41% with 55 border changes, never a
  majority. The Clans are boxed in by Central Free Port and the home cluster,
  so they never grow or shrink. CI test timeout raised to 900 s (the soak
  takes about 95 s). Open for Angus: the Narrows alone is about 18% of the
  galaxy's value, so whoever wins it leads, and a dedicated player decides who.
- 10.1/10.2 notes: `galaxy/news.gd` (`g.news`, store `S.news`). The
  systems that make things happen call `news.report(kind, text, sis, opts)`
  when they happen: `conflicts._log` (every blockade, raid, siege and
  liberation line), `diplomacy._log` (relation changes and embargoes, now
  also offline), `colonies._flog`, `galaxy_sim` battle flips and law
  handovers, `influence.on_flip`, `finds.reveal` and a first visit in
  `galaxy.arrive`; `news.scan()` (from `strategy()`, every `SCAN_T`) turns
  real shortages (a buyer under `SHORT_AT` of target with a `market.cause()`)
  into market news, once per station and good per `SHORT_COOL`. Clock is
  `conflicts.now()`. A report reaches you `BASE` + `PER_JUMP` x jumps from
  where you were when it happened (`FAR_JUMPS` if no route; x`RUMOUR` for
  unconfirmed outlets); your own doings arrive at once. The outlet follows
  the place's authority (`OUTLETS`: Concord Newsnet, Banner Wire, Swarm
  intercepts...; Swarm, syndicate and lawless talk is unconfirmed). A report
  stays hidden while any system it names is unknown (`visible()`), so the
  news never reveals the map. Reports marked `hist` (wars and treaties,
  changes of hands, colony outposts and settlements, blockades shut, sieges
  stopping works, your discoveries and flips) also go into the history; past
  `HIST_MAX` the oldest `FOLD` fold into an era line that counts by kind.
  Shown on Home > News (feed, unread marks, history) and three headlines on
  Home > Overview.
