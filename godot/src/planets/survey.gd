extends RefCounted
## Field survey: a landing job where you record what lives at a place instead
## of shooting it (ground.gd SURFACE_TYPES.survey; story.gd puts clues in).
## Walk up to each marked plant, animal or clue and hold still while your
## wristlink records it. Animals bolt if you crowd them, so record those from
## a distance; hunters won't wait for you to finish.
##
## m.survey = {plants, animals, clues: [[label, model, what you learn]], visit}
## `visit`: a named hunter that shows itself at the last clue, looks you over
## and leaves. m.got keeps the labels already recorded.

const Hunting := preload("res://src/planets/hunting.gd")
const Quiet := preload("res://src/planets/quiet_life.gd")
const T := 24.0
const NEAR := 46.0
const NEAR_BEAST := 185.0          # further off than any animal bolts
const SCAN_T := 2.6
const COL := Color("#7fffd0")
const PLANTS := {"birch": "Birch", "acacia": "Flat-top acacia", "dead": "Bare snagwood", "willow": "Marsh willow", "palm": "Dune palm", "jungle": "Canopy giant",
	"bamboo": "Giant bamboo", "cactus": "Column cactus", "yucca": "Yucca", "ironwood": "Ironwood", "ember": "Embertree", "shroom": "Parasol cap", "spore": "Spore tree",
	"snowpine": "Snow pine", "crystal": "Crystal stand", "lumen": "Lumen tree", "bloom": "Meadow bloom", "tallgrass": "Tall grass", "fern": "Shade fern", "heath": "Heath",
	"reeds": "Reeds", "thorn": "Thornbush", "agave": "Agave", "broad": "Broadleaf", "basket": "Basket plant", "tubes": "Tube plant", "shards": "Glass shards", "lichen": "Lichen",
	"tree_0": "Roundleaf", "tree_1": "Hill pine", "bush": "Scrub bush", "log": "Fallen log", "stump": "Old stump"}

var sc
var terms: Dictionary
var marks: Array = []              # {label, p, t, done, kind: plant | animal | clue, a (the animal), note, nm}
var rng := RandomNumberGenerator.new()

func _init(scene):
	sc = scene
	terms = sc.contract.survey
	rng.seed = int(sc.site.get("seed", 1)) ^ 0x51ab
	var got: Array = sc.contract.get("got", [])
	for c in terms.get("clues", []):
		marks.append({"label": str(c[0]), "nm": str(c[1]), "note": str(c[2]), "kind": "clue", "p": _spread(420.0)})
	_plants(int(terms.get("plants", 0)))
	_animals(int(terms.get("animals", 0)))
	for m in marks:
		m.t = 0.0
		m.done = str(m.label) in got

static func roll(tier: int) -> Dictionary:
	return {"plants": 2 + (tier + 1) / 2, "animals": 1 + tier / 2}

## Open ground away from the ship and from the other marks.
func _spread(clear: float) -> Vector2:
	var best := Vector2.ZERO
	var bd := -1.0
	for k in range(12):
		var p: Vector2 = sc.fauna._spot(clear)
		if p == Vector2.ZERO:
			continue
		var d := INF
		for m in marks:
			d = minf(d, p.distance_to(m.p))
		if minf(d, 700.0) > bd:
			bd = minf(d, 700.0)
			best = p
	return best if best != Vector2.ZERO else sc._free_spot(sc.map.focus)

static func plant_name(nm: String) -> String:
	var k := nm.trim_prefix("vx_fl_").trim_prefix("vx_ter_")
	for cut in ["_v2", "_v3"]:
		k = k.trim_suffix(cut)
	return str(PLANTS.get(k, ""))

## One of each kind that grows here, spread out.
func _plants(n: int):
	var list: Array = (sc.map.get("flora", []) as Array).filter(func(e): return plant_name(str(e[0])) != "" and (e[1] as Vector2).distance_to(sc.ramp_p) > 260.0)
	var seen := {}
	for k in range(200):
		if n <= 0 or list.is_empty():
			break
		var e: Array = list[rng.randi() % list.size()]
		var nm := plant_name(str(e[0]))
		var again := seen.has(nm)
		if again and k < 120:
			continue
		if marks.any(func(m): return (m.p as Vector2).distance_to(e[1]) < 260.0):
			continue
		var lb := nm + (" (second stand)" if again else "")
		if marks.any(func(m): return m.label == lb):
			continue
		seen[nm] = true
		marks.append({"label": lb, "p": e[1], "kind": "plant", "note": ""})
		n -= 1
	# bare rock grows nothing: take the ground itself
	for i in range(n):
		marks.append({"label": "Ground sample %d" % (i + 1), "p": _spread(260.0), "kind": "plant", "note": ""})

func _animals(n: int):
	var pool: Array = sc.fauna.beasts.filter(func(a): return Hunting.GAME.has(a.kind) and not a.kind in sc.fauna.FLIERS and not a.has("float") and Quiet.WAY.get(a.kind, "") != "climb")      # one you can walk up to
	var seen := {}
	for a in pool:
		if n <= 0:
			return
		if seen.has(a.kind):
			continue
		seen[a.kind] = true
		marks.append({"label": str(Hunting.GAME[a.kind][0]), "p": a.p, "a": a, "kind": "animal", "note": ""})
		n -= 1

func left() -> Array:
	return marks.filter(func(m): return not m.done)

func reach(m: Dictionary) -> float:
	return NEAR_BEAST if m.kind == "animal" else NEAR

## Follows the animals and keeps the objective marker on the nearest mark.
func check() -> bool:
	var best := INF
	for m in marks:
		if m.has("a"):
			m.p = m.a.p
			if not m.done and not sc.fauna.beasts.any(func(b): return is_same(b, m.a)):
				_replace(m)           # shot or eaten: another of its kind will do
		if not m.done and m.p.distance_to(sc.player.p) < best:
			best = m.p.distance_to(sc.player.p)
			sc.objective.p = m.p
	return left().is_empty()

func _replace(m: Dictionary):
	for b in sc.fauna.beasts:
		if b.kind == m.a.kind:
			m.a = b
			return
	m.done = true

func text() -> String:
	var l := left()
	var d: Vector2 = sc.objective.p - sc.player.p
	return "Record what lives here: %d of %d. Nearest %d m %s" % [marks.size() - l.size(), marks.size(), int(d.length() / 10.0),
		["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(d.angle() / (PI / 4)), 8)]]

## The mark you can record from here, or {}.
func in_reach() -> Dictionary:
	var best := {}
	var bd := INF
	for m in left():
		var d: float = m.p.distance_to(sc.player.p)
		if d < reach(m) and d < bd:
			bd = d
			best = m
	return best

func prompt(m: Dictionary, working: bool) -> String:
	if working:
		return "Recording... %d%%" % int(100.0 * float(m.t) / SCAN_T)
	return sc.g.controls.prompt("interact") + " Record: %s" % str(m.label)

## surface.step_work: true once it is recorded.
func work(m: Dictionary, dt: float) -> bool:
	m.t = float(m.t) + dt
	if float(m.t) < SCAN_T:
		return false
	m.done = true
	sc.contract.got = sc.contract.get("got", []) + [str(m.label)]
	sc.g.audio.play("collect", Vector2.ZERO)
	sc.g.notify("Recorded: %s%s" % [str(m.label), ". " + str(m.note) if str(m.note) != "" else ""], COL)
	if left().is_empty() and str(terms.get("visit", "")) != "" and sc.fauna.hunt != null:
		sc.fauna.hunt.visit(str(terms.visit))
	return true

func draw(v):
	for m in marks:
		var gz: float = sc.ground_lift(m.p)
		if m.has("nm") and sc.visible_at(m.p, 60.0):
			v.put(str(m.nm), m.p, 0.6, 1.0, Color(0, 0, 0, 1), gz, m.p.y)
		if not m.done and sc.visible_at(m.p, 60.0):
			v.add_light(m.p, gz + 16.0, 70.0, COL, 0.55 + 0.3 * sin(sc.t * 4.0))

## The recorder's sweep across what you are recording.
func draw_fx(ci: CanvasItem, vt: float):
	for m in left():
		if not sc.visible_at(m.p, 60.0):
			continue
		var c: Vector2 = m.p - Vector2(0, sc.ground_lift(m.p) * vt)
		var on: bool = float(m.t) > 0.0 and not sc.work.is_empty() and is_same(sc.work.ref, m)
		ci.draw_arc(c, 20.0, 0, TAU, 28, Color(COL, 0.75 if on else 0.35), 1.2)
		if on:
			var y := -18.0 + 22.0 * absf(sin(sc.t * 3.0))
			ci.draw_line(c + Vector2(-17, y), c + Vector2(17, y), Color(COL, 0.9), 1.4)
			ci.draw_arc(c, 24.0, -PI / 2, -PI / 2 + TAU * float(m.t) / SCAN_T, 28, COL, 2.4)
