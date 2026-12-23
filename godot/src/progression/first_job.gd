extends "res://src/stations/char_panels.gd".Base
## The first job of a new game (guided_start.gd): three very easy ones, all a
## short flight from your base, on three big cards. It opens at the holo table
## (or from the tutorial's card in space). The one you take goes on the normal
## contract list as an ordinary job with `starter` set: nobody interferes with
## it (no twist, no scavengers) and all three pay the same, so you pick by what
## you would like to try.

const Page := preload("res://src/ui/page_kit.gd")
const ItemView := preload("res://src/ui/item_view.gd")

const MINUTES := 3.0             # what each pays for (payscale.gd, starter rate)
const JOBS := [
	{"key": "repair", "kind": "repair", "model": "vx_junk_sat_comms", "col": Color("#7fffd0"), "name": "Wake a satellite", "ease": "EASIEST · NO FIGHTING",
		"what": "Fly up to a dead satellite and stop beside it. Your repair drone does the rest.",
		"learn": "You learn to fly and to stop"},
	{"key": "mine", "kind": "extract", "model": "vx_ore_spire_2_0", "col": Color("#d49cff"), "name": "Cut your first ore", "ease": "EASY · NO FIGHTING",
		"what": "Hold your mining laser on a marked rock, scoop up what breaks off and take it to the station.",
		"learn": "You learn to mine and to fill your hold"},
	{"key": "drone", "kind": "combat", "model": "vx_pirate_gaff", "col": Color("#ff8a7a"), "name": "Swat a pirate drone", "ease": "EASY · ONE SMALL FIGHT",
		"what": "One lone drone is bothering the miners. Your guns aim themselves: get close and hold the trigger.",
		"learn": "You learn to fight from your ship"},
]
const ORE := 8                   # units the mining job asks for
const OUT := {"repair": 2300.0, "mine": 1900.0, "drone": 2600.0}      # how far from home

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
	if d.is_empty() or g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		return {}
	var wi := int(g.S.current)
	var o: Dictionary
	if key == "drone":
		o = g.ladder.make_offer(0, wi)
	else:
		var c: Dictionary = g.S.contracts
		var id := int(c.get("next", 1))
		c.next = id + 1
		o = {"id": id, "faction": "concord", "org": "kma", "kind": str(d.kind), "tier": 0, "res": -1, "n": 1, "need": 1, "got": 0, "planet": wi, "sector": -1, "key": "", "wait": 0.0}
		if key == "repair":
			o.foe = "pirates"
			o.text = "Mend a dead satellite off %s" % str(g.db.planets[wi].name)
		else:
			o.res = plain_ore(g, wi)
			o.n = ORE
			o.rock_id = -1
			o.guards = 0
			o.text = "Mine %d %s and bring it to the station" % [ORE, g.db.res(int(o.res)).name]
	o.site = spot(g, key)
	o.reward = {"credits": pay(g), "items": {}, "rep": 4.0}
	o.cname = str(d.name)
	o.starter = key
	g.S.contracts.offers.push_front(o)
	return o if g.economy.accept(int(o.id)) else {}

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

## In the middle of the screen, wide enough for the three side by side.
func layout():
	if frame == null or not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	var w := minf(1080.0, vs.x - 24.0)
	var h := minf(box.get_combined_minimum_size().y + 130.0, vs.y - 90.0)
	frame.size = Vector2(w, h)
	frame.position = ((vs - frame.size) * Vector2(0.5, 0.55)).round()
	if foot_dev != dev_key():
		build_footer()

func leave_text() -> String:
	return "Not yet"

func rebuild():
	clear()
	heading("PICK YOUR FIRST JOB", "All three are close by, very easy and pay the same. Take the one you like the look of.")
	var gr := HBoxContainer.new()
	gr.add_theme_constant_override("separation", 10)
	box.add_child(gr)
	for d in JOBS:
		gr.add_child(_card(d))
	box.add_child(g.ui.wrap_lbl("This table holds every contract later on, from small errands to wars.", 8, g.ui.C_DIM, 900))

func _card(d: Dictionary) -> Control:
	var key := str(d.key)
	var col: Color = d.col
	var c := PanelContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_stylebox_override("panel", Page.box(col))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	c.add_child(v)
	var pic := Page.plate(ItemView.new(g, str(d.model), {}, Vector2(200, 130)), col, Vector2(0, 140))
	v.add_child(pic)
	var nm: Label = g.ui.lbl(str(d.name), 16, Color.WHITE)
	nm.add_theme_font_override("font", g.ui.ui_bold)
	v.add_child(nm)
	var ez: Label = Page.chip(g.ui, str(d.ease), col)
	ez.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(ez)
	var tx: Label = g.ui.wrap_lbl(str(d.what), 8, g.ui.C_TEXT, 250)
	tx.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tx)
	v.add_child(g.ui.wrap_lbl(str(d.learn), 8, g.ui.C_DIM, 250))
	v.add_child(g.ui.lbl("Pays %s CR" % g.fmt(pay(g)), 8, g.ui.C_GOLD))
	var b: Button = g.ui.btn("Take this job", func(): choose(key), false, str(d.what), 8)
	b.set_meta("job", key)
	b.custom_minimum_size.y = 38.0
	v.add_child(b)
	return c

func choose(key: String):
	if g.guided.take_job(key):
		close()
