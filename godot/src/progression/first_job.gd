extends "res://src/stations/char_panels.gd".Base
## The opening jobs of a new game (guided_start.gd): five very easy ones, each
## a short flight away and each worth one part for your first ship
## (first_ship.gd). You do them in order. The panel shows all five on cards
## with the part each one earns; it opens at the holo table or from the
## tutorial's card. A job goes on the normal contract list as an ordinary one
## with `starter` set: nobody interferes with it (no twist, no scavengers).
##   repair  stop beside a dead satellite
##   find    the same, but nobody knows where it is: ping the scanner near by
##           (`lost` holds the true place until then)
##   mine    cut ore and take it to the station
##   dock    shoot down the one lookout, go aboard an old loading dock and fight
##           (stations/loading_dock.gd). Only after the lesson on your firing
##           range (guided_start.gd step "range"), done or skipped
##   haul    pick up a drifting container and take it to the station

const Page := preload("res://src/ui/page_kit.gd")
const ItemView := preload("res://src/ui/item_view.gd")

const MINUTES := 3.0             # what each pays for (payscale.gd, starter rate)
const JOBS := [
	{"key": "repair", "kind": "repair", "model": "vx_junk_sat_comms", "col": Color("#7fffd0"), "name": "Wake a satellite", "ease": "EASIEST · NO FIGHTING",
		"what": "Fly up to a dead satellite and stop beside it. Your repair drone does the rest."},
	{"key": "find", "kind": "repair", "model": "vx_junk_sat_eye", "col": Color("#7fd3ff"), "name": "Find a lost satellite", "ease": "EASY · NO FIGHTING",
		"what": "It drifted off and nobody knows where. Fly to where it was last seen, ping your new scanner, then wake it."},
	{"key": "mine", "kind": "extract", "model": "vx_ore_spire_2_0", "col": Color("#d49cff"), "name": "Cut your first ore", "ease": "EASY · NO FIGHTING",
		"what": "Hold your mining laser on a marked rock, scoop up what breaks off and take it to the station."},
	{"key": "dock", "kind": "aboard", "model": "vx_int_crate_2x2", "col": Color("#ff8a7a"), "name": "Clear the loading dock", "ease": "EASY · ONE SMALL FIGHT",
		"what": "Scavengers are holding a dockhand in an old loading dock. Shoot down their lookout, go aboard and bring the dockhand home. First, a lesson on your firing range."},
	{"key": "haul", "kind": "repair", "model": "vx_int_crate_2x2", "col": Color("#ffd98a"), "name": "Bring a container home", "ease": "EASY · NO FIGHTING",
		"what": "A container broke loose from a freighter. Stop beside it while it's winched into your holds and bring it to the station."},
]
const ORE := 8                   # units the mining job asks for
const LOST := 1000.0             # how far a lost satellite is from where it was last seen
const OUT := {"repair": 2300.0, "find": 2200.0, "mine": 1900.0, "dock": 2600.0, "haul": 2400.0}      # how far from home

# ---------------------------------------------------------------- the jobs

static func def(key: String) -> Dictionary:
	for d in JOBS:
		if str(d.key) == key:
			return d
	return {}

static func pay(g) -> float:
	return g.ladder.rung_pay(0, MINUTES)

## A clear spot out from your base, on the station's side of it so that the
## job is on the way there.
static func spot(g, key: String) -> Vector2:
	var wi := int(g.S.current)
	var from: Vector2 = g.S.player
	var to: Vector2 = from + Vector2.LEFT * 4000.0
	for pt in g.exchange.ports(wi):
		if str(pt.kind) == "base":
			from = pt.door
		else:
			to = pt.c
	var d: float = OUT[key]
	var dir := (to - from).normalized()
	var some := Vector2.INF         # open, but with rocks on the way there
	for a in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.5, -1.5, 2.1, -2.1, PI]:
		var p: Vector2 = from + dir.rotated(a) * d
		if open_at(g, wi, p):
			if lane_open(g, wi, from, p):
				return p.round()
			if some == Vector2.INF:
				some = p.round()
	return some if some != Vector2.INF else g.jobs.rim_pos(wi)

## A clear place `d` away from `c`.
static func near(g, wi: int, c: Vector2, d: float) -> Vector2:
	for i in range(12):
		var p: Vector2 = c + Vector2.from_angle(0.6 + TAU * i * 5.0 / 12.0) * d
		if open_at(g, wi, p):
			return p.round()
	return c

## No rocks between here and there, so a new pilot's first trip is a smooth one.
static func lane_open(g, wi: int, from: Vector2, to: Vector2) -> bool:
	var n := ceili(from.distance_to(to) / 260.0)
	for i in range(1, n):
		if not g.rocks.query(wi, from.lerp(to, float(i) / n), 240.0).is_empty():
			return false
	return true

static func open_at(g, wi: int, p: Vector2) -> bool:
	for c in g.exchange.spots(wi):
		if p.distance_to(c) < float(g.exchange.BODY_R) + 700.0:
			return false
	for b in g.ship.bodies(wi):
		if p.distance_to(b[0]) < float(b[1]) + 300.0:
			return false
	return g.mothers.clear_spot(wi, p).distance_to(p) < 1.0 and p.distance_to(g.ship.border_centre()) < g.ship.border() - 400.0 \
		and g.rocks.query(wi, p, 160.0).is_empty()

## Post one of JOBS at this planet and take it. {} when your list is full.
static func take(g, key: String) -> Dictionary:
	var d := def(key)
	if d.is_empty() or g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE or (key == "dock" and not g.ground.active().is_empty()):
		return {}
	var wi := int(g.S.current)
	var c: Dictionary = g.S.contracts
	var id := int(c.get("next", 1))
	c.next = id + 1
	var o := {"id": id, "faction": "concord", "org": "kma", "kind": str(d.kind), "tier": 0, "res": -1, "n": 1, "need": 1, "got": 0, "planet": wi, "sector": -1, "key": "", "wait": 0.0}
	if key != "mine":
		o.foe = "pirates"
		o.text = str({"dock": "Clear scavengers out of an old loading dock off %s", "repair": "Mend a dead satellite off %s", "find": "Find a lost satellite off %s and mend it", "haul": "Bring in a lost container off %s"}[key]) % str(g.db.planets[wi].name)
	else:
		o.res = plain_ore(g, wi)
		o.n = ORE
		o.rock_id = -1
		o.guards = 0
		o.text = "Mine %d %s and bring it to the station" % [ORE, g.db.res(int(o.res)).name]
	o.site = spot(g, key)
	if key == "dock":
		o.place = "the old loading dock"
	if key == "find":
		o.lost = near(g, wi, o.site, LOST)
	o.reward = {"credits": pay(g), "items": {}, "rep": 4.0}
	o.cname = str(d.name)
	o.starter = key
	g.S.contracts.offers.push_front(o)
	if not g.economy.accept(int(o.id)):
		return {}
	if key == "dock":
		g.ground.give(aboard(g, o))
	return o

## What waits inside: the on-foot contract that finishes job o (story.gd on_ground).
static func aboard(_g, o: Dictionary) -> Dictionary:
	return {"id": "s%d" % int(o.id), "story_job": int(o.id), "type": "hostage", "scene": "loaddock", "theme": "dock", "illegal": false, "foe": "wrecker", "tier": 1, "tutorial": true,
		"lookout": true, "at": o.site, "wi": int(o.planet), "reward": 0.0, "seed": 7, "site": "The old loading dock", "name": str(o.cname), "desc": str(o.text)}

## Something this planet's rocks really hold, and nothing rare.
static func plain_ore(g, wi: int) -> int:
	var best := 0
	var low := 99
	for t in g.db.planets[wi].resources:
		if not g.db.is_money(int(t)) and g.db.rarity(int(t)) < low:
			low = g.db.rarity(int(t))
			best = int(t)
	return best

# --------------------------------------------------------------- the panel

func accent() -> Color:
	return Style.NEON

func icon_name() -> String:
	return "jobs"

## In the middle of the screen, wide enough for the five side by side.
func layout():
	if frame == null or not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	var w := minf(1180.0, vs.x - 24.0)
	var h := minf(box.get_combined_minimum_size().y + 130.0, vs.y - 90.0)
	frame.size = Vector2(w, h)
	frame.position = ((vs - frame.size) * Vector2(0.5, 0.55)).round()
	if foot_dev != dev_key():
		build_footer()

func leave_text() -> String:
	return "Not yet"

func rebuild():
	clear()
	heading("BUILD YOUR FIRST SHIP", "She can fly, and that's all. Five short jobs, a new part for each: do them in order.")
	var gr := HBoxContainer.new()
	gr.add_theme_constant_override("separation", 8)
	box.add_child(gr)
	for i in range(JOBS.size()):
		gr.add_child(_card(i))
	box.add_child(g.ui.wrap_lbl("When she is finished, ship sales open and every other ship can be bought with credits.", 8, g.ui.C_DIM, 1000))

## A job and the part it earns: done, the next one (with its button), or later.
func _card(i: int) -> Control:
	var d: Dictionary = JOBS[i]
	var key := str(d.key)
	var part: Array = g.first_ship.PARTS[i]
	var n: int = g.guided.jobs_done()
	var on := i == n
	var col: Color = d.col if on else Style.DIM
	var c := PanelContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_stylebox_override("panel", Page.box(col))
	c.modulate.a = 1.0 if on else 0.6
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	c.add_child(v)
	v.add_child(Page.plate(ItemView.new(g, str(d.model), {}, Vector2(150, 90)), col, Vector2(0, 100)))
	var nm: Label = g.ui.wrap_lbl(str(d.name), 12, Color.WHITE, 170)
	nm.add_theme_font_override("font", g.ui.ui_bold)
	v.add_child(nm)
	var chip: Label = Page.chip(g.ui, "+ " + str(part[1]).to_upper(), Style.GOLD)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(chip)
	var tx: Label = g.ui.wrap_lbl(str(d.what), 8, g.ui.C_TEXT, 170)
	tx.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tx)
	if on:
		v.add_child(g.ui.lbl("Pays ₢%s" % g.fmt(pay(g)), 8, g.ui.C_GOLD))
		var b: Button = g.ui.btn("Take this job", func(): choose(key), false, str(d.what), 8)
		b.set_meta("job", key)
		b.custom_minimum_size.y = 38.0
		v.add_child(b)
	else:
		v.add_child(g.ui.lbl("Done" if i < n else "Job %d of %d" % [i + 1, JOBS.size()], 8, g.ui.C_DIM))
	return c

func choose(key: String):
	if g.guided.take_job(key):
		close()
