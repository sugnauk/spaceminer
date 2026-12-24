extends RefCounted
## The Fermata: the home ship the Oruun and the Thessil built together, parked
## for good past the belt at Crossroads. Reached as g.fermata. She has no guns
## and no side: anybody may dock.
##
##  * port() gives exchange_dock.gd a dock, so the lane, the approach, the
##    hangar and the launch are the station's own. Inside is
##    stations/home_deck.gd.
##  * She was finished but never alive: the lamp under her arch is dark and
##    nothing flowers in the garden under her glass. Each race's story ends
##    here (tools/content_kin.py) and changes one of the two for good. lamp()
##    and garden() read it off the story flags, so there is nothing to save.
##
## Model: art/voxel/pipeline/home_ship.py (vx_fermata_*). Her ring stands round
## the hull: its lower half is drawn before her and its upper half after.

const ID := "home:fermata"      # as a story's `mother` (careers/story.gd)
const NAME := "Fermata"
const SUB := "Oruun and Thessil home ship"
const SYSTEM := "crossroads"
const LAYOUT := "res://assets/voxel/vx_fermata.json"
const HAILS := ["Fermata harbour to visiting pilot. The lamp is dark, but the door is open. Come in along the lane.",
	"Fermata harbour. You will have seen our lamp, friend. Follow it in.",
	"Fermata harbour to visiting pilot. Imbry says to tell you it is all in flower. Come in along the lane.",
	"Fermata harbour. Lamp lit, garden open. You know the way, friend."]

const OFF := 1700.0            # her middle, past the belt's outer edge
const REACH := 1400.0          # nothing of her is further from her middle
const HALF := Vector2(1950.0, 1050.0)      # room she keeps to herself
const HAIL_R := 3000.0
const ORDER := -1.2e6          # under every ship, over the stations' floors
const AMBER := Color("#ffb347")
const ROSE := Color("#ff6fb0")
const COL := Color("#d9a8ff")  # her name, on the maps too

var g
var map := {}                  # her layout file
var spot := Vector2.INF
var spot_for: Array = []       # the galaxy it was worked out for
var hailed := false

func _init(game):
	g = game

func layout() -> Dictionary:
	if map.is_empty():
		map = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	return map

# ---------------------------------------------------------------- where

func si() -> int:
	return g.db.system_by_key(SYSTEM)

## The planet whose space she is in, or -1 (a dev galaxy without Crossroads).
func wi() -> int:
	var s := si()
	return -1 if s < 0 else int(g.universe.station_planet(s))

func here(at: int) -> bool:
	return at >= 0 and at == wi()

## Past the belt, where she has the most room to herself. Her bow points
## along +x.
func pos() -> Vector2:
	if is_same(spot_for, g.db.systems) and spot != Vector2.INF:
		return spot
	spot_for = g.db.systems
	var at := wi()
	var rg: Dictionary = g.rocks.ring(at)
	var c: Vector2 = rg.c
	var taken: Array = [g.mothers.pos(at, "ship"), g.mothers.pos(at, "base")]
	for s in g.universe.sites(at):
		taken.append(s.p)
	for gt in g.gates.of_system(si()):
		if gt.has("p"):
			taken.append(gt.p)
	for x in g.exchange.spots(at):
		taken.append(x)
	var lm: Dictionary = g.landmarks.of_system(si())
	if not lm.is_empty() and int(lm.wi) == at:
		taken.append(lm.p)
	if at == int(g.gevents.battle_planet(si())):
		taken.append(g.battle.FIELD)
	var bd := -INF
	for i in range(48):
		var p := c + Vector2.from_angle(i * TAU / 48.0) * (float(rg.out) + OFF)
		var d := INF
		for q in taken:
			var r: Vector2 = q - p
			d = minf(d, Vector2(maxf(0.0, absf(r.x - 250.0) - 1700.0), maxf(0.0, absf(r.y) - 700.0)).length())
		if d > bd:
			bd = d
			spot = p.round()
	return spot

## A place for something else in a planet's space, moved off her berth
## (motherships.gd clear_spot() asks).
func clear_spot(at: int, p: Vector2) -> Vector2:
	if not here(at):
		return p
	var r := p - pos()
	if absf(r.x - 250.0) < HALF.x and absf(r.y) < HALF.y:
		return Vector2(p.x, pos().y + (HALF.y if r.y > 0.0 else -HALF.y))
	return p

func bodies(at: int) -> Array:
	if not here(at):
		return []
	var c := pos()
	return layout().solid.map(func(q): return [c + Vector2(q[0], q[1]), float(q[2])])

## As one of g.mothers' ships, for a story that happens aboard ({} without her).
func as_host() -> Dictionary:
	if wi() < 0:
		return {}
	return {"id": ID, "kind": "home", "fac": "oruun", "si": si(), "wi": wi(), "name": "the " + NAME, "sub": SUB, "p": pos()}

# ---------------------------------------------------------- how alive she is

## The Open Song is finished: her lamp burns.
func lamp() -> bool:
	return g.story.flag("song_welcome") or g.story.flag("song_remember") or g.story.flag("song_joke")

## What the garden flowers in: "" (nothing yet), "pink" or "gold".
func garden() -> String:
	if g.story.flag("bloom_gold"):
		return "gold"
	return "pink" if g.story.flag("bloom_pink") else ""

# ---------------------------------------------------------------- docking

func port() -> Dictionary:
	var h: Dictionary = layout().harbour
	var c := pos()
	var door := c + Vector2(h.mouth[0], h.mouth[1])
	var bay := c + Vector2(h.berth[0], h.berth[1])
	return {"k": 1.0, "kind": "fermata", "c": c, "door": door, "entry": door + Vector2(g.exchange.LANE, 0.0), "face": PI,
		"dir": Vector2.RIGHT, "hw": float(h.half) * 0.8, "bay": bay, "piece": bay, "a": 0.0, "cls": ["S", "M", "L", "XL", "X"], "model": "mother", "i": -4}

func ports(at: int) -> Array:
	return [port()] if here(at) else []

func dock_opts() -> Dictionary:
	return {"fermata": true, "label": NAME.to_upper(), "sub": SUB, "region": "free_port"}

# ---------------------------------------------------------------- live

## Every sim step in space (universe.step).
func step(_dt: float):
	if not here(int(g.S.current)):
		hailed = false
		return
	var d: float = (g.S.player as Vector2).distance_to(pos())
	if d > HAIL_R * 1.25:
		hailed = false
	elif d < HAIL_R and not hailed:
		hailed = true
		g.codex.visit_site("fermata")
		g.comms.say(NAME, "CROSSROADS", HAILS[(1 if lamp() else 0) + (2 if garden() != "" else 0)], COL, false)

# ---------------------------------------------------------------- drawing

func _models() -> Array:
	var l := layout()
	var out: Array = l.low + l.hull
	if garden() != "":
		out += l["bloom_gold" if garden() == "gold" else "bloom"]
	return out + l.high + [l["lamp" if lamp() else "lamp_off"]]

## Models to have ready before the ship gets near (core/loader.gd).
func sprite_names(at: int) -> Array:
	return _models().map(func(q): return q[0]) if here(at) else []

func draw_voxel(v, at: int):
	if here(at) and g.drawer.visible(pos(), REACH):
		_draw(v, pos())

func _draw(v, c: Vector2):
	var l := layout()
	var t := float(g.time)
	var k := 0
	for q in _models():
		var p := c + Vector2(q[1], q[2])
		if g.drawer.visible(p, 760.0):
			v.put(str(q[0]), p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, ORDER + k)
		k += 1
	# the harbour: lamps along it
	var mouth := c + Vector2(l.harbour.mouth[0], l.harbour.mouth[1])
	var berth := c + Vector2(l.harbour.berth[0], l.harbour.berth[1])
	if g.drawer.visible(mouth.lerp(berth, 0.5), 500.0):
		for i in range(3):
			for s in [-1.0, 1.0]:
				v.add_light(mouth.lerp(berth, i * 0.5) + Vector2(0, s * float(l.harbour.half)), 50.0, 210.0, AMBER, 0.6)
	# engines asleep: a slow breath, never a burn
	for q in l.engines:
		var p := c + Vector2(q[0], float(q[1]) - float(q[2]) * v.view_tan)
		if g.drawer.visible(p, 200.0):
			g.vworld._defer_fx("halo", [p, float(q[3]) * 2.4, ROSE, 0.26 + 0.08 * sin(t * 0.8 + float(q[1]))])
	var at := c + Vector2(l.light[0], float(l.light[1]) - float(l.light[2]) * v.view_tan)
	if lamp() and g.drawer.visible(at, 700.0):
		var beat := 0.9 + 0.1 * sin(t * 0.7)
		g.vworld._defer_fx("halo", [at, 520.0, AMBER, 0.34 * beat])
		g.vworld._defer_fx("halo", [at, 150.0, Color("#fff0c8"), 0.75 * beat])
		v.add_light(c + Vector2(l.light[0], l.light[1]), float(l.light[2]) + 60.0, 1000.0, AMBER, 0.9 * beat)
	for i in range(l.blink.size()):
		var f := fmod(t + i * 0.8, 3.2)
		var b: Array = l.blink[i]
		var p := c + Vector2(b[0], float(b[1]) - float(b[2]) * v.view_tan)
		if f < 0.7 and g.drawer.visible(p, 40.0):
			g.vworld._defer_fx("halo", [p, 24.0, AMBER, 0.8 * sin(f / 0.7 * PI)])

func draw(dr, at: int):
	if not here(at) or not dr.visible(pos(), REACH):
		return
	if g.zoom < 0.55 or (g.S.player as Vector2).distance_to(pos()) < 2600.0:
		var px := 11 if g.zoom >= 0.55 else int(clampf(10.0 / g.zoom, 10, 64))
		dr.label(pos() + Vector2(0, -980), "THE " + NAME.to_upper(), COL, px)
