extends RefCounted
## Galaxy window: the strategic map and its side panel. Split out of ui.gd,
## which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")
const Style := preload("res://src/ui/ui_style.gd")
const ShopItems := preload("res://src/stations/shop_items.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")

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
			b.add_theme_color_override("font_color", Style.INK)
		bar.add_child(b)
	# search and "Go to" (task 2.3): typing glides to the best match, Enter
	# keeps it; the list serves pads and touch
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	var find := LineEdit.new()
	find.placeholder_text = g.controls.fill("Search systems  {map_search}") if g.get("controls") != null else "Search systems"
	find.custom_minimum_size.x = 170
	find.add_theme_font_size_override("font_size", ui.fs(8))
	find.text_changed.connect(func(q):
		var hits: Array = ui.galaxy_ctrl.search(q)
		if not hits.is_empty():
			ui.galaxy_ctrl.go_to(int(hits[0])))
	find.text_submitted.connect(func(q):
		var hits: Array = ui.galaxy_ctrl.search(q)
		if not hits.is_empty():
			ui.galaxy_ctrl.go_to(int(hits[0]))
		find.release_focus())
	bar.add_child(find)
	ui.galaxy_ctrl.on_search = func(): find.grab_focus()
	var known: Array = []
	for si in range(g.db.systems.size()):
		if g.intel.level(si) >= 1:
			known.append(si)
	known.sort_custom(func(x, y): return str(g.db.systems[x].name) < str(g.db.systems[y].name))
	var names: Array = ["Go to…"]
	for si in known:
		names.append(str(g.db.systems[si].name))
	bar.add_child(ui.option(names, 0, func(i):
		if i > 0:
			ui.galaxy_ctrl.go_to(int(known[i - 1]))))
	if ui.lettered():
		ui.body.add_child(ui.keypad(find))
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
	var kn: int = g.intel.level(si)
	_journal_side(side)
	if kn < 1:
		side.add_child(ui.lbl("UNCHARTED SYSTEM", 16, ui.C_DIM))
		side.add_child(ui.wrap_lbl("Only its star is visible. Open a neighbouring system to chart its lanes, owner and type.", 8, ui.C_DIM, 280))
		_fact_rows(side, si)
		return
	_side_header(side, si, here, kn)
	# travel first: the jump and route buttons sit at the top, above the
	# description and facts, so getting somewhere is one click
	_travel_side(side, si, here)
	_route_side(side, si, here)
	side.add_child(ui.spacer(4))
	side.add_child(ui.wrap_lbl(str(s.desc), 8, ui.C_DIM, 280))
	_fact_rows(side, si, TILED)
	# region hazard (regions.gd, region_fx.gd): what it does and the counter,
	# shown before you jump in
	var rk: String = g.regions.key_of_system(si)
	if rk != "":
		side.add_child(ui.wrap_lbl("⚠ " + g.regions.warning(rk) + "\n" + "  ·  ".join(g.regions.effect_lines(g.regions.mods(rk))), 8, ui.Style.WARN, 280))
		side.add_child(ui.wrap_lbl("Counter: " + g.regions.counter(rk), 8, ui.C_DIM, 280))
		if g.regions.finds(rk) != "":
			side.add_child(ui.wrap_lbl("Finds: " + g.regions.finds(rk), 8, ui.C_GOLD, 280))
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
	if si != here:
		var path: Array = g.galaxy.route(here, si, false)
		if path.size() < 2:
			var direct: Dictionary = g.routes.between(here, si)
			if not direct.is_empty() and g.intel.route_known(direct) and g.routes.status(direct) != "open":
				side.add_child(ui.lbl(g.routes.status_text(direct), 8, ui.C_BAD))
	var band: Vector2i = g.universe.mission_band(si)
	side.add_child(ui.lbl("Missions: %s" % g.universe.band_text(si), 8, preload("res://src/careers/tiers.gd").col_of(band.y)))
	var gs: Dictionary = g.galaxy.state()
	var gar := float(gs.strength.get(str(si), 0.0))
	var th: float = g.gsim.threat(si)
	if gar > 0.5 or th > 0.5:
		side.add_child(ui.lbl("Garrison %d   •   threat %d" % [int(gar), int(th)], 8, ui.C_BAD if th > gar else ui.C_TEXT))
	var holder: String = g.galaxy.owner(si)
	if g.gsim.PERSONA.has(holder) and g.gsim.supply(si) < 0.995:
		var sp: float = g.gsim.supply(si)
		side.add_child(ui.lbl("Supply %d%%: war goods cut off or short, garrison thinning" % int(sp * 100.0), 8, ui.C_BAD if sp < 0.6 else ui.C_DIM))
	for m in g.mothers.known_in(si):
		side.add_child(ui.lbl("%s: %s" % ["Mothership" if str(m.kind) == "ship" else "War base", str(m.name)], 8, g.factions.color(str(m.fac))))
	if si == g.fermata.si():
		side.add_child(ui.lbl("Home ship: the %s" % g.fermata.NAME, 8, g.fermata.COL))
	if si == g.casino.space.si():
		side.add_child(ui.lbl("%s: the only casino in the galaxy" % g.casino.space.NAME, 8, g.casino.space.COL))
	for m in g.yards.in_system(si):
		side.add_child(ui.lbl("%s: %s" % [str(m.name), str(g.line.STATIONS[m.id].does).to_lower() if m.open else "shut, part of the old freight line"], 8, g.yards.COL if m.open else ui.C_DIM))
	for m in g.dens.known_in(si):
		side.add_child(ui.lbl("Hidden dock: %s, %s" % [str(m.name), str(m.sub).to_lower()], 8, Color("#ff6a6a")))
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
	_notes_side(side, si)
	_mission_side(side, si)
	# ---- planet
	var pi: int = ui.galaxy_ctrl.planet_sel
	if pi < 0 or g.db.system_of(pi) != si or kn < 2:
		return
	var pl: Dictionary = g.db.planets[pi]
	var w: Dictionary = g.S.worlds[pi]
	side.add_child(ui.spacer())
	side.add_child(ui.lbl(pl.name.to_upper(), 16, ui.C_GOLD))
	var open: bool = g.progress.planet_open(pi)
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


# ------------------------------------------------- system facts (task 2.5)

const UNKNOWN := "Unknown"
const ECONOMY := {"home": "Settled worlds, mixed trade", "industrial": "Industry and refining", "junction": "Trade junction",
	"chokepoint": "Transit and tolls", "relic": "Relic research", "stronghold": "Military",
	"frontier": "Frontier mining", "commercial": "Free-port trade", "abandoned": "None: abandoned"}
const SERVICES := {"core": "Hangar, showroom, outfitter", "frontier": "General store, refinery", "outer": "Fence, black market"}

## What the player knows of a system, one [label, text] row per field, in
## the order the panel shows them. A field the player has not learned reads
## "Unknown": surveying (known 2) or visiting fills it in. Government,
## economy, population, landmark and trade come from the system's identity
## (task 5.1); the same exports and imports set its station's market.
func system_facts(si: int) -> Array:
	var s: Dictionary = g.db.systems[si]
	var kn: int = g.intel.level(si)
	var here: int = g.db.system_of(int(g.S.current))
	var out: Array = []
	out.append(["Territory", place_line(si) if kn >= 1 else UNKNOWN])
	var local := local_facts(si)
	if local[0] != "":
		out.append(["Sold only here", local[0] if kn >= 1 else UNKNOWN])
	out.append(["Local food", local[1] if kn >= 1 else UNKNOWN])
	out.append(["Held by", owner_text(si) if kn >= 1 else UNKNOWN])
	if kn >= 1 and g.galaxy.occupied(si):
		out.append(["Sovereign", sovereign_text(si)])
	out.append(["Security", (g.authority.security_text(si) if g.get("authority") != null else g.universe.security_name(si)) if kn >= 1 else UNKNOWN])
	if g.get("authority") != null:
		out.append(["Danger to you", g.authority.danger_text(si) if kn >= 1 else UNKNOWN])
	var idn: Dictionary = g.galaxy.identity(si)
	if not idn.is_empty():
		out.append(["Government", str(idn.government) if kn >= 1 else UNKNOWN])
	if g.get("authority") != null:
		out.append(["Law", g.authority.summary(si) if kn >= 1 else UNKNOWN])
	var eco: String = g.galaxy.economy_label(si)
	if eco == "":
		eco = str(ECONOMY.get(str(s.archetype), g.galaxy.archetype_label(si)))
	out.append(["Economy", eco if kn >= 2 else UNKNOWN])
	if not idn.is_empty():
		out.append(["Population", g.galaxy.population_text(int(idn.population)) if kn >= 2 else UNKNOWN])
		out.append(["Landmark", "%s: %s" % [str(idn.landmark[0]), str(idn.landmark[1])] if kn >= 2 else UNKNOWN])
	out.append(["Services", services_text(si) if kn >= 2 else UNKNOWN])
	out.append(["Imports, exports", trade_text(idn) if kn >= 2 else UNKNOWN])
	out.append(["Hazards", hazards_text(si) if kn >= 1 else UNKNOWN])
	if kn >= 1 and g.get("conflicts") != null:
		var cl: Array = g.conflicts.panel_lines(si)
		if not cl.is_empty():
			out.append(["Conflict", "; ".join(cl)])
	if kn >= 1 and g.get("traffic") != null:
		var tt: String = g.traffic.purpose.summary(si)    # task 10.4
		if tt != "":
			out.append(["Traffic", tt])
	if g.get("presence") != null:
		var pt: String = g.presence.text(si)
		if pt != "":
			out.append(["Your presence", pt])
	if kn >= 1 and g.get("colonies") != null:
		var ct: String = g.colonies.ftext(si)
		if ct != "":
			out.append(["Colony", ct])
	var fest: String = g.festivals.text(si)
	if fest != "":
		out.append(["Festival", fest])
	if g.casino.night.gala_text(si) != "":
		out.append(["Casino", g.casino.night.gala_text(si)])
	if g.broadside.cup.text(si) != "":
		out.append(["Broadside", g.broadside.cup.text(si)])
	var jobs: int = g.marks.in_system(si).size() if g.get("marks") != null and kn >= 1 else 0
	out.append(["Contracts", ("%d open" % jobs if jobs > 0 else "None posted") if kn >= 1 else UNKNOWN])
	out.append(["Jumps", jumps_text(si, here)])
	out.append(["Fuel", fuel_text(si, here)])
	out.append(["Fuel price", g.fuel.price_text(si) if kn >= 2 else UNKNOWN])
	out.append(["Ore price", ore_text(si) if kn >= 2 else UNKNOWN])
	out.append(["Last update", update_text(si, here)])
	return out

## What you can only get here: [the special its station sells, "" if none, the
## dishes its food places cook]. Both are named once you have been.
func local_facts(si: int) -> Array:
	var been: bool = si == g.db.system_of(int(g.S.current)) or g.galaxy.state().get("visited", {}).has(str(si))
	var k := Keepsakes.of(str(g.db.systems[si].key))
	if not been:
		return ["Go and see: %s has one thing nobody else sells" % g.universe.station_name(si) if k != "" else "", "Go and taste"]
	var dishes: Array = []
	var menu: Dictionary = ShopItems.REGION_MENU[g.casting.region(si)]
	for z in menu:
		for d in menu[z]:
			dishes.append(str(g.personal.FOODS[d].name))
	var special := ""
	if k != "":
		special = "%s, ₢%s at Habitat Works%s" % [str(g.decor.info(k).name), g.fmt(g.decor.price(k)), " (you have it)" if g.decor.total(k) > 0 else ""]
	return [special, ", ".join(dishes)]

## What the system pays for mined ore, from what it does with bulk ore
## (galaxy 8.4). The usual rate, not today's: live prices are at the dock.
func ore_text(si: int) -> String:
	if g.get("market") == null:
		return "No trade reports yet"
	match g.market.role(si, "bulkore"):
		"buy":
			return "Pays more, about +%d%% (its works buy ore)" % int(roundf((g.economy.ORE_BUY + g.economy.ORE_SHORT - 1.0) * 100.0))
		"sell":
			return "Pays less, about %d%% (ore is mined here)" % int(roundf((g.economy.ORE_GLUT + g.economy.ORE_SPARE - 1.0) * 100.0))
	return "Plain rate"

## "Exports food, water, parts. Imports meds, textiles, cores."
func trade_text(idn: Dictionary) -> String:
	if not idn.has("exports") or g.get("merchant") == null:
		return "No trade reports yet"
	var nm := func(arr: Array) -> String:
		return ", ".join(arr.map(func(k): return str(g.merchant.goods_name(str(k))).to_lower()))
	return "Exports %s. Imports %s." % [nm.call(idn.exports), nm.call(idn.imports)]

## v0.205 (UI overhaul stage 6): the facts the header's tiles show are
## left out of the grid under it.
const TILED := ["Held by", "Security", "Danger to you", "Population", "Contracts", "Jumps"]
const FACT_ICONS := {"Territory": "galaxy", "Sovereign": "factions", "Government": "factions", "Law": "alert",
	"Economy": "exchange", "Landmark": "map", "Services": "home", "Local food": "food", "Sold only here": "coin", "Imports, exports": "crate", "Hazards": "alert",
	"Conflict": "combat", "Traffic": "fleet", "Your presence": "corp", "Colony": "industry", "Fuel": "ship",
	"Fuel price": "coin", "Ore price": "ore", "Last update": "records"}

func _fact_rows(side: VBoxContainer, si: int, skip: Array = []):
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3)
	for f in system_facts(si):
		if skip.has(str(f[0])):
			continue
		var lh := HBoxContainer.new()
		lh.add_theme_constant_override("separation", 5)
		var ic := Style.icon_rect(str(FACT_ICONS.get(str(f[0]), "menu")), 1, ui.C_DIM)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lh.add_child(ic)
		var fl: Label = ui.lbl(str(f[0]), 8, ui.C_DIM)
		fl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		lh.add_child(fl)
		lh.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(lh)
		var unk: bool = str(f[1]) == UNKNOWN
		grid.add_child(ui.wrap_lbl(str(f[1]), 8, ui.C_DIM if unk else ui.C_TEXT, 190))
	side.add_child(grid)

## The system's header card: its name in the star's colour on a plate
## edged in the holder's colour, who holds it, then six stat tiles
## (security, crime, danger to you, population, jumps, contracts).
func _side_header(side: VBoxContainer, si: int, here: int, kn: int):
	var s: Dictionary = g.db.systems[si]
	var o: String = g.galaxy.owner(si)
	var fc: Color = g.factions.color(o) if o != "" and not g.factions.def(o).is_empty() else Style.DIM
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Style.GUN.lerp(fc, 0.06)
	sb.border_color = fc
	sb.border_width_left = 4
	sb.border_width_bottom = 1
	sb.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	v.add_child(ui.title_lbl(str(s.name).to_upper(), 16, Color.WHITE))
	v.add_child(ui.lbl(owner_text(si), 8, fc.lightened(0.3)))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	var au = g.get("authority")
	if au != null:
		var n: Dictionary = au.numbers(si)
		grid.add_child(_tile("SECURITY", str(au.level_name(si)), float(n.coverage) / 100.0, Style.CYAN))
		grid.add_child(_tile("CRIME", str(int(n.crime)), float(n.crime) / 100.0, Style.BAD))
		grid.add_child(_tile("DANGER", str(au.danger_name(si)), -1.0, au.danger_col(si)))
	var idn: Dictionary = g.galaxy.identity(si)
	if not idn.is_empty():
		grid.add_child(_tile("PEOPLE", g.galaxy.population_text(int(idn.population)).replace(" million", "M").replace(" billion", "B") if kn >= 2 else "?", -1.0, Style.TEXT))
	var fest: String = g.festivals.text(si)
	if fest != "":
		v.add_child(ui.wrap_lbl(fest, 8, g.festivals.COL[g.festivals.cur().kind], 260))
	if g.casino.night.gala_text(si) != "":
		v.add_child(ui.wrap_lbl(g.casino.night.gala_text(si), 8, Color("#ffcf6a"), 260))
	if g.broadside.cup.text(si) != "":
		v.add_child(ui.wrap_lbl(g.broadside.cup.text(si), 8, g.broadside.cup.COL, 260))
	var path: Array = g.galaxy.route(here, si, false)
	grid.add_child(_tile("JUMPS", "HERE" if si == here else (str(path.size() - 1) if path.size() >= 2 else "?"), -1.0, Style.GOOD if si == here else Style.TEXT))
	var jobs: int = g.marks.in_system(si).size() if g.get("marks") != null else 0
	grid.add_child(_tile("CONTRACTS", str(jobs), -1.0, Style.GOLD if jobs > 0 else Style.DIM))
	side.add_child(card)

## One stat tile: a caps label, a value and an optional bar.
func _tile(label: String, value: String, bar: float, col: Color) -> PanelContainer:
	var t := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.07, 0.7)
	sb.border_color = Color(col.r, col.g, col.b, 0.45)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(5)
	t.add_theme_stylebox_override("panel", sb)
	t.custom_minimum_size.x = 88
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	t.add_child(v)
	var l: Label = ui.lbl(label, 8, ui.C_DIM)
	l.add_theme_font_override("font", ui.ui_caps)
	l.add_theme_font_size_override("font_size", 10)
	v.add_child(l)
	var vl: Label = ui.lbl(value, 8, col)
	vl.add_theme_font_override("font", ui.ui_bold)
	vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vl.clip_text = true
	v.add_child(vl)
	if bar >= 0.0:
		var b: UI.Bar = ui.bar(78, 4, col)
		b.value = clampf(bar, 0.0, 1.0)
		v.add_child(b)
	return t

func owner_text(si: int) -> String:
	var o: String = g.galaxy.owner(si)
	if o == "":
		return "Neutral free port" if str(g.db.systems[si].archetype) == "commercial" else "Unclaimed"
	return "%s (%s)" % [str(g.factions.def(o).name), g.factions.tier(o)]

## Task 9.1: an occupied system's legal owner and how loyal its people are.
func sovereign_text(si: int) -> String:
	var sv: String = g.galaxy.sovereign(si)
	var t := "%s by law, under occupation; loyalty %d%%" % [str(g.factions.def(sv).name), int(roundf(g.galaxy.loyalty(si)))]
	# plan step 5: when the handover comes, so it is an event, not a surprise
	var eta: float = g.gsim.law_eta(si) if g.get("gsim") != null else -1.0
	if eta == -2.0:
		t += "; law clock stopped while the %s fight for it" % str(g.factions.def(sv).short)
	elif eta >= 0.0:
		t += "; %s law in about %d min" % [str(g.factions.def(g.galaxy.owner(si)).short), maxi(1, int(ceil(eta / 60.0)))]
	return t

func services_text(si: int) -> String:
	if str(g.db.systems[si].archetype) == "abandoned":
		return "None: derelict stations"
	var out: Array = [str(SERVICES.get(g.universe.station_kind(si), ""))]
	if g.galaxy.exchanges().has(si):
		out.append("exchange")
	if g.universe.outlaw_si() == si:
		out.append("Gallows Rock")
	return ", ".join(out)

## Hazards the player can know of: lawless space, the Maelstrom, and the
## catches of routes they know (unstable lanes, ambushes, hull wear).
func hazards_text(si: int) -> String:
	var out: Array = []
	if g.universe.security(si) == "outer":
		out.append("Lawless: pirates")
	var rk: String = g.regions.key_of_system(si) if g.get("regions") != null else ""
	if rk != "":
		out.append(g.regions.name_of(rk) + " (see below)")
	elif g.routes.maelstrom(si):
		out.append("Maelstrom gravity storms")
	for r in g.routes.touching(si):
		if not g.intel.route_known(r):
			continue
		var to := str(g.db.systems[g.routes.other_end(r, si)].name)
		if r.has("ambush"):
			out.append("Ambushes on the passage to " + to)
		if r.has("wear"):
			out.append("Hull wear on the passage to " + to)
		if r.has("unstable"):
			out.append("Unstable route to " + to)
	return "None reported" if out.is_empty() else ", ".join(out)

func jumps_text(si: int, here: int) -> String:
	if si == here:
		return "You are here"
	var path: Array = g.galaxy.route(here, si, false)
	if path.size() >= 2:
		var pc: Dictionary = g.routes.path_cost(path)
		var kinds: Array = []
		for r in pc.legs:
			if not r.is_empty() and not kinds.has(g.routes.class_name_of(r)):
				kinds.append(g.routes.class_name_of(r))
		var t := "%d via %s" % [path.size() - 1, ", ".join(kinds).to_lower()]
		if float(pc.toll) > 0.0:
			t += ", toll ₢%s" % g.fmt(float(pc.toll))
		return t
	if g.galaxy.drive_jump(si):
		return "No route: one jump drive jump"
	return "No known route"

func fuel_text(si: int, here: int) -> String:
	if si == here:
		return "None"
	if g.galaxy.route(here, si, false).size() < 2 and not g.galaxy.drive_jump(si):
		return UNKNOWN
	var need := int(ceil(g.universe.drive_cost(g.galaxy.entry_planet(si))))
	var t := "%d drive fuel (you have %d)" % [need, int(g.universe.drive())]
	# no fuel sold there: warn if you could not jump out again (fuel.gd)
	if not g.fuel.sells(si) and g.universe.drive() - need + 0.001 < g.fuel.exit_cost(si):
		t += ". None sold there: not enough to leave again"
	return t

## How fresh the panel is: live where you are, otherwise how long ago you saw
## it yourself, or that you only know it from the charts.
func update_text(si: int, here: int) -> String:
	if si == here:
		return "Live: you are here"
	var age: float = g.intel.seen_age(si)
	if age >= 0.0:
		return "Seen %s ago" % age_text(age)
	if g.galaxy.state().get("visited", {}).has(str(si)):
		return "Visited before"
	match g.intel.level(si):
		2:
			return "From the survey charts, never visited"
		1:
			return "Seen from a neighbour, never visited"
	return UNKNOWN

static func age_text(secs: float) -> String:
	if secs < 90.0:
		return "a minute"
	if secs < 5400.0:
		return "%d minutes" % int(round(secs / 60.0))
	if secs < 129600.0:
		return "%d hours" % int(round(secs / 3600.0))
	return "%d days" % int(round(secs / 86400.0))

## Your plotted route (task 2.3): set the selected system as destination, add
## it as a stop, take it off, clear, or jump towards the next stop. The
## planner (task 4.4) lists each profile's route and cost; pick one, and
## optionally a faction to route around.
## The travel buttons at the top of the side panel: jump (a gated trip runs
## gate to gate on its own), the system view, and what the jump costs.
func _travel_side(side: VBoxContainer, si: int, here: int):
	side.add_child(ui.lbl("TRAVEL", 8, ui.C_DIM))
	var row := HBoxContainer.new()
	if si != here:
		var jlock: String = g.galaxy.jump_lock(si)
		row.add_child(ui.btn("Jump here" if jlock == "" else "Jump here (" + jlock.to_lower() + ")", func():
			ui.close()
			g.galaxy.jump(si), jlock != "", jlock if jlock != "" else "Sets off now: gates, queues and lightspeed legs run on their own", 10))
	if ui.galaxy_ctrl.zoom_target < 0.5:
		row.add_child(ui.btn("System view", func(): ui.galaxy_ctrl.open_system(si), false, "Or double-click the system", 8))
	else:
		row.add_child(ui.btn("Galaxy map", func(): ui.galaxy_ctrl.close_system(), false, "Or scroll out", 8))
	side.add_child(row)
	var psel: int = ui.galaxy_ctrl.planet_sel
	if psel >= 0 and g.db.system_of(psel) == si and g.intel.level(si) >= 2:
		_planet_travel(side, si, here, psel)
	if si != here:
		var gnote: String = g.gates.note(si)
		if gnote != "":
			side.add_child(ui.wrap_lbl("Jump gate: " + gnote, 7, ui.C_DIM, 280))
	if si != here and g.galaxy.drive_jump(si):
		side.add_child(ui.wrap_lbl("Jump drive: straight there, no route (%d drive fuel, spools %d s)." % [
			int(ceil(g.universe.DRIVE_JUMP * g.routes.drive_fuel(here, si) * g.rfx.jump_fuel(here, si))), int(g.routes.spool_time())], 7, ui.C_ACC, 280))
	if not g.progress.system_open(si):
		side.add_child(ui.wrap_lbl("Not charted yet: jumping in charts it and opens every planet.", 7, ui.C_DIM, 280))

## The selected planet's own travel button, at the top with the rest.
func _planet_travel(side: VBoxContainer, si: int, here: int, pi: int):
	var pl: Dictionary = g.db.planets[pi]
	var open: bool = g.progress.planet_open(pi)
	if pi == int(g.S.current):
		side.add_child(ui.lbl("You are at %s." % str(pl.name), 8, ui.C_ACC))
	elif open:
		if si == here:
			var ll: String = g.universe.travel_lock(pi)
			side.add_child(ui.btn("Lightspeed to %s (%d drive fuel)" % [str(pl.name), int(g.universe.drive_cost(pi))], func():
				ui.close()
				g.universe.go(pi), ll != "", ll, 10))
		else:
			var tl: String = g.galaxy.jump_lock(si)
			side.add_child(ui.btn("Jump to " + str(pl.name), func():
				ui.close()
				g.galaxy.jump(si, pi), tl != "", tl, 10))
	else:
		var cl: String = g.galaxy.jump_lock(si)
		side.add_child(ui.btn("Jump to %s to chart it" % str(pl.name), func():
			ui.close()
			g.galaxy.jump(si), cl != "", cl, 10))

func _route_side(side: VBoxContainer, si: int, here: int):
	var gm = ui.galaxy_ctrl
	var pl = g.planner
	var plan: Array = g.galaxy.plan()
	side.add_child(ui.spacer(4))
	side.add_child(ui.lbl("ROUTE", 8, ui.C_DIM))
	if not plan.is_empty():
		var names: Array = []
		for stop in plan:
			names.append(str(g.db.systems[int(stop)].name))
		side.add_child(ui.wrap_lbl(" → ".join(names), 8, gm.C_DEST, 280))
	if gm.can_plot(si):
		var row := HBoxContainer.new()
		if plan.has(si):
			row.add_child(ui.btn("Take off route", func():
				g.galaxy.plan_remove(si)
				fill_galaxy_side(side), false, "Remove this stop", 8))
		else:
			row.add_child(ui.btn("Set destination", func(): gm.set_dest(si), false, g.controls.fill("Plot a route here  {map_dest}"), 8))
			if not plan.is_empty():
				row.add_child(ui.btn("Add stop", func(): gm.add_stop(si), false, g.controls.fill("Add it to the end of your route  {map_waypoint}"), 8))
		side.add_child(row)
	elif si != here:
		side.add_child(ui.wrap_lbl("Chart it first to plot a route.", 8, ui.C_DIM, 280))
	if not plan.is_empty():
		var row2 := HBoxContainer.new()
		var nxt: int = g.galaxy.plan_hop()
		if nxt >= 0 and nxt != here:
			var jl: String = g.galaxy.jump_lock(nxt)
			if jl == "" and g.get("universe") != null:
				jl = g.universe.travel_lock(g.galaxy.entry_planet(nxt))
			var lbl := "Jump to " + str(g.db.systems[nxt].name)
			row2.add_child(ui.btn(lbl, func():
				ui.close()
				g.galaxy.jump(nxt), jl != "", jl if jl != "" else "Next jump on your route", 8))
		row2.add_child(ui.btn("Save route", func():
			var i: int = g.mapnotes.save_route()
			if i >= 0:
				g.notify("Route saved: " + str(g.mapnotes.routes()[i].name))
			fill_galaxy_side(side), g.mapnotes.routes().size() >= g.mapnotes.MAX_ROUTES, "Keep this route to plot again later (Your notes)", 8))
		row2.add_child(ui.btn("Clear route", func():
			g.galaxy.plan_clear()
			fill_galaxy_side(side), false, "", 8))
		side.add_child(row2)
	if not plan.is_empty():
		# every profile's route and cost; the chosen one is flown
		var all: Dictionary = pl.compare()
		var cur: String = pl.mode()
		var prow := HBoxContainer.new()
		for m in pl.ORDER:
			var b: Button = ui.btn(("● " if m == cur else "") + str(pl.PROFILES[m].short), func(): pl.set_mode(m), false, pl.profile_name(m) + ": " + str(pl.PROFILES[m].tip), 7)
			b.add_theme_color_override("font_color", pl.profile_col(m))
			prow.add_child(b)
		side.add_child(prow)
		for m in pl.ORDER:
			var l: Label = ui.wrap_lbl("%s%s: %s" % ["▶ " if m == cur else "", pl.profile_name(m), pl.summary(all[m])], 7, pl.profile_col(m) if m == cur else ui.C_DIM, 280)
			side.add_child(l)
		var arow := HBoxContainer.new()
		arow.add_child(ui.lbl("Avoid:", 7, ui.C_DIM))
		for f in [""] + pl.AVOID:
			var nm: String = "nobody" if f == "" else pl._faction_name(f)
			var on: bool = pl.avoid() == f
			arow.add_child(ui.btn(("● " if on else "") + nm, func(): pl.set_avoid(f), false, "Route around this faction's space" if f != "" else "Go anywhere", 7))
		side.add_child(arow)
		var nt: String = pl.notes(all[cur])
		if nt != "":
			side.add_child(ui.wrap_lbl(nt, 7, ui.C_GOLD, 280))

## Personal map tools (task 7.4, map_notes.gd): mark the selected system
## with a pin and a note, and plot a saved route again.
func _notes_side(side: VBoxContainer, si: int):
	var mn = g.mapnotes
	if mn == null:
		return
	var gm = ui.galaxy_ctrl
	side.add_child(ui.spacer(4))
	side.add_child(ui.lbl("YOUR NOTES", 8, ui.C_DIM))
	if g.intel.level(si) >= 1:
		var m: Dictionary = mn.mark_of(si)
		var cur := str(m.get("icon", ""))
		var grid := GridContainer.new()
		grid.columns = 3
		for k in mn.ICON_ORDER:
			var ik: String = k
			var b: Button = ui.btn(("● " if ik == cur else "") + mn.icon_name(ik), func():
				if not mn.mark(si, ik):
					g.notify("No room for more marks: remove one first (%d at most)" % mn.MAX_MARKS)
				fill_galaxy_side(side), false, "Mark this system: " + mn.icon_name(ik), 7)
			b.add_theme_color_override("font_color", mn.icon_col(ik))
			grid.add_child(b)
		side.add_child(grid)
		var ed := LineEdit.new()
		ed.placeholder_text = "Write a note on this system"
		ed.max_length = mn.NOTE_LEN
		ed.text = str(m.get("note", ""))
		ed.custom_minimum_size.x = 280
		ed.add_theme_font_size_override("font_size", ui.fs(7))
		var keep := func(_x = null):
			var tx: String = mn.clean(ed.text, mn.NOTE_LEN)
			if tx != str(mn.mark_of(si).get("note", "")) and (tx != "" or mn.marked(si)):
				mn.set_note(si, tx)
				if is_instance_valid(gm):
					gm.queue_redraw()
		ed.text_submitted.connect(func(_t):
			keep.call()
			ed.release_focus())
		ed.focus_exited.connect(keep)
		side.add_child(ed)
		if ui.lettered():
			side.add_child(ui.keypad(ed))
		if not m.is_empty():
			side.add_child(ui.btn("Remove mark", func():
				mn.unmark(si)
				fill_galaxy_side(side), false, "Take your pin and note off this system", 7))
	else:
		side.add_child(ui.wrap_lbl("Chart it first to mark it.", 8, ui.C_DIM, 280))
	# saved routes, always listed once you have some
	var rs: Array = mn.routes()
	if not rs.is_empty():
		side.add_child(ui.lbl("SAVED ROUTES", 7, ui.C_DIM))
		for i in range(rs.size()):
			var ri: int = i
			var row := HBoxContainer.new()
			var plot: Button = ui.btn(str(rs[i].name), func():
				if mn.load_route(ri):
					gm.queue_redraw()
				else:
					g.notify("None of that route's stops can be plotted from here")
				fill_galaxy_side(side), false, "Plot this route again (%s)" % g.planner.profile_name(str(rs[i].get("mode", "fastest"))), 7)
			plot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			plot.clip_text = true
			row.add_child(plot)
			row.add_child(ui.btn("Delete", func():
				mn.delete_route(ri)
				fill_galaxy_side(side), false, "Forget this saved route", 7))
			side.add_child(row)

## The "Your notes" overlay opens the panel with your journal: every mark
## (click to go there), recent journeys and what you found lately.
func _journal_side(side: VBoxContainer):
	var mn = g.mapnotes
	var gm = ui.galaxy_ctrl
	if mn == null or gm.overlay() != "notes":
		return
	side.add_child(ui.lbl("YOUR JOURNAL", 16, ui.C_GOLD))
	var marks: Array = mn.marks()
	if not marks.is_empty():
		side.add_child(ui.lbl("YOUR MARKS", 7, ui.C_DIM))
		for mk in marks:
			var msi := int(mk.si)
			var t := str(g.db.systems[msi].name) + (": " + str(mk.note) if str(mk.note) != "" else "")
			var b: Button = ui.btn(t, func(): gm.go_to(msi), false, "Show it on the map", 7)
			b.add_theme_color_override("font_color", mn.icon_col(str(mk.icon)))
			b.clip_text = true
			b.custom_minimum_size.x = 280
			side.add_child(b)
	var tr: Array = mn.trips(8)
	side.add_child(ui.lbl("RECENT JOURNEYS", 7, ui.C_DIM))
	if tr.is_empty():
		side.add_child(ui.wrap_lbl("None yet: your jumps between systems show here and on the map.", 7, ui.C_DIM, 280))
	for j in tr:
		side.add_child(ui.wrap_lbl("%s → %s  ·  %s" % [str(g.db.systems[int(j.from)].name), str(g.db.systems[int(j.to)].name), mn.ago(float(j.t))], 7, ui.C_TEXT, 280))
	var hist: Array = mn.history(8)
	side.add_child(ui.lbl("FOUND LATELY", 7, ui.C_DIM))
	if hist.is_empty():
		side.add_child(ui.wrap_lbl("Nothing yet: charts, surveys, passages and hidden places you find show here.", 7, ui.C_DIM, 280))
	for h in hist:
		side.add_child(ui.wrap_lbl("%s  ·  %s, %s" % [str(h.label), str(h.src), mn.ago(float(h.t))], 7, ui.C_GOLD, 280))
	side.add_child(ui.spacer(8))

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
