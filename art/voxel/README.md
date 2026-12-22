# Beltbreaker voxel art pipeline

Models are built procedurally in Python (`pipeline/`), at 1.5 world units per
voxel, and exported by `voxlib.Model.export()` to:

- `godot/assets/voxel/<name>.png` + `.json`: top-down data map the game draws
  with `godot/shaders/voxel.gdshader` (R height, G material, B AO, A solid) and
  its manifest (anchors, animated parts).
- `art/voxel/source/<name>.vox` (MagicaVoxel, editable) and `<name>.blend`.
- `art/voxel/previews/<name>.png`: Blender 3/4 and top-down beauty render.

Asteroids (`asteroids.py`) also export full 3D volumes (`vx_rock_0k_vol.png`,
Z slices side by side) that `godot/src/art/voxel_world.gd` carves voxel by voxel as
rocks are mined. They are built without Blender now: their `.blend` files and
single previews show the older, coarser rocks.

| Script | Builds |
|---|---|
| `ships.py` | starter ship `vx_ship_prospector`, drones (miner, collector, robot + arm) |
| `refinery.py` | `vx_refinery` + drum, crane, conveyor frames, fan |
| `asteroids.py` | 10 asteroid variants with interior veins, crystals and ore cores, shaped with `kit_rocks.py`; then run `godot/tools/bake_volumes.gd` |
| `ores.py` | loose ore `vx_ore_*`: five crystal shapes in three sizes, tinted per ore in game |
| `gates.py` | jump gate portals: `vx_gate_frame` (plated torus, emitter nodes, fins, docking pylons) and the spinning coil ring `vx_gate_ring`, put at scale 2 by `galaxy/gates.gd` round its event horizon |
| `laser_heads.py` | mining laser heads `vx_lhead_*` (one per weapon style), drawn on the hull's mining hardpoints |
| `fine_hulls.py` + `fine_small.py` + `fine_fighters.py` + `fine_medium.py` + `fine_large.py` + `fine_capital.py` + `fine_kit.py` + `fine_wear.py` | player hulls in the fine style (manifest `"fine"`: about twice the voxels at the same size), listed in `fine_hulls.MODELS`. Coordinates are old hull units, so anchors and decks carry over. No `lived_in` pass: plates, trims and placed marks only |
| `fine_fleets.py` + `fine_vharr.py` + `fine_rust.py` + `fine_concord.py` + `fine_war.py` | Faction warships in the fine style: Vharr, Rust Clan, Concord, your own faction. `fine_fleets.MODELS` lists them, `WEAR` how worn each faction looks. After changing a flagship (`*_capital`, `vx_war_dreadnought`) run `wreckage.py ships` for its broken pieces. Outposts, shipyards and wrecks stay in the older faction scripts |
| `ship_guns.py` | fixed ship guns `vx_fit_gun_<type>_<size>` (laser, cannon, scatter, rail, distort), the railgun's charge frames `_c1..3`, and the same guns for the shop (`vx_sh_sgun_*`) |
| `hull_fittings.py` | hull fittings `vx_fit_*` (turrets by size, radiator wings and sensor masts by tier) and, with `--mounts`, each hull's `fit_*` mount points; rerun `--mounts [names]` after rebuilding a hull |
| `props.py` | v0.224 small everyday props in fine voxels (`"fine": 0.5`): the clutter kit `vx_int_clut_*`, crates and cargo boxes, terminals and consoles, lockers, racks, vending, arcade, seats, tables, plants, cover, loot crates. Check with `godot/tools/prop_sheet.gd` |
| `flora.py`, `fauna.py` | plants of every biome (`vx_fl_*`: trees, undergrowth, ground cover, city planting; wind poses `_w0`/`_w1`) and animals (`vx_an_*`, facing +x: standing, `_e` head down, `_w0`..`_w3` walking or flapping, `_d`/`_d2` dead on either side) |
| `nature.py`, `street.py`, `terrain.py`, `city_depth.py`, `showroom.py`, `shops.py`, `shipworks.py` | plants and rocks, city street props, landing-zone buildings, city depth and shop fittings, in fine voxels on the shared helpers of `finer.py`. Plants have wind poses (`_w0`, `_w1`) and some props frames (`_f1`...), played by `godot/src/art/lively.gd` |
| `clutter.py` | helpers for coarse dressing used by `city.py` and `depth.py` |
| `kit_rough.py` | v0.29 rough finish shared by the interior scripts: chips, bumps, tone dapple, lifted plates, floor tile variants (`_v2`...) picked per tile by `godot/src/art/vx_vary.gd` |
| `homestead.py` | v0.83 planet outpost modules `vx_hs_*`: claim terminal, ore drill, silo, ground refinery, geothermal tap, life support, vehicle garage, turret, comms uplink |
| `foot_combat.py` | the frag grenade `vx_foot_grenade` |
| `enemies.py` | on-foot enemies: every crew's troopers, heavies, snipers and bosses, riot shields `vx_foot_shield_*`, combat drone, sentry turret and bunker gun |
| `lived_in.py` | lived-in pass run on every `vx_ship_*` hull before export: panel patchwork, chipped paint, soot, grime streaks and small fittings (hatches, vents, caps, antennas, stencils), tuned per maker |

Review in the game shader:
`godot --path godot -s res://tools/voxel_sheet.gd -- out.png name1,name2 1.0,2.5`
(re-import first after new PNGs: `godot --headless --path godot --editor --import --quit`).
Ship close-ups with the hangar camera, engines running and idling:
`godot --path godot -s res://tools/ship_closeup.gd -- out.png vx_ship_cutter 3 -90,-130`.
Screenshots of the running game: `-- --demo --hull 0 --fire --shot out.png --shot-zooms 0.85,2`.
