extends RefCounted
## The Perihelion from space (`g.casino.space`): where it hangs, its dock and
## what moves round it. Off the belt at the great station of Ember Verge, turned
## away from the star. On the maps from the start: a casino wants to be found.
## Like a station of the old freight line (galaxy/line_yards.gd): port() gives
## stations/exchange_dock.gd a dock, so the lane, the approach, the hangar and
## the launch are a station's own; aboard is stations/casino_deck.gd.
## Model: art/voxel/pipeline/casino_out.py. Nothing is saved.

const NAME := "The Perihelion"
const SUB := "The only casino in the galaxy"
const SYSTEM := "ember"
const MODEL := "vx_casino"
const AT := -PI * 0.5
const HAIL := "Perihelion to visiting captain. The tables are open, the drinks are cold, and nobody will ask where the money comes from."
const SHUT := "Perihelion to the ship on our lane. We know that ship, and we know who flies it. Turn round. Somebody is already on their way to talk to you."
const COL := Color("#ffc46a")    # on the maps too
const RED := Color(1.0, 0.1, 0.12)
const OFF := 1150.0              # its middle, past the belt's outer edge
const REACH := 1100.0            # nothing of it is further from its middle
const HALF := Vector2(1300.0, 800.0)     # room it keeps to itself
const HAIL_R := 2300.0
const ORDER := -1.2e6            # under every ship, over the stations' floors
## [x, y, height, reach, colour, strength], from its middle.
const LIGHTS := [[0, -60, 330, 420, "#ffd08a", 1.5], [0, 190, 240, 330, "#ffc070", 0.9], [0, -420, 300, 460, "#ffc88a", 0.8], [-620, -330, 280, 380, "#ffb870", 0.7], [620, -330, 280, 380, "#ffb870", 0.7],
	[-800, -60, 260, 360, "#ffb870", 0.7], [800, -60, 260, 360, "#ffb870", 0.7], [-500, 300, 260, 330, "#ffc88a", 0.7], [500, 300, 260, 330, "#ffc88a", 0.7],
	[-420, 540, 260, 380, "#ffd9a0", 0.8], [420, 540, 260, 380, "#ffd9a0", 0.8]]
## Guests' ships on the quay: [model, x], and those that come and go.
const GUESTS := [["vx_ship_aurelia", -570.0], ["vx_ship_kestrel", -285.0], ["vx_ship_nomad", 0.0]]
const YACHTS := ["vx_ship_aurelia", "vx_ship_swift", "vx_ship_nomad", "vx_ship_cruiser"]
const FLIGHT := 38.0             # s between two of them on the lane

var g
var map := {}
var spot := Vector2.INF
var spot_for: Array = []
var hailed := false

func _init(game):
	g = game

func clear():
	hailed = false

func layout() -> Dictionary:
	if map.is_empty():
		map = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % MODEL))
	return map

# ---------------------------------------------------------------- where

func si() -> int:
	return int(g.db.system_by_key(SYSTEM))

func wi() -> int:
	return int(g.universe.station_planet(si())) if si() >= 0 else -1

func here(w: int) -> bool:
	return w >= 0 and w == wi()

## Past the belt, near its bearing, with the most room round it and its lane.
func pos() -> Vector2:
	if spot != Vector2.INF and is_same(spot_for, g.db.systems):
		return spot
	spot_for = g.db.systems
	var w := wi()
	var rg: Dictionary = g.rocks.ring(w)
	var c: Vector2 = rg.c
	var taken: Array = [g.mothers.pos(w, "ship"), g.mothers.pos(w, "base")]
	for m in g.dens.here(w) + g.yards.here(w):
		taken.append(m.p)
	for s in g.universe.sites(w):
		taken.append(s.p)
	for x in g.galaxy.exchange_spots(w):
		taken.append(x)
	for gt in g.gates.of_system(si()):
		if gt.has("p"):
			taken.append(gt.p)
	var lm: Dictionary = g.landmarks.of_system(si())
	if not lm.is_empty() and int(lm.wi) == w:
		taken.append(lm.p)
	var bd := -INF
	for i in range(49):
		var p := c + Vector2.from_angle(AT + (i - 24) * 0.08) * (float(rg.out) + OFF)
		var d := INF
		for q in taken:
			var r: Vector2 = q - p
			d = minf(d, Vector2(maxf(0.0, absf(r.x - 250.0) - 1250.0), maxf(0.0, absf(r.y) - 650.0)).length())
		d = minf(d, 1500.0) - absf(i - 24) * 4.0
		if d > bd:
			bd = d
			spot = p.round()
	return spot

## Moved out of its berth, for whatever a job puts in this sky (motherships.gd clear_spot() asks).
func clear_spot(w: int, p: Vector2) -> Vector2:
	if here(w):
		var r := p - pos()
		if absf(r.x - 250.0) < HALF.x and absf(r.y) < HALF.y:
			return Vector2(p.x, pos().y + (HALF.y if r.y > 0.0 else -HALF.y))
	return p

func bodies(w: int) -> Array:
	return layout().solid.map(func(q): return [pos() + Vector2(q[0], q[1]), float(q[2])]) if here(w) else []

# ---------------------------------------------------------------- docking

func ports(w: int) -> Array:
	if not here(w):
		return []
	var h: Dictionary = layout().harbour
	var door := pos() + Vector2(h.mouth[0], h.mouth[1])
	var bay := pos() + Vector2(h.berth[0], h.berth[1])
	return [{"k": 1.0, "kind": "casino", "casino": true, "c": pos(), "door": door, "entry": door + Vector2(g.exchange.LANE, 0.0), "face": PI,
		"dir": Vector2.RIGHT, "hw": float(h.half) * 0.8, "bay": bay, "piece": bay, "a": 0.0, "cls": ["S", "M", "L", "XL", "X"], "model": "casino", "i": -6}]

func dock_opts() -> Dictionary:
	return {"casino": true, "label": NAME.to_upper(), "sub": SUB}

# ---------------------------------------------------------------- live

func step(_dt: float):
	if not here(int(g.S.current)):
		return
	var d := (g.S.player as Vector2).distance_to(pos())
	if d > HAIL_R * 1.4:
		hailed = false
	elif d < HAIL_R and not hailed:
		hailed = true
		g.comms.say("Front desk", NAME.to_upper(), HAIL if g.bigjob.refusal() == "" else SHUT, COL)

# ---------------------------------------------------------------- drawing

func sprite_names(w: int) -> Array:
	return range(int(layout().pieces)).map(func(k): return "%s_%d" % [MODEL, k]) if here(w) else []

func draw_voxel(v, w: int):
	if here(w) and g.drawer.visible(pos(), REACH + g.exchange.LANE * 4.0):
		_draw(v)

func _halo(v, p: Vector2, z: float, r: float, col: Color, a: float):
	g.vworld._defer_fx("halo", [p - Vector2(0, z * v.view_tan), r, col, a])

func _draw(v):
	var c := pos()
	var l := layout()
	var h: Dictionary = l.harbour
	var deck := float(h.deck)
	var n := int(l.pieces)
	var t := float(g.time)
	for k in range(n):
		var p := c + Vector2((k - (n - 1) * 0.5) * float(l.piece), 0.0)
		if g.drawer.visible(p, 760.0):
			v.put("%s_%d" % [MODEL, k], p, 0.0, 1.0, Color(0, 0, 0, 1), -deck, ORDER + k)
	for q in LIGHTS:
		var p := c + Vector2(q[0], q[1])
		if g.drawer.visible(p, float(q[3])):
			v.add_light(p, float(q[2]), float(q[3]), Color(str(q[4])), float(q[5]))
	var row := float(h.berth[1])
	for q in GUESTS:
		var p := c + Vector2(float(q[1]), row)
		if g.drawer.visible(p, 160.0):
			v.put(str(q[0]), p, -PI * 0.5, g.traffic.scale_of(str(q[0])), v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), 2.0, ORDER + 100.0)
	for i in range(l.blink.size()):      # red lamps on its highest points, slow and never together
		var f := fmod(t + i * 0.71, 4.2)
		var b: Array = l.blink[i]
		var p := c + Vector2(b[0], b[1])
		if f < 0.9 and g.drawer.visible(p, 200.0):
			_halo(v, p, float(b[2]) - deck, 16.0, RED, 0.75 * sin(f / 0.9 * PI))
	# guests come in along the arms and leave again, clear of the way that is yours
	var door := c + Vector2(h.mouth[0], h.mouth[1])
	for k in range(2):
		var f := fmod(t / FLIGHT + k * 0.5, 1.0)
		var u := f if k == 1 else 1.0 - f
		var p := door + Vector2(300.0 + u * u * 5200.0, (300.0 if k == 1 else -360.0) * smoothstep(0.0, 0.12, u))
		if u > 0.02 and g.drawer.visible(p, 120.0):
			var yacht: String = YACHTS[(int(t / FLIGHT + k * 0.5) + k) % YACHTS.size()]
			v.put(yacht, p, 0.0 if k == 1 else PI, g.traffic.scale_of(yacht), Color(0, 0, 0, 1), 0.0, p.y)

func draw(dr, w: int):
	if not here(w) or not dr.visible(pos(), REACH):
		return
	if g.zoom < 0.55 or (g.S.player as Vector2).distance_to(pos()) < 2100.0:
		var px := 11 if g.zoom >= 0.55 else int(clampf(10.0 / g.zoom, 10, 64))
		dr.label(pos() + Vector2(0, -900), NAME.to_upper(), COL, px)
