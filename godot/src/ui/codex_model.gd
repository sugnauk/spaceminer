extends RefCounted
## What a Codex entry looks like, as a 3D model over the projector of its page
## (win_codex.gd): the ship, the creature, the station's own special, the
## person. Entries go by what their key starts with (codex.gd lists them), so a
## new ship, station or Vharr soldier shows up by itself; anything else needs
## a row in ROWS. test_codex_models fails on an entry with nothing to show.
##
##   of(g, key)   {model, spec, extra}, as in job_model.gd; {world: type} for a
##                kind of planet, which is a globe and not a model

const Job := preload("res://src/ui/job_model.gd")
const FStyle := preload("res://src/factions/faction_style.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")

const Giants := preload("res://src/planets/giants/giants.gd")

const THING := Job.THING
const SHIP := Job.SHIP
const BEAST := Job.BEAST

const ROWS := {
	"fac_gov": ["vx_unit_crusher", SHIP], "fac_corp": ["vx_refinery", THING], "fac_sci": ["vx_struct_lab", THING], "fac_guild": ["vx_unit_freighter", SHIP],
	"fac_concord": ["vx_concord_capital", SHIP], "fac_rust": ["vx_rust_capital", SHIP], "fac_vharr": ["vx_vharr_capital", SHIP], "fac_police": ["vx_police_magistrate", SHIP],
	"maker_optimus": ["vx_ship_worldbreaker", SHIP], "maker_wartech": ["vx_ship_culverin", SHIP], "maker_helix": ["vx_ship_albatross", SHIP], "maker_atlas": ["vx_ship_leviathan", SHIP],
	"maker_corvane": ["vx_ship_palatine", SHIP], "maker_umbra": ["vx_ship_nocturne", SHIP], "maker_tidewright": ["vx_ship_capstan", SHIP], "maker_halcyon": ["vx_ship_aurelia", SHIP],
	"sys_deep": ["vx_gate_ring", THING],
	"site_fermata": ["vx_fm_lamp_on", THING],
	"site_relay": ["vx_struct_beacon", THING], "site_survey": ["vx_junk_sat_eye", THING], "site_depot": ["vx_struct_depot", THING], "site_derelict": ["vx_wreck_large", SHIP],
	"site_hideout": ["vx_sf_hideout", THING], "site_research": ["vx_struct_lab", THING], "site_fuel": ["vx_dec_tanks", THING], "site_nest": ["vx_vharr_outpost", THING],
	"site_checkpoint": ["vx_sf_buoy", THING],
	"place_satellite": ["vx_junk_sat_comms", THING], "place_debris": ["vx_junk_truss", THING], "place_exchange": ["vx_station", THING], "place_sales_hall": ["vx_struct_shipyard", THING],
	"place_gravelock": ["vx_lm_rockhold", THING], "place_deadweight": ["vx_dw_scale", THING], "place_larder": ["vx_vl_cell", THING], "place_home": ["vx_base_yard", THING], "place_derelict_inside": ["vx_dw_reactor", THING],
	"thr_storm": ["vx_sf_meteor_0", THING], "thr_reactor": ["vx_dw_reactor_off", THING], "thr_turret": ["vx_st_turret_head", THING],
	"thr_hunters": ["vx_ship_hound", SHIP], "thr_police": ["vx_police_outrider", SHIP], "thr_vharr_drone": ["vx_vharr_fighter", SHIP], "thr_vharr_heavy": ["vx_vharr_frigate", SHIP],
	"lore_charter": ["vx_lm_statue", THING], "lore_people": ["vx_bh_globe", THING], "lore_relics": ["vx_sf_relic", THING], "lore_lights": ["vx_lane_spire_concord", THING],
	"lore_probes": ["vx_junk_sat_probe", THING], "lore_spawnglass": ["vx_boost_spawnglass", THING], "lore_makers": ["vx_ship_paragon", SHIP], "lore_vats": ["vx_den_lab", THING],
	"lore_scent": ["vx_vh_officer", BEAST], "lore_workers": ["vx_vh_worker", BEAST], "lore_taken": ["vx_ship_arbour", SHIP],
	"lore_first_hands": ["vx_hands_helm", THING], "lore_glass_memory": ["vx_sf_relic_core", THING],
	"guide_records": ["vx_fc_terminal", THING], "guide_mining": ["vx_unit_excavator", SHIP], "guide_drive": ["vx_gate_ring", THING], "guide_ladder": ["vx_war_fighter", SHIP],
	"guide_law": ["vx_police_bailiff", SHIP], "guide_reputation": ["vx_find_tags", THING], "guide_war": ["vx_war_battleship", SHIP], "guide_trade": ["vx_unit_freighter", SHIP],
	"guide_smuggling": ["vx_ship_ghostrunner", SHIP], "guide_salvage": ["vx_ship_limpet", SHIP], "guide_explore": ["vx_ship_tern", SHIP], "guide_crafting": ["vx_at_workbench", THING],
	"guide_cooking": ["vx_at_kitchen", THING], "guide_base": ["vx_at_holo_table", THING], "guide_decor": ["vx_at_sofa_n", THING], "guide_companions": ["vx_unit_deeprobot", THING],
	"guide_travel": ["vx_pirate_grapnel", SHIP], "guide_insurance": ["vx_ship_lifeline", SHIP],
	"place_casino": ["vx_cas_reel_0", THING], "place_line_works": ["vx_struct_shipyard", THING], "place_line_trade": ["vx_struct_tradeport", THING], "place_line_gate": ["vx_gate_ring", THING],
	"place_arcade": ["vx_ar_swarm", THING], "place_song": ["vx_decor_trophy", THING], "place_bloom": ["vx_bh_herbs", THING], "place_cups": ["vx_cup_prow", THING],
	"lore_captains": ["vx_ship_tern", SHIP], "guide_pod": ["vx_sf_pod_on", THING], "guide_crew": ["vx_int_crew_seat", THING], "guide_needs": ["vx_int_galley", THING],
	"guide_roll": ["vx_int_cover_barricade", THING], "guide_street": ["vx_int_black_2x2", THING], "guide_broadside": ["vx_cup_orbit", THING], "guide_casino": ["vx_cas_dice", THING]}

## A model too big for one file, cut in slices from stern to bow
## (<name>_0, _1 ...): the middle one, with the rest standing by it.
static func pieces(name: String) -> Dictionary:
	var m := _about(name)
	var n := int(m.get("pieces", 1))
	var mid := n / 2
	var d := Job._ship("%s_%d" % [name, mid])
	var high := float(_about(d.model).get("depth", 0.0))
	d.spec.extra = []
	for k in range(n):
		if k != mid:
			var nm := "%s_%d" % [name, k]
			d.spec.extra.append({"model": nm, "p": Vector3((k - mid) * float(m.piece), 0.0, (float(_about(nm).get("depth", high)) - high) * 0.5 * Voxel.VOXEL * float(m.fine))})
	return d

## A ship drawn in lengths (its manifest's "cuts", voxel.gd put()): the middle
## one, with the rest where they belong.
static func lengths(name: String) -> Dictionary:
	var cuts: Array = _about(name).cuts
	var mid: Array = cuts[cuts.size() / 2]
	var d := Job._ship(mid[0])
	var high := _mid_z(mid)
	d.spec.extra = []
	for c in cuts:
		if c != mid:
			d.spec.extra.append({"model": c[0], "p": Vector3(float(c[1]) - float(mid[1]), float(mid[2]) - float(c[2]), _mid_z(c) - high)})
	return d

static func _mid_z(c: Array) -> float:
	var m := _about(c[0])
	return float(c[3]) + float(m.depth) * 0.5 * Voxel.VOXEL * float(m.fine)

## An animal of space, or the one that stands for its herd: three lengths
## (art/fish_body.gd) laid nose to tail, or one whole.
static func wild(who: String) -> Dictionary:
	var k: String = {"ice": "pike", "gas": "marlin", "hot": "gurnard", "veil": "jelly", "wreck": "lamper"}.get(who, who)
	var name := "vx_fish_" + k
	if k == "jelly":
		return {"model": name + "_0", "spec": BEAST.duplicate(), "extra": []}
	var d := Job._ship(name + "_1")
	var m := _about(name + "_1")
	d.spec.extra = []
	for i in [0, 2]:
		var o := _about("%s_%d" % [name, i])
		d.spec.extra.append({"model": "%s_%d" % [name, i], "p": Vector3((float(o.at[0]) - float(m.at[0])) * Voxel.VOXEL * float(m.fine), 0.0, (float(o.depth) - float(m.depth)) * 0.5 * Voxel.VOXEL * float(m.fine))})
	return d

static func _about(name: String) -> Dictionary:
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/" + name + ".json"))
	return j if j is Dictionary else {}

static func of(g, key: String) -> Dictionary:
	var tail := key.get_slice("_", 1) if key.count("_") == 1 else key.substr(key.find("_") + 1)
	match key.get_slice("_", 0):
		"ship":
			return Job._ship("vx_ship_" + tail)
		"world":
			return {"world": tail}
		"sys":
			if not ROWS.has(key):
				return Job._thing("vx_keep_" + tail)          # the piece only that station sells
		"den":
			return pieces("vx_den_" + tail)
	if key.begins_with("thr_giant_"):
		return Job._thing(Giants.TROPHY + key.trim_prefix("thr_giant_"))
	if key.begins_with("thr_deep_"):
		return Job._thing("vx_mu_deep_" + key.trim_prefix("thr_deep_"))
	if key.begins_with("thr_boss_"):
		return {"model": "", "spec": Job.BODY.merged({"you": true, "look": g.bosses.look(key.trim_prefix("thr_boss_"))}), "extra": []}
	if key == "fac_oruun":
		var who := Oruun.in_role("singer", "elder")
		return Job._figure("codex:oruun", func(v): Oruun.put(v, who, "idle", Vector2.ZERO, 0.0, 0.0, 0.0))
	if key == "fac_thessil":
		var kin := Thessil.in_role("grower", "grower")
		return Job._figure("codex:thessil", func(v): Oruun.put(v, kin, "idle", Vector2.ZERO, 0.0, 0.0, 0.0))
	if key.begins_with("thr_vh_"):
		return {"model": "vx_vh_" + tail.trim_prefix("vh_"), "spec": BEAST.duplicate(), "extra": []}
	if key.begins_with("thr_wild_"):
		return wild(tail.trim_prefix("wild_"))
	if key.begins_with("thr_foe_"):
		return Job._foe(tail.trim_prefix("foe_"))
	if key.begins_with("thr_rust_"):
		return Job._ship(FStyle.ship("rust", tail.trim_prefix("rust_")))
	if key.begins_with("thr_warlord_"):
		return Job._ship(FStyle.ship("rust", ["destroyer", "cruiser", "battleship", "carrier", "frigate"][int(key.trim_prefix("thr_warlord_")) % 5]))
	if key.begins_with("lore_box_"):
		return Job._thing("vx_dw_recorder")
	if key == "lore_sixth":
		return lengths("vx_sixth_ship")
	if ROWS.has(key):
		return {"model": ROWS[key][0], "spec": ROWS[key][1].duplicate(), "extra": []}
	return {}
