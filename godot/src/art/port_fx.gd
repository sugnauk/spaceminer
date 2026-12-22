extends RefCounted
## Gas, dust and sparks thrown up around a ship as it docks, lands or lifts
## off: voxel models played frame by frame (art/voxel/pipeline/docking.py).
## Each scene that needs them keeps one of these, calls step(dt) and draws it
## in its own voxel layer. Visual only; it keeps its own dice so it never
## moves the game's.
##   vent()   a jet of cold gas from a nozzle or a door seal
##   wash()   dust or vapour rolling out over the ground from under a hull
##   sparks() hot chips off scraped metal

const MAX := 48
const VENT_F := 8
const WASH_F := 10
const WASH_R := 80.0             # world radius of a wash model at scale 1 when it has rolled out

var live: Array = []             # {do, p, z, a, sc, t, dur, v, vz}
var slot := 53                   # tint slot carrying the dust's colour: one the scene leaves free
var rng := RandomNumberGenerator.new()

## dust: its colour (none: the slot is one the scene has already coloured).
func _init(v, dust, slot_ := 53):
	slot = slot_
	rng.seed = 5
	if dust is Color:
		v.set_tint(slot, dust, dust.darkened(0.22))

func _add(d: Dictionary):
	if live.size() >= MAX:
		live.pop_front()
	live.append(d)

func vent(p: Vector2, z: float, a: float, sc := 1.0, dur := 0.6):
	_add({"do": "vent", "p": p, "z": z, "a": a, "sc": sc, "t": 0.0, "dur": dur})

## from: how far into its roll it starts (0.5: only the thin, torn end of it).
func wash(p: Vector2, z: float, r: float, dur := 1.1, from := 0.0):
	_add({"do": "wash", "p": p, "z": z, "a": rng.randf() * TAU, "sc": r / WASH_R, "t": from * dur, "dur": dur})

func sparks(p: Vector2, z: float, n: int):
	for i in range(n):
		_add({"do": "spark", "p": p, "z": z, "a": rng.randf() * TAU, "sc": rng.randf_range(0.5, 1.1), "t": 0.0, "dur": rng.randf_range(0.3, 0.6),
			"v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 110.0), "vz": rng.randf_range(40.0, 130.0)})

func step(dt: float):
	for d in live:
		d.t += dt
		if d.has("v"):
			d.p += (d.v as Vector2) * dt
			d.z = maxf(0.0, float(d.z) + float(d.vz) * dt)
			d.vz = float(d.vz) - 320.0 * dt
	live = live.filter(func(d): return float(d.t) < float(d.dur))

func draw(v):
	var tint := Color(float(slot) / 255.0, 0, 0, 1)
	for d in live:
		var u := float(d.t) / float(d.dur)
		var sc := float(d.sc)
		match str(d.do):
			"vent":
				# the nozzle is at the model's near end
				var mid: Vector2 = d.p + Vector2.from_angle(float(d.a)) * 29.0 * 0.75 * sc
				v.put("vx_fx_vent_%d" % mini(int(u * VENT_F), VENT_F - 1), mid, float(d.a), sc, Color(0, 0, 0, 1), float(d.z) - 15.0 * 0.75 * sc, maxf(mid.y, d.p.y) + 4.0)
			"wash":
				# far side behind whatever stands in it, so it sorts by its middle
				v.put("vx_fx_wash_%d" % mini(int(u * WASH_F), WASH_F - 1), d.p, float(d.a), sc, tint, float(d.z), d.p.y - 2.0)
			"spark":
				v.put("vx_fx_spark", d.p, float(d.a) + u * 6.0, sc * (1.0 - 0.6 * u), Color(0, 0, 0, 1), float(d.z), d.p.y + 6.0)
