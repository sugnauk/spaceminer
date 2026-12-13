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


func galaxy_share_line() -> String:
	var parts: Array = ["You %.1f%%" % (g.galaxy.share("player") * 100.0)]
	for d in g.factions.DEFS:
		parts.append("%s %.0f%%" % [d.short, g.galaxy.share(d.key) * 100.0])
	return "  ".join(parts)


func fill_galaxy_side(side: VBoxContainer):
	for c in side.get_children():
		c.queue_free()
	var si: int = ui.galaxy_ctrl.sys_sel
	var s: Dictionary = g.db.systems[si]
	var here: int = g.db.system_of(int(g.S.current))
	var kn: int = g.galaxy.known(si)
	side.add_child(ui.lbl("GALAXY SHARE", 8, ui.C_DIM))
	side.add_child(ui.wrap_lbl(ui.galaxy_share_line(), 8, ui.C_TEXT, 280))
	side.add_child(ui.spacer(4))
	if kn < 1:
		side.add_child(ui.lbl("UNCHARTED SYSTEM", 16, ui.C_DIM))
		side.add_child(ui.wrap_lbl("Only its star is visible. Open a neighbouring system to chart its lanes, owner and type.", 8, ui.C_DIM, 280))
		return
	side.add_child(ui.lbl(str(s.name).to_upper(), 16, Color(s.star)))
	side.add_child(ui.lbl(g.galaxy.archetype_label(si), 8, ui.C_CYAN))
	side.add_child(ui.wrap_lbl(str(s.desc), 8, ui.C_DIM, 280))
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
		var jlock := ""
		if not g.progress.system_open(si):
			jlock = "Needs a jump permit"
		elif g.galaxy.route(here, si).is_empty():
			jlock = "No route through open systems"
		elif g.galaxy.entry_planet(si) < 0:
			jlock = "No open planet there yet"
		side.add_child(ui.btn("Jump here" if jlock == "" else "Jump here (" + jlock.to_lower() + ")", func():
			ui.close()
			g.galaxy.jump(si), jlock != "", jlock, 8))
	if not g.progress.system_open(si):
		var pm: Dictionary = g.galaxy.permit(si)
		var plock: String = g.galaxy.permit_lock(si)
		side.add_child(ui.wrap_lbl("Jump permit: " + g.fmt(float(pm.credits)) + " CR + " + g.db.mats_text(pm.mats), 8, ui.C_TEXT, 280))
		side.add_child(ui.btn("Buy jump permit", func(): g.galaxy.buy_permit(si), plock != "" or not g.industry.can_pay(float(pm.credits), pm.mats),
			plock if plock != "" else g.industry.missing_text(float(pm.credits), pm.mats), 8))
	if kn < 2:
		var slock: String = g.galaxy.survey_lock(si)
		var sc: float = g.galaxy.survey_cost(si)
		side.add_child(ui.btn("Send survey probe (" + g.fmt(sc) + " CR)", func(): g.galaxy.survey(si), slock != "" or float(g.S.credits) < sc, slock, 8))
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
	side.add_child(ui.lbl(str(int(g.rocks.clearance(pi) * 100)) + "% cleared • " + str(w.rocks.size()) + " rocks left", 8, ui.C_TEXT))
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
			var tl := "" if not g.galaxy.route(here, si).is_empty() else "No route through open systems"
			side.add_child(ui.btn("Jump here", func():
				ui.close()
				g.galaxy.jump(si, pi), tl != "", tl, 16))
	else:
		side.add_child(ui.lbl("Locked: buy this system's jump permit.", 8, ui.C_BAD))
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
	# colony order: claim the next free sector bordering yours
	if not w.get("stub", false):
		var k_free := -1
		var klock := ""
		for k in range(g.claims.sectors(pi).size()):
			var lk: String = g.claims.claim_lock(pi, k)
			if lk == "" or lk == "Not enough credits":
				k_free = k
				klock = lk
				break
		if k_free >= 0:
			var cc: float = g.claims.claim_cost(pi)
			side.add_child(ui.btn("Claim next free sector (" + g.fmt(cc) + " CR)", func(): g.claims.claim(pi, k_free), klock != "", klock if klock != "" else "Claims sector %d of %s" % [k_free + 1, pl.name], 8))
		else:
			side.add_child(ui.lbl("No claimable sector borders yours here.", 8, ui.C_DIM))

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
