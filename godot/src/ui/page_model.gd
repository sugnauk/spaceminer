extends RefCounted
## What the things on the Wristlink's card pages look like, as 3D models: an
## upgrade, a good, a building, a room of your base, an organisation. A page
## asks for one and hands it to page_kit.card():
##
##   Page.card(ui, w, {"title": ...}.merged(Models.of("goods", key)))
##
##   of(what, key)    {model, spec} from a table below; unknown keys show the
##                    table's "" row. A row of several takes the nth
##   res(g, i)        a resource: the ore itself, or what plants make of it
##   unit(g, k), struct(key), ship(name), upgrade(key), blueprint(g, b)
##
## Something new needs a row here (test_page_models fails without one).

const Job := preload("res://src/ui/job_model.gd")
const Ware := preload("res://src/ui/ware_model.gd")
const Items := preload("res://src/stations/shop_items.gd")

const THING := Job.THING
const SHIP := Job.SHIP

const TABLES := {
	# commodities (content.json COMMODITIES)
	"goods": {"": "vx_int_crate_2x2", "water": "vx_junk_tank", "bulkore": "vx_int_ore_2x2", "volatiles": "vx_int_clut_canisters", "biomass": "vx_bh_herbs", "food": "vx_int_food_greens",
		"coolant": "vx_rn_tank", "alloys": "vx_rn_ingots", "plating": "vx_junk_plate_a", "parts": "vx_find_parts", "meds": "vx_find_meds", "textiles": "vx_sh_clothes_rail", "cores": "vx_find_core"},
	# what plants make out of ore, by name
	"made": {"": "vx_rn_ingots", "Refined iron": "vx_rn_ingots", "Copper wire": "vx_int_clut_cables", "Silicon wafer": "vx_junk_panel", "Electronics": "vx_find_chip", "Machinery": "vx_bh_gears",
		"Fuel cells": "vx_find_cell", "Superconductor": "vx_find_cell", "Advanced components": "vx_find_parts", "Quantum core": "vx_find_core", "Hull plating": "vx_junk_plate_a",
		"Drone parts": "vx_find_parts", "Coolant": "vx_rn_tank", "Exotic alloy": "vx_rn_ingots"},
	# megastructures
	"mega": {"": "vx_mega_ring_seg", "orbital_shipyard": "vx_struct_shipyard", "refinery_complex": "vx_refinery", "logistics_gate": "vx_gate_ring", "industrial_ring": "vx_mega_ring_seg"},
	# factory blueprints and retrofits
	"plan": {"": "vx_struct_factory", "refining": "vx_refinery", "steel": "vx_rn_ingots", "electronics": "vx_find_chip", "advanced_mfg": "vx_struct_factory", "quantum_fab": "vx_find_core", "xeno": "vx_sf_relic",
		"thermal_lance": "vx_sh_part_laser", "he3": "vx_sh_part_reactor", "zero_point": "vx_sh_part_reactor", "dark_drive": "vx_sh_part_engine", "singularity": "vx_sf_relic_core",
		"capacitors": "vx_sh_part_fleetPower", "thermal_reg": "vx_sh_part_cooling", "fracture": "vx_sh_part_cutter", "swarm_coord": "vx_sh_part_droneTech", "logistics1": "vx_int_loader_bot",
		"carrier": "vx_unit_carrier", "bulk": "vx_sh_part_cargo", "graviton": "vx_sh_part_tractor", "seed_swarm": "vx_sh_part_droneTech", "resonance": "vx_sh_part_range", "chrono": "vx_boost_spawnglass"},
	# your own stations, by speciality
	"colony": {"": "vx_station", "mining": "vx_lm_rockhold", "manufacturing": "vx_lm_forge", "commercial": "vx_lm_bazaar", "research": "vx_lm_megadish", "fortress": "vx_lm_bastion",
		"logistics": "vx_lm_logihub", "balanced": "vx_lm_habring", "freeport": "vx_station"},
	# outpost modules (planets/outposts.gd)
	"outpost": {"": "vx_struct_outpost", "terminal": "vx_hs_terminal", "pad_m": "vx_dec_pad", "pad_l": "vx_dec_pad", "drill": "vx_hs_drill", "silo": "vx_hs_silo", "refinery": "vx_hs_refinery",
		"lab": "vx_hs_lab", "solar": "vx_rf_solar", "geo": "vx_hs_geo", "hab": "vx_dec_hab", "lifesup": "vx_hs_lifesup", "garage": "vx_hs_garage", "turret": "vx_hs_turret", "uplink": "vx_hs_uplink"},
	# rooms of your base (careers/home.gd)
	"room": {"": "vx_int_crates", "core": "vx_at_holo_table", "corridor": "vx_int_bulkhead", "hangar": "vx_int_service_bay", "ore": "vx_refinery_drum", "storage": "vx_int_rack", "armoury": "vx_sh_gunrack",
		"workshop": "vx_at_workbench", "paint": "vx_at_paint_rack", "cargo": "vx_int_loader_bot", "obs": "vx_at_telescope", "trophy": "vx_decor_trophy", "museum": "vx_gb_trophy_kraken", "ops": "vx_int_mission_board",
		"range": "vx_int_cover_barricade", "hire": "vx_int_crew_seat", "hydro": "vx_decor_hydro", "quarters": "vx_at_bed", "common": "vx_at_hearth", "reactor": "vx_dw_reactor", "lifesup": "vx_hs_lifesup",
		"galley": "vx_int_galley", "medbay": "vx_int_med_bed", "lounge": "vx_at_sofa_n", "power": "vx_struct_power"},
	# organisations, by kind
	"org": {"": "vx_find_tags", "customs": "vx_police_exciseman", "authority": "vx_police_magistrate", "corporation": "vx_unit_crusher", "institute": "vx_struct_lab", "guild": "vx_unit_freighter",
		"settlement": "vx_st_home_0", "charter": "vx_station", "toll_line": "vx_sf_buoy",
		"prospectors": "vx_unit_excavator", "wreckwrights": "vx_ship_limpet", "frontier": "vx_st_home_1", "cinder_hand": "vx_boost_burnrush", "shears": "vx_pirate_grapnel", "evening_set": "vx_ld_piano", "syndicate": "vx_int_black_2x2"},
	# foreign technology
	"tech": {"": "vx_find_parts", "vharr_lance": "vx_vharr_shrike", "vharr_regen": "vx_vharr_mantle", "vharr_spawn": "vx_vharr_outpost", "vharr_swarm": "vx_vharr_sliver", "rust_scrap": "vx_junk_plate_b",
		"rust_salvage": "vx_sh_part_tractor", "rust_jury": "vx_sh_sgun_cannon", "rust_mercs": "vx_rust_raider", "concord_shield": "vx_war_pylon_concord", "concord_focus": "vx_sh_sgun_laser",
		"concord_harmonic": "vx_sh_part_range", "concord_relic": "vx_sf_relic_spire"},
	# achievements, by category
	"feat": {"": "vx_decor_trophy", "Combat": ["vx_war_fighter", "vx_vharr_fighter", "vx_pirate_grapnel"], "Bounties & law": ["vx_police_outrider", "vx_find_tags", "vx_police_bailiff"],
		"Mining": ["vx_unit_excavator", "vx_sf_deposit", "vx_unit_crusher", "vx_sf_vein"], "Trade & hauling": ["vx_unit_hauler", "vx_int_crate_2x2", "vx_find_cr", "vx_unit_freighter"],
		"Salvage & exploration": ["vx_junk_sat_eye", "vx_ship_limpet", "vx_junk_sat_probe", "vx_dw_recorder"], "Underworld": ["vx_int_black_2x2", "vx_find_codes", "vx_rf_safe"],
		"Crew & rescue": ["vx_sf_pod_on", "vx_bot_tink", "vx_find_meds"], "Crafting & home": ["vx_at_workbench", "vx_decor_ship_model", "vx_at_kitchen", "vx_at_hearth"],
		"Reputation": ["vx_find_tags", "vx_decor_trophy"],
		"Bosses & giants": ["vx_mu_bone_skull", "vx_dp_worm_head"], "Games & nights out": ["vx_ar_swarm", "vx_cup_orbit"], "Travel": ["vx_gate_ring", "vx_sf_buoy", "vx_station"], "Ships": ["vx_ship_tern", "vx_ship_worldbreaker", "vx_ship_nocturne"]},
	# your record, by the system that keeps it (ui_career.gd RECORDS)
	"record": {"": "vx_find_tags", "base": "vx_base_yard", "home": "vx_at_hearth", "plots": "vx_unit_excavator", "salvage": "vx_ship_limpet", "explore": "vx_junk_sat_probe",
		"merc": "vx_war_gunship", "outlaws": "vx_pirate_grapnel", "gevents": "vx_war_battleship", "wranks": "vx_find_tags", "finale": "vx_vharr_capital", "roles": "vx_sf_pod_on",
		"crafting": "vx_at_workbench", "travel_events": "vx_sf_buoy", "flagship": "vx_war_dreadnought", "auctions": "vx_au_paddle_hot"},
	# other cards: hired help, money, storage
	"misc": {"": "vx_int_crew_seat", "wing": "vx_war_interceptor", "hauler": "vx_unit_hauler", "rental": "vx_ship_tern", "freighter": "vx_unit_freighter", "power": "vx_struct_power", "storage": "vx_int_rack",
		"coin": "vx_find_cr", "port": "vx_struct_tradeport", "vharr": "vx_vharr_capital", "relic": "vx_sf_relic"},
}
const SHIPS := ["vx_ship_", "vx_unit_", "vx_merc_", "vx_war_", "vx_police_", "vx_pirate_", "vx_vharr_", "vx_rust_", "vx_concord_"]

static func of(what: String, key: String, n := 0) -> Dictionary:
	var t: Dictionary = TABLES[what]
	var m = t.get(key, t[""])
	return pic(str(m[n % m.size()] if m is Array else m))

## A model by name, standing the way its kind stands.
static func pic(m: String) -> Dictionary:
	if Ware.FLAT.any(func(p): return m.begins_with(p)) or m.begins_with("vx_int_gun_"):
		return {"model": m, "spec": Ware.GUN.duplicate()}
	return {"model": m, "spec": (SHIP if SHIPS.any(func(p): return m.begins_with(p)) else THING).duplicate()}

static func res(g, i: int) -> Dictionary:
	var r: Dictionary = g.db.res(i)
	if str(r.cat) in ["refined", "component"]:
		return of("made", str(r.name))
	var d := Job.ware(g, i)
	d.erase("extra")
	return d

static func unit(g, k: int) -> Dictionary:
	var key := str(g.db.unit(k).key)
	return pic(str(Job.World.UNIT_SPRITES.get(key, "vx_unit_" + key)))

static func struct(key: String) -> Dictionary:
	return pic(str(Job.World.STRUCT_SPRITES.get(key, "vx_struct_" + key)))

static func upgrade(key: String) -> Dictionary:
	return pic(Items.part_model(key))

## Something the crafting bench makes; armour as the piece itself.
static func blueprint(g, b: Dictionary) -> Dictionary:
	var suit: Dictionary = g.crafting.suit_of(b)
	if not suit.is_empty():
		var s: String = suit.keys()[0]
		return {"model": "%s:%s" % [s, str(suit[s])], "spec": Ware.WORN.duplicate()}
	return pic(g.crafting.model(b))

## A room of your base, by its key (hangar_s and the like share one).
static func room(key: String) -> Dictionary:
	return of("room", key if TABLES.room.has(key) else key.get_slice("_", 0))

static func org(key: String, kind: String) -> Dictionary:
	return of("org", key if TABLES.org.has(key) else kind)

## A goal (goals.gd goal_def() keys: gear:<craft>, colony:<planet>, ship:<class>:<planet> ...).
static func goal(g, key: String) -> Dictionary:
	var p := key.split(":")
	match p[0]:
		"gear":
			var c: Dictionary = g.goals.craft_by_key(p[1])
			return upgrade(str(Items.SLOT_PART.get(str(c.eq[0]) if c.has("eq") else "", "cargo")))
		"colony": return of("colony", "balanced")
		"hub": return of("colony", "fortress")
		"ship": return pic(str(Job.FStyle.SHIPS.you.get(p[1], "vx_war_fighter")))
		"craft": return res(g, int(p[1]))
		"contract":
			for m in g.goals.goal_def(key).get("mats", {}):
				return res(g, int(m))
	return of("goods", "")

## A system's station: the one special it sells.
static func station(key: String) -> Dictionary:
	var m := "vx_keep_" + key
	return pic(m if FileAccess.file_exists("res://assets/voxel/%s.json" % m) else "vx_station")

## What the advisor thinks you should buy (exchange_dock.gd advice()).
static func advice(g, a: Dictionary) -> Dictionary:
	var k: Array = a.get("of", ["", ""])
	match str(k[0]):
		"up": return upgrade(str(k[1]))
		"tool": return upgrade("laser")
		"hull": return pic("vx_ship_" + str(g.db.hull(int(k[1])).key))
		"struct": return struct(str(k[1]))
		"plan": return of("plan", str(k[1]))
	return unit(g, 0)
