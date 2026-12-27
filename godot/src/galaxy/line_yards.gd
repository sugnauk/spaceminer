extends RefCounted
## The old freight line's stations in space, to see and to dock at. Reached as
## g.yards; which are open, and what that brings, is old_line.gd (g.line).
##
##  * A row in PLACES is a station: its model (art/voxel/pipeline/
##    line_stations.py, one dark and one lit), the bearing it hangs at, its
##    lamps and the ships at work in it.
##  * Shut, it drifts dark and has no dock. Open, port() gives exchange_dock.gd
##    one, so the lane, the approach, the hangar and the launch are a station's
##    own.
##  * Only the model that shows is loaded: each is about 40 MB of graphics
##    memory, so never ask for both.
##
## Nothing is saved: it all follows from what is open.

const PLACES := {
	"works": {"sub": "Repair yard of the old freight line", "at": PI * 0.5,
		"hail": "The Works to visiting pilot. Doors are open and the kettle's on. Come in along the lane.",
		"dead": "Automatic beacon. This yard is closed. Please return in the morning.",
		# [x, y, height, reach, colour, strength], from its middle
		"lights": [[-678, 102, 120, 420, "#ff7a2a", 1.7], [-440, 126, 110, 250, "#ffd9a0", 0.8], [-230, 126, 110, 250, "#ffd9a0", 0.8], [-30, 126, 110, 250, "#ffd9a0", 0.8], [180, 126, 110, 250, "#ffd9a0", 0.8], [400, 126, 110, 250, "#ffd9a0", 0.8],
			[-340, -90, 130, 260, "#bfe0ff", 0.5], [-40, -90, 130, 260, "#bfe0ff", 0.5], [240, -90, 130, 260, "#bfe0ff", 0.5]],
		"dark": [[-678, 102, 90, 300, "#ff5a2a", 0.5], [-330, 126, 80, 230, "#ff2a30", 0.8], [90, 126, 80, 230, "#ff2a30", 0.8]],
		# welding on the ship in the slip: [x, y, height]
		"sparks": [[-150, 96, 92], [20, 160, 80]],
		"ember": [-678, 102, 100],
		"berthed": ["vx_ship_leviathan", -60.0, 12.0]},
	"trade": {"sub": "Ore terminal of the old freight line", "at": PI * 0.5,
		"hail": "The Trade House to visiting pilot. You are expected. You were expected thirty years ago, but never mind. Come in along the lane.",
		"dead": "Automatic beacon. This terminal is closed for counting. Please return in the morning.",
		"lights": [[-480, -40, 150, 330, "#ffd9a0", 1.0], [-170, 0, 150, 260, "#ffd9a0", 0.7], [130, 0, 150, 260, "#ffd9a0", 0.7], [430, -20, 150, 240, "#ffd9a0", 0.7],
			[-174, 180, 120, 240, "#bfe0ff", 0.6], [6, 180, 120, 240, "#bfe0ff", 0.6], [186, 180, 120, 240, "#bfe0ff", 0.6], [336, 180, 120, 240, "#bfe0ff", 0.6], [-470, 230, 110, 260, "#bfe0ff", 0.5]],
		"dark": [[-480, -40, 110, 280, "#ff2a30", 0.8], [-20, 160, 90, 240, "#ff2a30", 0.8], [330, 60, 110, 240, "#ff2a30", 0.7]],
		# ore running out of the arms: [x, y, height it leaves, height it lands]
		"pour": [[-174, 147, 78, 50], [6, 147, 78, 50]],
		"berthed": ["vx_ship_leviathan", -60.0, 12.0]},
	"gate": {"sub": "Harbour of refuge of the old freight line", "at": PI * 0.5,
		"hail": "Gatehouse to visiting pilot. If you're bleeding, berth one. If you're only bored, also berth one. Come in along the lane.",
		"dead": "Automatic beacon. The harbour light is out. Do not follow the harbour light.",
		"lights": [[426, -144, 230, 620, "#ffe2a0", 1.9], [-365, 18, 170, 320, "#bfe0ff", 0.7], [-54, -267, 130, 280, "#e8fff4", 1.0], [132, -270, 110, 180, "#8affc0", 0.8],
			[-123, 270, 120, 200, "#ffd9a0", 0.7], [3, 270, 120, 200, "#ffd9a0", 0.7], [129, 270, 120, 200, "#ffd9a0", 0.7], [426, 180, 140, 230, "#bfe0ff", 0.6], [150, 18, 130, 260, "#ffd9a0", 0.6]],
		"dark": [[-365, 18, 120, 300, "#ff2a30", 0.8], [-54, -267, 100, 240, "#ff2a30", 0.7], [426, 180, 110, 240, "#ff2a30", 0.7]],
		# the harbour light: [x, y, height, how far its beam falls]
		"lamp": [426, -144, 200, 900.0],
		"berthed": ["vx_ship_kingfisher", -60.0, 12.0], "moored": ["vx_ship_swift", 426.0, 180.0, 98.0]},
}
const HAULER := "vx_unit_freighter"      # the line's own robots fly these
const FLIGHT := 46.0           # s between two of them on the lane
const OFF := 1000.0            # its middle, past the belt's outer edge
const REACH := 960.0           # nothing of it is further from its middle
const HALF := Vector2(1150.0, 700.0)     # room it keeps to itself
const HAIL_R := 2200.0
const ORDER := -1.2e6          # under every ship, over the stations' floors
const COL := Color("#6fb4ff")  # the company's blue, on the maps too
const RED := Color(1.0, 0.1, 0.12)

var g
var maps := {}
var spots := {}                # id -> position
var spots_for: Array = []
var hailed := {}

func _init(game):
	g = game

func clear():
	hailed.clear()

func layout(model: String) -> Dictionary:
	if not maps.has(model):
		maps[model] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % model))
	return maps[model]

func model(id: String) -> String:
	return "vx_line_%s_%s" % [id, "open" if g.line.open(id) else "shut"]

# ---------------------------------------------------------------- where

func wi_of(id: String) -> int:
	var si: int = g.line.si_of(id)
	return int(g.universe.station_planet(si)) if si >= 0 else -1

func one(id: String) -> Dictionary:
	if not PLACES.has(id) or wi_of(id) < 0:
		return {}
	return {"id": id, "name": str(g.line.STATIONS[id].name), "sub": str(PLACES[id].sub), "si": int(g.line.si_of(id)), "wi": wi_of(id), "model": model(id), "open": g.line.open(id)}

func in_system(si: int) -> Array:
	return PLACES.keys().filter(func(id): return int(g.line.si_of(id)) == si).map(one).filter(func(m): return not m.is_empty())

## The ones in a planet's space, with their position (p).
func here(wi: int) -> Array:
	var out: Array = []
	for id in PLACES:
		if wi >= 0 and wi_of(id) == wi:
			out.append(one(id).merged({"p": pos(id)}))
	return out

## Past the belt, near its bearing, with the most room round it and its lane.
func pos(id: String) -> Vector2:
	if not is_same(spots_for, g.db.systems):
		spots = {}
		spots_for = g.db.systems
	if spots.has(id):
		return spots[id]
	var wi := wi_of(id)
	var si: int = g.line.si_of(id)
	var rg: Dictionary = g.rocks.ring(wi)
	var c: Vector2 = rg.c
	var taken: Array = [g.mothers.pos(wi, "ship"), g.mothers.pos(wi, "base")]
	for m in g.dens.here(wi):
		taken.append(m.p)
	for s in g.universe.sites(wi):
		taken.append(s.p)
	for x in g.galaxy.exchange_spots(wi):          # (not g.exchange: time away is caught up before it exists)
		taken.append(x)
	for gt in g.gates.of_system(si):
		if gt.has("p"):
			taken.append(gt.p)
	var lm: Dictionary = g.landmarks.of_system(si)
	if not lm.is_empty() and int(lm.wi) == wi:
		taken.append(lm.p)
	var best := c
	var bd := -INF
	for i in range(49):
		var p := c + Vector2.from_angle(float(PLACES[id].at) + (i - 24) * 0.08) * (float(rg.out) + OFF)
		var d := INF
		for q in taken:
			var r: Vector2 = q - p
			d = minf(d, Vector2(maxf(0.0, absf(r.x - 250.0) - 1100.0), maxf(0.0, absf(r.y) - 550.0)).length())
		d = minf(d, 1500.0) - absf(i - 24) * 4.0
		if d > bd:
			bd = d
			best = p
	spots[id] = best.round()
	return spots[id]

## Moved out of its berth, for whatever a job puts in this sky
## (motherships.gd clear_spot() asks).
func clear_spot(wi: int, p: Vector2) -> Vector2:
	for m in here(wi):
		var r: Vector2 = p - (m.p as Vector2)
		if absf(r.x - 250.0) < HALF.x and absf(r.y) < HALF.y:
			return Vector2(p.x, float(m.p.y) + (HALF.y if r.y > 0.0 else -HALF.y))
	return p

func bodies(wi: int) -> Array:
	var out: Array = []
	for m in here(wi):
		for q in layout(str(m.model)).solid:
			out.append([(m.p as Vector2) + Vector2(q[0], q[1]), float(q[2])])
	return out

# ---------------------------------------------------------------- docking

func port(m: Dictionary) -> Dictionary:
	var h: Dictionary = layout(str(m.model)).harbour
	var door: Vector2 = m.p + Vector2(h.mouth[0], h.mouth[1])
	var bay: Vector2 = m.p + Vector2(h.berth[0], h.berth[1])
	return {"k": 1.0, "kind": "line", "line": str(m.id), "c": m.p, "door": door, "entry": door + Vector2(g.exchange.LANE, 0.0), "face": PI,
		"dir": Vector2.RIGHT, "hw": float(h.half) * 0.8, "bay": bay, "piece": bay, "a": 0.0, "cls": ["S", "M", "L", "XL", "X"], "model": "lair", "i": -5}

## A dark station has no dock.
func ports(wi: int) -> Array:
	return here(wi).filter(func(m): return m.open).map(port)

func dock_opts(id: String) -> Dictionary:
	return {"line": id, "label": str(g.line.STATIONS[id].name).to_upper(), "sub": str(PLACES[id].sub)}

# ---------------------------------------------------------------- live

func step(_dt: float):
	var me: Vector2 = g.S.player
	for m in here(int(g.S.current)):
		var id := str(m.id)
		var d := me.distance_to(m.p)
		if d > HAIL_R * 1.4:
			hailed.erase(id)
		elif d < HAIL_R and hailed.get(id) != m.open:
			hailed[id] = m.open
			if m.open:
				g.comms.say(str(g.line.STATIONS[id].runs), str(m.name).to_upper(), str(PLACES[id].hail), COL)
			else:
				g.comms.say(str(m.name), "RECORDED MESSAGE", str(PLACES[id].dead), COL)

# ---------------------------------------------------------------- drawing

func sprite_names(wi: int) -> Array:
	var out: Array = []
	for m in here(wi):
		for k in range(int(layout(str(m.model)).pieces)):
			out.append("%s_%d" % [m.model, k])
	return out

func draw_voxel(v, wi: int):
	for m in here(wi):
		if g.drawer.visible(m.p, REACH + g.exchange.LANE * 4.0):
			_draw(v, m)

func _halo(v, p: Vector2, z: float, r: float, col: Color, a: float):
	g.vworld._defer_fx("halo", [p - Vector2(0, z * v.view_tan), r, col, a])

func _draw(v, m: Dictionary):
	var d: Dictionary = PLACES[m.id]
	var c: Vector2 = m.p
	var l := layout(str(m.model))
	var h: Dictionary = l.harbour
	var deck := float(h.deck)
	var n := int(l.pieces)
	var t := float(g.time)
	for k in range(n):
		var p := c + Vector2((k - (n - 1) * 0.5) * float(l.piece), 0.0)
		if g.drawer.visible(p, 620.0):
			v.put("%s_%d" % [m.model, k], p, 0.0, 1.0, Color(0, 0, 0, 1), -deck, ORDER + k)
	var i := 0
	for q in d.lights if m.open else d.dark:
		i += 1
		var p := c + Vector2(q[0], q[1])
		if g.drawer.visible(p, float(q[3])):
			# dark, its last lamps come and go; lit, only the first (a forge) breathes
			var fl: float = 0.35 + 0.65 * absf(sin(t * 0.7 + i * 1.9)) if not m.open else (0.88 + 0.12 * sin(t * 2.3) * sin(t * 1.1) if i == 1 else 1.0)
			v.add_light(p, float(q[2]), float(q[3]), Color(str(q[4])), float(q[5]) * fl)
	if m.open:
		_at_work(v, d, c, deck, h, t)
	# red lamps on its highest points, slow and never together
	for b_i in range(l.blink.size()):
		var f := fmod(t + b_i * 0.71, 4.2 if m.open else 9.0)
		var b: Array = l.blink[b_i]
		var p := c + Vector2(b[0], b[1])
		if f < 0.9 and g.drawer.visible(p, 200.0) and (m.open or b_i % 3 == 0):
			_halo(v, p, float(b[2]) - deck, 16.0, RED, 0.75 * sin(f / 0.9 * PI))

func _at_work(v, d: Dictionary, c: Vector2, deck: float, h: Dictionary, t: float):
	# a ship in the slip, and the welders on it
	var row := float(h.berth[1])
	var q: Array = d.berthed
	var bp := c + Vector2(float(q[1]), row)
	if g.drawer.visible(bp, 200.0):
		v.put(str(q[0]), bp, PI, g.traffic.scale_of(str(q[0])), v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), float(q[2]), ORDER + 100.0)
	for j in range(d.get("sparks", []).size()):
		var s: Array = d.sparks[j]
		var p := c + Vector2(s[0], s[1])
		if fmod(t * 0.21 + j * 0.43, 1.0) < 0.6 and g.drawer.visible(p, 90.0):
			var f := 0.55 + 0.45 * sin(t * 47.0 + j * 5.0) * sin(t * 31.0)
			v.add_light(p, float(s[2]) + 10.0, 130.0, Color("#bfe0ff"), 1.5 * f)
			_halo(v, p, float(s[2]) - deck, 12.0 + 8.0 * f, Color(0.75, 0.88, 1.0), 0.9 * f)
			for k in range(4):
				var u := fmod(t * 1.9 + k * 0.27 + j * 0.13, 1.0)
				_halo(v, p + Vector2((k - 1.5) * 24.0 * u, 46.0 * u * u - 12.0 * u), float(s[2]) - deck, 3.5, Color(1.0, 0.7, 0.35), 0.9 * (1.0 - u))
	for j in range(d.get("pour", []).size()):
		var s: Array = d.pour[j]
		var p := c + Vector2(s[0], s[1])
		if fmod(t * 0.09 + j * 0.37, 1.0) < 0.7 and g.drawer.visible(p, 90.0):
			for k in range(9):
				var u := fmod(t * 1.3 + k / 9.0, 1.0)
				_halo(v, p + Vector2(sin(k * 7.3) * 5.0, 0.0), lerpf(float(s[2]), float(s[3]), u * u) - deck, 5.0, Color("#c8703a").lerp(Color("#8a4a2c"), float(k % 3) * 0.4), 0.85)
			_halo(v, p, float(s[3]) - deck, 20.0, Color(0.62, 0.45, 0.34), 0.28)
	if d.has("moored"):
		var s: Array = d.moored
		var p := c + Vector2(s[1], s[2])
		if g.drawer.visible(p, 160.0):
			v.put(str(s[0]), p, PI, g.traffic.scale_of(str(s[0])), v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), float(s[3]) - deck, ORDER + 100.0)
	if d.has("lamp"):
		var s: Array = d.lamp
		var p := c + Vector2(s[0], s[1])
		var f := Vector2.from_angle(t * 0.35)
		_halo(v, p, float(s[2]) - deck, 62.0 + 26.0 * maxf(0.0, f.y), Color("#ffe2a0"), 0.55)
		for k in range(24):                  # its two beams, swept round, thinner as they go
			var u := (k + 0.6) / 24.0
			for side in [1.0, -1.0]:
				var b: Vector2 = p + f * side * float(s[3]) * u
				if g.drawer.visible(b, 200.0):
					_halo(v, b, float(s[2]) - deck, 40.0 + 60.0 * u, Color("#ffe8b8"), 0.12 * (1.0 - u))
	# heat over the forge
	var e: Array = d.get("ember", [0, 0, 0])
	var ep := c + Vector2(e[0], e[1])
	if d.has("ember") and g.drawer.visible(ep, 260.0):
		for j in range(6):
			var f := fmod(t * 0.13 + j * 0.171, 1.0)
			_halo(v, ep + Vector2(sin(j * 2.1 + t * 0.4) * 26.0 + f * 30.0, 0.0), float(e[2]) - deck + f * 130.0, 34.0 + f * 46.0, Color("#ff8a3a").lerp(Color(0.4, 0.42, 0.48), f), 0.2 * sin(f * PI))
	_traffic(v, c + Vector2(h.mouth[0], h.mouth[1]), t)

## The line's haulers: one comes in from the lane and turns off along the
## arms, the next one leaves. They keep clear of the way in, which is yours.
func _traffic(v, door: Vector2, t: float):
	var long := 3 if g.line.run_way() >= 0 else 1          # since the full run they fly in threes
	for k in range(2 * long):
		var f := fmod(t / FLIGHT + (k % 2) * 0.5 - (k / 2) * 0.045 + 1.0, 1.0)
		var out := k % 2 == 1
		var u := f if out else 1.0 - f
		var p := door + Vector2(300.0 + u * u * 5200.0, (260.0 if out else -330.0) * smoothstep(0.0, 0.12, u))
		if u < 0.02 or not g.drawer.visible(p, 120.0):
			continue
		v.put(HAULER, p, 0.0 if out else PI, 1.0, Color(0, 0, 0, 1), 0.0, p.y)

func draw(dr, wi: int):
	for m in here(wi):
		if not dr.visible(m.p, REACH):
			continue
		if g.zoom < 0.55 or (g.S.player as Vector2).distance_to(m.p) < 2000.0:
			var px := 11 if g.zoom >= 0.55 else int(clampf(10.0 / g.zoom, 10, 64))
			dr.label(m.p + Vector2(0, -470), str(m.name).to_upper(), COL if m.open else Color(COL, 0.6), px)
