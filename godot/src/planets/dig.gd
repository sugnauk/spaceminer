extends RefCounted
## A bone dig: the landing job the museum's curator sends you on
## (careers/museum.gd make(); ground.gd SURFACE_TYPES.dig). The ground radar
## shows PITS places where something big lies under the ground. Stand still at
## one to dig: it opens layer by layer, and what is dug stays dug if an animal
## drives you off. One holds the bone; the others hold small fossils your
## museum hasn't got, or only stones, and tell you where the echo is stronger.
##
## The surface scene keeps it in `survey`: it answers the same calls as
## planets/survey.gd. m.got keeps the pits already dug.

const T := 24.0
const PITS := 3
const NEAR := 46.0
const DIG_T := 5.0                 # s to open a pit
const LAYERS := 3                  # models vx_mu_pit_0 (a marked spot) to _3 (open)
const COL := Color("#ffcf7a")
const AWAY := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
const SOUNDS := ["Loose earth", "Packed clay", "Something hard"]

var sc
var bone: String
var marks: Array = []              # {label, p, t, done, bone: bool, k: what came out of it}
var rng := RandomNumberGenerator.new()

func _init(scene):
	sc = scene
	bone = str(sc.contract.dig.bone)
	rng.seed = int(sc.contract.get("seed", 1))
	var got: Array = sc.contract.get("got", [])
	var right := rng.randi() % PITS
	for i in range(PITS):
		var lb := "Echo %s" % ["A", "B", "C"][i]
		marks.append({"label": lb, "p": _spread(420.0), "t": DIG_T if lb in got else 0.0, "done": lb in got, "bone": i == right, "k": ""})

## Open ground away from the ship and from the other pits.
func _spread(clear: float) -> Vector2:
	var best := Vector2.ZERO
	var bd := -1.0
	for i in range(14):
		var p: Vector2 = sc.fauna._spot(clear)
		if p == Vector2.ZERO:
			continue
		var d := 800.0
		for m in marks:
			d = minf(d, p.distance_to(m.p))
		if d > bd:
			bd = d
			best = p
	return best if best != Vector2.ZERO else sc._free_spot(sc.map.focus)

func pit() -> Dictionary:
	return marks.filter(func(m): return m.bone)[0]

func left() -> Array:
	return marks.filter(func(m): return not m.done)

func reach(_m: Dictionary) -> float:
	return NEAR

static func way(from: Vector2, to: Vector2) -> String:
	return AWAY[posmod(roundi((to - from).angle() / (PI / 4)), 8)]

## Keeps the objective marker on the nearest pit still to dig.
func check() -> bool:
	var best := INF
	for m in left():
		var d: float = (m.p as Vector2).distance_to(sc.player.p)
		if d < best:
			best = d
			sc.objective.p = m.p
	return bool(pit().done)

func text() -> String:
	var d: Vector2 = sc.objective.p - sc.player.p
	return "Find the %s: %d of %d echoes left. Nearest %d m %s" % [sc.g.museum.name_of("bones", bone).to_lower(), left().size(), PITS, int(d.length() / 10.0), way(sc.player.p, sc.objective.p)]

func in_reach() -> Dictionary:
	for m in left():
		if (m.p as Vector2).distance_to(sc.player.p) < NEAR:
			return m
	return {}

func layer(m: Dictionary) -> int:
	return clampi(int(float(m.t) / DIG_T * LAYERS), 0, LAYERS)

func prompt(m: Dictionary, working: bool) -> String:
	if working:
		return "%s... %d%%" % [SOUNDS[mini(layer(m), LAYERS - 1)], int(100.0 * float(m.t) / DIG_T)]
	return sc.g.controls.prompt("interact") + (" Dig here" if float(m.t) <= 0.0 else " Dig on")

## surface.step_work: true once the pit is open.
func work(m: Dictionary, dt: float) -> bool:
	var was := layer(m)
	m.t = minf(DIG_T, float(m.t) + dt)
	if layer(m) != was:
		sc.g.audio.play("crunch", Vector2.ZERO, -8.0)
	if float(m.t) < DIG_T:
		return false
	m.done = true
	sc.contract.got = sc.contract.get("got", []) + [str(m.label)]
	if m.bone:
		sc.g.audio.play("contract", Vector2.ZERO)
		sc.g.notify("That's it: the %s. The loader is bringing it to your ship" % sc.g.museum.name_of("bones", bone).to_lower(), COL)
		return true
	sc.g.audio.play("collect", Vector2.ZERO)
	var hint := "The echo is stronger to the %s" % way(m.p, pit().p) if not pit().done else ""
	for k in sc.g.museum.FOSSILS:
		if not sc.g.museum.has("fossils", k):
			sc.g.museum.add("fossils", k, int(sc.contract.wi))
			m.k = k
			sc.g.notify("A fossil: %s%s" % [str(sc.g.museum.FOSSILS[k].name).to_lower(), ". " + hint if hint != "" else ""], COL)
			return true
	sc.g.notify("Only stones here" + (". " + hint if hint != "" else ""), COL)
	return true

func draw(v):
	for m in marks:
		if not sc.visible_at(m.p, 90.0):
			continue
		var gz: float = sc.ground_lift(m.p)
		v.put("vx_mu_pit_%d" % layer(m), m.p, 0.0, 1.0, Color(0, 0, 0, 1), gz, m.p.y - 26.0)
		if layer(m) >= 2 and m.bone:
			v.add_light(m.p + Vector2(0, 16), gz + 40.0, 110.0, Color(1.0, 0.9, 0.74), 0.7)      # your lamp on it
			v.put("vx_mu_dug_" + bone, m.p, 0.0, _size(v), Color(0, 0, 0, 1), gz + 1.0, m.p.y - 20.0)
		elif str(m.k) != "":
			v.put("vx_mu_dug_" + str(m.k), m.p, 0.0, 1.0, Color(0, 0, 0, 1), gz - 1.0, m.p.y - 20.0)
		if not m.done:
			v.add_light(m.p, gz + 16.0, 80.0, COL, 0.5 + 0.25 * sin(sc.t * 4.0))

## Every bone fits the pit it is in.
func _size(v) -> float:
	var s = v.sprite("vx_mu_dug_" + bone)
	return minf(1.0, 34.0 * v.VOXEL / maxf(1.0, v.dims(s).x)) if s != null else 1.0

## The radar's rings over a pit nobody has opened, and how far you have got.
func draw_fx(ci: CanvasItem, vt: float):
	for m in left():
		if not sc.visible_at(m.p, 90.0):
			continue
		var c: Vector2 = m.p - Vector2(0, sc.ground_lift(m.p) * vt)
		for i in range(2):
			var k := fposmod(sc.t * 0.45 + i * 0.5, 1.0)
			ci.draw_arc(c, 14.0 + 34.0 * k, 0, TAU, 40, Color(COL, 0.5 * (1.0 - k)), 1.2)
		if float(m.t) > 0.0:
			ci.draw_arc(c, 30.0, -PI / 2, -PI / 2 + TAU * float(m.t) / DIG_T, 36, COL, 2.4)
