extends RefCounted
## Galaxy window: the strategic map and its side panel. Split out of ui.gd,
## which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")

var ui: UI
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func build_galaxy():
	ui.galaxy_ctrl = ui.Galaxy.new(g)     # first: it reads dev flags into gmap
	var bar := HBoxContainer.new()
	ui.body.add_child(bar)
	var cur_ov := str(ui.gmap.get("overlay", "territory"))
	for o in ui.Galaxy.OVERLAYS:
		var ok: String = o
		var b := ui.btn(ui.Galaxy.OVERLAY_NAMES[o], func(): ui.gmap.overlay = ok, false, "Map overlay: " + ui.Galaxy.OVERLAY_NAMES[o], 8)
		if o == cur_ov:
			b.add_theme_stylebox_override("normal", ui.theme_res.get_stylebox("pressed", "Button"))
			b.add_theme_color_override("font_color", ui.C_GOLD)
		bar.add_child(b)
	var h := HBoxContainer.new()
	ui.body.add_child(h)
	# size from the window itself: the scroll area may not be laid out yet
	var avail: Vector2 = ui.content_size() - Vector2(0, 40)
	ui.galaxy_ctrl.custom_minimum_size = Vector2(maxf(560.0, avail.x - 320.0), maxf(360.0, avail.y - 46.0))
	ui.galaxy_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ui.galaxy_ctrl)
	# the side panel scrolls on its own so a long panel never stretches the map
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(300, ui.galaxy_ctrl.custom_minimum_size.y)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(side_scroll)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 286
	side_scroll.add_child(side)
	ui.galaxy_ctrl.on_select = func(): ui.fill_galaxy_side(side)
	ui.fill_galaxy_side(side)



## Where a system sits and what it is: "Concord space  •  Starting region",
## "Eastern Gulf  •  Relic site". Seeded dev galaxies have no territory and
## keep the archetype label alone.
const TERRITORY_NAMES := {"concord": "Concord space", "rust": "Rustbanner space", "vharr": "Vharr space", "independent": "Independent space", "contested": "Contested space", "uncharted": "Uncharted space"}

func place_line(si: int) -> String:
	var s: Dictionary = g.db.systems[si]
	var kind: String = "Starting region" if str(s.archetype) == "home" else g.galaxy.archetype_label(si)
	var where := ""
	var reg := str(s.get("region", ""))
	if reg != "" and g.db.data.has("ATLAS") and str(s.get("territory", "")) == "uncharted":
		for r in g.db.data.ATLAS.regions:
			if str(r.key) == reg:
				where = str(r.name)
	if where == "":
		where = str(TERRITORY_NAMES.get(str(s.get("territory", "")), ""))
	return kind if where == "" else where + "  •  " + kind

func fill_galaxy_side(side: VBoxContainer):
	for c in side.get_children():
		c.queue_free()
	var si: int = ui.galaxy_ctrl.sys_sel
	var s: Dictionary = g.db.systems[si]
	var here: int = g.db.system_of(int(g.S.current))
	var kn: int = g.galaxy.known(si)
	if kn < 1:
		side.add_child(ui.lbl("UNCHARTED SYSTEM", 16, ui.C_DIM))
		side.add_child(ui.wrap_lbl("Only its star is visible. Open a neighbouring system to chart its lanes, owner and type.", 8, ui.C_DIM, 280))
		return
	side.add_child(ui.lbl(str(s.name).to_upper(), 16, Color(s.star)))
	side.add_child(ui.lbl(place_line(si), 8, ui.C_CYAN))
	side.add_child(ui.wrap_lbl(str(s.desc), 8, ui.C_DIM, 280))
	# region hazard (regions.gd, region_fx.gd): what it does and the counter,
	# shown before you jump in
	var rk: String = g.regions.key_of_system(si)
	if rk != "":
		side.add_child(ui.wrap_lbl("⚠ " + g.regions.warning(rk) + "\n" + "  ·  ".join(g.regions.effect_lines(g.regions.mods(rk))), 8, ui.C_ACC, 280))
		side.add_child(ui.wrap_lbl("Counter: " + g.regions.counter(rk), 8, ui.C_DIM, 280))
	var o: String = g.galaxy.owner(si)
	var otxt := "Owner: "
	if o == "player":
		otxt += "you"
	elif o == "":
		otxt += "unclaimed" if str(s.archetype) != "commercial" else "neutral free port"
	else:
		otxt += str(g.factions.def(o).name) + " (" + g.factions.tier(o) + ")"
	side.add_child(ui.lbl(otxt, 8, ui.galaxy_ctrl.owner_color(o)))
	if bool(s.protected) and not g.db.is_home(si):
		side.add_child(ui.lbl("Protected home region: it cannot fall", 8, ui.C_DIM))
	if bool(s.capital) and not g.db.is_home(si):
		side.add_child(ui.lbl("Faction capital", 8, ui.C_GOLD))
	var vals: Array = []
	for x in g.db.systems:
		vals.append(float(x.value))
	vals.sort()
	vals.reverse()
	var rank := vals.find(g.galaxy.value(si)) + 1
	side.add_child(ui.lbl("Strategic value %d  (#%d of %d)" % [int(g.galaxy.value(si)), rank, vals.size()], 8, ui.C_TEXT))
	var hp: int = g.galaxy.hops(here, si)
	side.add_child(ui.lbl("You are here" if si == here else ("%d jumps from here" % hp if hp >= 0 else "No known route"), 8, ui.C_ACC if si == here else ui.C_TEXT))
	if si != here:
		# route records (galaxy task 4.1): classes, tolls and closed routes
		var path: Array = g.galaxy.route(here, si, false)
		if path.size() >= 2:
			var pc: Dictionary = g.routes.path_cost(path)
			var kinds: Array = []
			for r in pc.legs:
				if not r.is_empty() and not kinds.has(g.routes.class_name_of(r)):
					kinds.append(g.routes.class_name_of(r))
			var rt := "Via " + ", ".join(kinds).to_lower()
			if float(pc.toll) > 0.0:
				rt += "  •  toll %s CR" % g.fmt(float(pc.toll))
			side.add_child(ui.lbl(rt, 8, ui.C_DIM))
		else:
			var direct: Dictionary = g.routes.between(here, si)
			if not direct.is_empty() and g.routes.known(direct) and g.routes.status(direct) != "open":
				side.add_child(ui.lbl(g.routes.status_text(direct), 8, ui.C_BAD))
	var band: Vector2i = g.universe.mission_band(si)
	side.add_child(ui.lbl("Missions: %s  •  %s" % [g.universe.band_text(si), g.universe.security_name(si)], 8, preload("res://src/careers/tiers.gd").col_of(band.y)))
	var gs: Dictionary = g.galaxy.state()
	var gar := float(gs.strength.get(str(si), 0.0))
	var th: float = g.gsim.threat(si)
	if gar > 0.5 or th > 0.5:
		side.add_child(ui.lbl("Garrison %d   •   threat %d" % [int(gar), int(th)], 8, ui.C_BAD if th > gar else ui.C_TEXT))
	if gs.contested.has(str(si)):
		var c: Dictionary = gs.contested[str(si)]
		side.add_child(ui.lbl("CONTESTED: %s attack %s (%d vs %d)" % [g.factions.def(str(c.att)).get("short", c.att), g.factions.def(str(c.get("def", ""))).get("short", "?"), int(c.s), int(gar)], 8, ui.C_BAD))
	if kn >= 2:
		var names: Array = []
		var best := 0
		for pi in g.galaxy.planets_of(si):
			for r in g.db.planets[pi].resources:
				var nm: String = g.db.res(int(r)).name
				if not names.has(nm):
					names.append(nm)
				best = maxi(best, g.db.rarity(int(r)))
		side.add_child(ui.lbl("%d planets  •  best find: %s" % [int(s.count), g.db.data.RARITY[best]], 8, g.db.rarity_color(best)))
		side.add_child(ui.wrap_lbl("Resources: " + ", ".join(names), 8, ui.C_DIM, 280))
	else:
		side.add_child(ui.lbl("%d planets, not surveyed" % int(s.count), 8, ui.C_DIM))
	_mission_side(side, si)
	# ---- orders
	side.add_child(ui.spacer(4))
	side.add_child(ui.lbl("ORDERS", 8, ui.C_DIM))
	if si != here:
		var jlock: String = g.galaxy.jump_lock(si)
		side.add_child(ui.btn("Jump here" if jlock == "" else "Jump here (" + jlock.to_lower() + ")", func():
			ui.close()
			g.galaxy.jump(si), jlock != "", jlock, 8))
	if si != here and g.galaxy.drive_jump(si):
		side.add_child(ui.wrap_lbl("Jump drive: straight there, no route (%d drive fuel, spools %d s)." % [
			int(ceil(g.universe.DRIVE_JUMP * g.routes.drive_fuel(here, si) * g.rfx.jump_fuel(here, si))), int(g.routes.spool_time())], 8, ui.C_ACC, 280))
	if not g.progress.system_open(si):
		side.add_child(ui.wrap_lbl("Not charted yet: jumping in charts it and opens every planet.", 8, ui.C_DIM, 280))
	if ui.galaxy_ctrl.zoom_target < 0.5:
		side.add_child(ui.btn("Open system view", func(): ui.galaxy_ctrl.open_system(si), false, "Or double-click the system", 8))
	else:
		side.add_child(ui.btn("Back to galaxy map", func(): ui.galaxy_ctrl.close_system(), false, "Or scroll out", 8))
	# ---- planet
	var pi: int = ui.galaxy_ctrl.planet_sel
	if pi < 0 or g.db.system_of(pi) != si or kn < 2:
		return
	var pl: Dictionary = g.db.planets[pi]
	var w: Dictionary = g.S.worlds[pi]
	side.add_child(ui.spacer())
	side.add_child(ui.lbl(pl.name.to_upper(), 16, ui.C_GOLD))
	side.add_child(ui.lbl(str(pl.env.get("label", "")) + " • " + g.rocks.belt_name(pi) + " • hardness " + str(pl.hard), 8, ui.C_TEXT))
	side.add_child(ui.wrap_lbl(str(pl.env.get("desc", "")), 8, ui.C_DIM, 280))
	side.add_child(ui.lbl(str(w.rocks.size()) + " rocks in the belt", 8, ui.C_TEXT))
	side.add_child(ui.lbl(str(w.units.size()) + " vehicles • " + str(w.structures.size()) + " installations", 8, ui.C_TEXT))
	var f: Dictionary = g.industry.flow_of(pi)
	side.add_child(ui.lbl("Production: " + str(snappedf(float(f.r_delivered), 0.1)) + " ore/s delivered", 8, ui.C_TEXT))
	var pnames: Array = []
	for r in pl.resources:
		var nm2: String = g.db.res(int(r)).name
		if not pnames.has(nm2):
			pnames.append(nm2)
	side.add_child(ui.wrap_lbl("Resources: " + ", ".join(pnames), 8, ui.C_DIM, 280))
	var open: bool = g.progress.planet_open(pi)
	if pi == int(g.S.current):
		side.add_child(ui.lbl("You are here.", 8, ui.C_ACC))
	elif open:
		if si == here:
			var ll: String = g.universe.travel_lock(pi)
			side.add_child(ui.btn("Lightspeed here (%d drive fuel)" % int(g.universe.drive_cost(pi)), func():
				ui.close()
				g.universe.go(pi), ll != "", ll, 16))
		else:
			var tl: String = g.galaxy.jump_lock(si)
			side.add_child(ui.btn("Jump here", func():
				ui.close()
				g.galaxy.jump(si, pi), tl != "", tl, 16))
	else:
		var cl: String = g.galaxy.jump_lock(si)
		side.add_child(ui.btn("Jump here to chart it", func():
			ui.close()
			g.galaxy.jump(si), cl != "", cl, 16))
	if not open:
		return
	# fleet order: send a whole fleet from the current planet here
	if pi != int(g.S.current):
		var cw: Dictionary = g.world()
		var fnames: Array = ["Relocate fleet here…"]
		var counts: Array = []
		for fi in range(g.S.fleets.size()):
			var n := 0
			for x in cw.units:
				if int(x.get("fleet", 0)) == fi and not x.get("companion", false):
					n += 1
			counts.append(n)
			fnames.append("%s (%d)" % [g.S.fleets[fi].name, n])
		var cur_wi := int(g.S.current)
		side.add_child(ui.option(fnames, 0, func(i):
			if i <= 0:
				return
			var moved := 0
			for x in cw.units.duplicate():
				if int(x.get("fleet", 0)) == i - 1 and not x.get("companion", false):
					g.fleet.relocate(x, cur_wi, pi)
					moved += 1
			g.notify("%d vehicles of %s relocating to %s" % [moved, g.S.fleets[i - 1].name, pl.name])))

# ------------------------------------------------------ settings and menu


## v0.55: the jobs in the selected system, and a jump to the tracked one's
## system and planet (mission_marks.gd).
func _mission_side(side: VBoxContainer, si: int):
	if g.get("marks") == null:
		return
	var MM = preload("res://src/ui/mission_marks.gd")
	var tr: Dictionary = g.marks.tracked()
	var here_list: Array = g.marks.in_system(si)
	if tr.is_empty() and here_list.is_empty():
		return
	side.add_child(ui.spacer(4))
	side.add_child(ui.lbl("MISSIONS", 8, ui.C_DIM))
	if not tr.is_empty():
		side.add_child(ui.wrap_lbl("Tracked: %s" % str(tr.title), 8, MM.MISSION, 280))
		side.add_child(ui.lbl(g.marks.where_text(tr), 8, ui.C_TEXT))
		if int(tr.si) != si or int(tr.wi) != ui.galaxy_ctrl.planet_sel:
			var tsi := int(tr.si)
			var twi := int(tr.wi)
			side.add_child(ui.btn("Show tracked mission", func():
				ui.galaxy_ctrl.select_system(tsi)
				if twi >= 0:
					ui.galaxy_ctrl.planet_sel = twi
					ui.gmap.planet = twi
				ui.galaxy_ctrl.open_system(tsi), false, "Open its system on the map", 8))
	for m in here_list:
		if not tr.is_empty() and str(m.key) == str(tr.key):
			continue
		var pn := str(g.db.planets[int(m.wi)].name) if int(m.wi) >= 0 else ""
		side.add_child(ui.wrap_lbl("%s%s" % [str(m.title), ("  ·  " + pn) if pn != "" else ""], 8, m.col, 280))
