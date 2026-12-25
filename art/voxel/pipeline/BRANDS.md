# Ship brands and the v0.24 hull rework

Approved by Angus (the project owner). All names are our own; never use Star Citizen names or logos.

## Brands

| Brand | Speciality | Visual language | Palette (voxlib materials) |
|---|---|---|---|
| **Optimus Heavy Industries** | Mining | Chunky, industrial, hard-core. Thick armour slabs, exposed hydraulics and pistons, big cutting heads and drill mandibles, hazard chevrons, bolted plates, ore hoppers. | `opt_yellow`/`opt_yellow2` main panels, `opt_iron`/`opt_iron2` structure, `hazard`/`hazard_k` chevrons, `dark`, `pipe`, `laser` tips, amber `window` |
| **WarTech Arms** | Combat | Military. Sharp angular wedges, layered armour plates, visible gun hardpoints and turrets, low aggressive profile, panel lines, kill-stripe. | `war_gun`/`war_gun2` hull, `war_red`/`war_red2` stripes, `gunmetal2`, `dark`, `engine` |
| **Helix Dynamics** | Exploration, scouting, medical | Sleek, curved, clean. Gloss white with cyan trim, big canopies, sensor fins and dishes, slim nacelles. | `helix_white`/`helix_white2`, `helix_cyan`, `helix_glow` accents, `glass`, `engine` |
| **Atlas Haulage** | Cargo, transport | Boxy, modular, practical. Container racks and cargo pods, big cargo doors, gantries, utility lights. | `atlas_green`/`atlas_green2`, `atlas_cream`/`atlas_cream2`, `steel`, `lamp_amber`, `hazard` on doors |
| **Corvane Systems** | Drone carriers, fleet command | Layered armour plates, stately, launch bays and drone cradles on the flanks, command bridge, gold trim. | `corv_navy`/`corv_navy2`, `corv_gold`/`corv_gold2`, `white2`, `teal_glow` bay lights |
| **Umbra Works** | Stealth (alien-derived) | Low-key and sleek. Faceted, flat, matte black, thin glowing violet seams, no clutter, hidden engines, small holds. | `umbra_black`/`umbra_black2`, `umbra_violet`, `umbra_seam` (thin lines only) |
| **Tidewright Yards** | Salvage, heavy freight | A tug yard's ships: round pilothouses, ribs and claws worn on the outside, winches, fenders, drums. Never boxy. | `teal2`/`teal` plate, `gunmetal2` structure, `copper` bands, `ochre` arms, `lamp_amber` |
| **Halcyon Coachworks** | Luxury long range | Long tapering liner hulls, crescent wings, domes and rows of lit windows, brass trim. | `red2`, `ivory`, `brass`, `glass`, `window` |

Collab ships mix both brands' language: the lead brand sets the silhouette, the partner adds its signature parts and colours.

`orange`/`orange2` are the player's **repaint slot** (the game tints them): use them only for one or two small accent panels or stripes per ship, never as the main colour.

## Lineup, sizes and scale

Models face +x (nose right), port = +y. Ships are built at a per-class voxel size so big ships stay within texture limits; the game draws them at the scale below.

| Class | Metres per voxel (game draw scale) | Ships: key, real length → target voxel length (sx) |
|---|---|---|
| Small | 0.18 m (1.0) | sparrow 12 m → 66, hound 14 m → 78, prospector 15 m → 84, kestrel 16 m → 90, pilgrim 17 m → 94, cutter 18 m → 100, mule 20 m → 110 |
| M | 0.27 m (1.5) | seeker 26 m → 96, ghostrunner 26 m → 96, nomad 28 m → 104, lifeline 28 m → 104, wraith 30 m → 110, halberd 30 m → 110, eclipse 32 m → 118, scrapjaw 32 m → 118, packhorse 34 m → 126, lodestar 38 m → 140 |
| L | 0.45 m (2.5) | harrow 45 m → 100, forge 48 m → 106, tender 55 m → 122, dreadminer 62 m → 138, paragon 65 m → 144 |
| XL | 0.72 m (4.0) | bastion 85 m → 118, monarch 100 m → 139, leviathan 110 m → 153 |
| External dock | 1.08 m (6.0) | worldbreaker 160 m → 148 |

Pilot scale: a 1.8 m pilot is 10 voxels tall on a small ship, 7 on M, 4 on L, 2–3 on XL. Size canopies, hatches and ramps to that (a cockpit canopy about 2.5–3 m wide). Width is usually 0.4–0.7 × length; keep height (sz) ≤ 44.

**Hard limit:** `sx * (sz + 1) <= 16384` (texture width). Check it.

Hull ownership and brands:

- **Optimus:** prospector (entry all-rounder), cutter (small miner), forge (L heat miner), dreadminer (L capital miner), worldbreaker (external formation breaker); collabs bastion (Optimus × WarTech, XL mining fortress with real guns) and scrapjaw (Optimus × Atlas, M salvager with claws and a stripping beam).
- **WarTech:** kestrel (small fighter), hound (small bounty hunter: fast, tracking dish, light guns), halberd (M gunship, one optional turret seat); collabs harrow (WarTech × Corvane, L dropship with a rear deploy ramp and crew benches) and paragon (WarTech × Corvane, L flagship).
- **WarTech, wider range** (`fine_wartech.py`, each with parts that work): tusker, stiletto, partisan (small), broadsword, cataphract (M), warhammer, bombard, poleaxe, culverin (L). Big ships in a new range are built round one moving centrepiece that fits the job, a different one each. Cut like stones (`fine_cut.py`), beside Umbra's: buckler (S), mace (M, four guns), claymore (XL battleship). With wings that open in a fight (`fine_wings.py`): katar (S, they slide apart on rails), glaive (S, two blades a side scissor on one pivot).
- **Helix, wider range** (`fine_helix.py`, one moving part with a job each): petrel (S, swing wings), tern (S warship, split-prong lance), kingfisher (M rescue, stretcher pod from a side bay), heron (M, four-petal dish), albatross (L, wheel of cabins), condor (L, telescope that follows the target).
- **Optimus, wider range** (`fine_optimus.py`): badger (S, ring of six lasers), quarryman (M, a laser in each swinging arm), mattock (M war miner, sliding laser lance), cauldron (L, crucible that aims its laser) mine with a laser that is part of the hull (`mouth`); dragline (L, bucket wheel) and derrick (XL, claws and core drill) dig.
- **Corvane, wider range** (`fine_corvane.py`): halyard (S, drone catapult), castellan (M, turning gun ring), consul (M, tail of gold vanes), chamberlain (M, two repair arms), seneschal (L, drone revolver), palatine (L, gun halo). A dagger of stacked decks round one long gun (`fine_classics.py`): margrave (XL dreadnought).
- **Helix:** sparrow (small scout), seeker (M long-range scanner), nomad (M explorer), lifeline (M medical/rescue with a med bay and rescue lights); collab eclipse (Helix × Umbra, M stealth explorer).
- **Atlas:** mule (small cargo), packhorse (M bulk hauler, most cargo per credit), lodestar (M ore-scooping collector with a big tractor ring, smaller hold), leviathan (XL transport).
- **Corvane:** pilgrim (small two-seat drone tender), tender (L fleet command, drone cradles), monarch (XL carrier).
- **Umbra:** wraith (M stealth miner), ghostrunner (M smuggler, hidden hold, quiet engines). Bombers and spy planes (`fine_umbra.py`), after the shapes of real stealth aircraft, never their names or marks: starling, flint (S), blackcap, hawkmoth, duskwing, strix (M), nocturne, cormorant (L). Cut like stones (`fine_cut.py`): merlin (S duellist), goshawk (M, folding turret), gyrfalcon (XL battleship). Smooth faces and one sharp outline: no rows of fins, no deep gun cut-outs.
- **Tidewright** (`fine_yards.py`): barnacle (small salvager), stevedore (L hauler, six drums in the ribs' claws). `fine_classics.py`: turbot (M smuggler, a flat round hull with two stubby wedge prongs, the cockpit out on its side).
- **Halcyon** (`fine_yards.py`): sojourn (L explorer with a med bay).
- **Atlas, wider range** (`fine_atlas.py`, one moving part with a job each): drover (S, turning drum of canisters), bullock (M tug, cable reel), percheron (M warship, missiles under sliding cargo lids), dray (L, crane that rolls along the deck), teamster (L, two wagons that swing behind), clydesdale (XL, four pairs of arms round its tanks).
- **Tidewright, wider range** (`fine_tidewright.py`): limpet (S, ring of cutters), cuttle (S, rippling fins), trawler (M, two magnet booms), floe (M warship, harpoon gun down the hull that kicks back), dredger (L, crane and claw), capstan (L, winch in a horseshoe hull).
- **Umbra x WarTech** (`fine_wings.py`): scythe (M, black raider with bone edges and two lit eyes over a beak).
- **Halcyon, racer** (`fine_wings.py`): sirocco (S, one crescent of a wing round a slim hull).
- **Halcyon, wider range** (`fine_halcyon.py`): mistral (S, wing fans that open on boost), aurelia (M, glass bell with trailing ribbons). Angus picked these two; smooth discs covered in brass lines were too much orange.
- **Earned, never sold** (`fine_yards.py`, from the crew ships in `fine_crews.py`): outrider (System Security), gaff (Unregistered).

Every ship is fully flyable solo. Each one must read as unique at a glance: different silhouette, colours and signature parts. Mining ships look industrial; combat ships look military; stealth ships are low-key with small holds.

## Fine style (from the Kestrel, Nomad and Dreadminer)

New and redone hulls use `fine_kit.Hull` in `fine_hulls.py`: about twice the voxels at the same size, big calm plates with a bold trim, dark structure between them, one emblem or stripe, a clear outline from above, and no random speckle. Keep the footprint and let the hull cover the deck inside it (`tools/hangar_shot.gd -- out.png far|near <hull>`). The atlas limit is `(sx + 4) * (sz + 1) <= 16384` fine voxels, checked on export.

Ships must feel real and used (Angus, 2026-12-22): clean shapes first, then years of work on top. Give every hull an entry in `USED` (`fine_hulls.py`): `fine_wear.busy()` adds pipes, hatches, machinery and patches, `fine_wear.wear()` adds seams, dirt, chips, rust and soot. No random speckle by hand.

## Crews (police, pirates, hunters)

Built by `fine_crews.py`, approved by Angus. Police: white, blue and navy, a
chequer band, red and blue beacons. Pirates: black and rust, war red and bone,
orange engines, only a small painted emblem. Hunters: gunmetal and bronze with
amber light. Strong shapes that could be real ships (jaws, blades, booms),
never a literal skull or monster.

## Model requirements

- Output names are `vx_ship_<key>`, exported with `m.export(name, blend=not fast, preview=not fast)` as in `hulls_t13.py`.
- Anchors (see the `hulls.py` docstring):
  - `muzzle`: one per weapon or tool hardpoint. Small 1–2, M 2–3, L 3–4, XL 4–6 including turrets.
  - `engine`: one per thruster bell, on the rear face.
  - `lights`: red port, green starboard, white tail.
  - `tractor`: under the belly.
  - `cargo`: 6 points.
  - New: `seat` (the pilot seat, in the cockpit) and `door` (boarding hatch or ramp foot).
- Plenty of detail, as in the best existing hulls (`hulls_t13.py`, `hulls_t45.py`, `kit_hulls*.py`): panel seams, greebles, vents, lamps, windows, layered plating. Do not make plain boxes.
- Review renders: `python3 art/voxel/pipeline/preview_quick.py vx_ship_<key> --m <metres per voxel>` writes `art/voxel/previews/quick/vx_ship_<key>.png`. Look at it and iterate until the ship looks great.

## Engines and wear (v0.28)

- Every `kit_hulls.bell` is a real nozzle: petalled lip, a bore 1-3 voxels deep (soot at the mouth, glowing rim inside), layered glow at the bottom (`engine_halo`, `engine_ring`, `engine`, `engine_hot`), a centre plug on big bells and a stator cross on mid-size ones, cooling ribs and `heat_blue` / `heat_gold` metal ahead of the lip.
- The engine glows (`engine`, `engine_rim`, `engine_hot`, `engine_ring`, `engine_halo`) idle when a ship is drawn with `voxel.gd` `ENGINES_IDLE` (parked): a breathing blue pilot light and an ember ring. Keep `engine_dim` for windows and trims that should stay lit.
- `lived_in.finish(m, name)` runs on every hull before export (see its docstring). Brand wear: Optimus heavy, Atlas dirty, WarTech tidy, Helix spotless, Corvane polished, Umbra none.
