extends RefCounted
## Giant butterflies (g.flutter): blue, harmless, as wide as a freighter is
## long, a few together. They drift where there is much light: round the lost
## star of a Sun moth hunt once the moth is dead (careers/deep_hunts.gd), and at
## some of the planets nearest their sun. A fast ship or a shot scatters them; they
## come to look at the lights of one that lies still. They can't be hunted and
## nothing of them is saved: where they live is worked out from the planet's
## number. Models: art/voxel/pipeline/giant_moth.py (bf_wings, bf_body).

const Limbs := preload("res://src/art/limbs.gd")
const Bent := preload("res://src/art/bent.gd")
const N := "vx_dp_moth_bf_"
const TYPES := {"volcanic": 0.5, "desert": 0.5, "metallic": 0.4, "temperate": 0.2, "crystalline": 0.25}      # the odds of some, by planet
const SEE := 1500.0
const FAST := 230.0
const SCARE := 420.0
const STILL := 3.0                # s you lie still before they come
const VOX := 1.5
const LONG := 211.0 * 0.62        # of a wing, in voxels
const KNOTS := 9

var g
var list: Array = []              # {p, v, a, z, s, beat, rate, ph, scare}
var at := ""                      # which home they are of
var still := 0.0
var t := 0.0

func _init(game):
	g = game

func clear():
	list = []
	at = ""
	still = 0.0

## Where some live round planet wi: [{id, p}].
func homes(wi: int) -> Array:
	var out: Array = []
	var husk: Dictionary = g.dhunts.st().husk
	if not husk.is_empty() and int(husk.wi) == wi and str(husk.get("beast", "")) == "sun":
		out.append({"id": "star", "p": husk.p})
	if out.is_empty() and g.haunts.HOMES.has("sun") and g.haunts.planet("sun") == wi and g.haunts.beaten("sun"):      # (it stays that way)
		out.append({"id": "star", "p": g.haunts.spot("sun")})
	var r := RandomNumberGenerator.new()
	r.seed = wi * 6151 + 977
	if r.randf() < float(TYPES.get(str(g.db.planets[wi].type), 0.0)):
		out.append({"id": "wild%d" % wi, "p": Vector2.from_angle(r.randf() * TAU) * r.randf_range(1500.0, 2400.0)})
	return out

func middle(of: Array) -> Vector2:
	var m := Vector2.ZERO
	for b in of:
		m += b.p
	return m / maxf(1.0, of.size())

func _come(h: Dictionary):
	at = h.id
	list = []
	var r := RandomNumberGenerator.new()
	r.seed = hash(at)
	var n := r.randi_range(4, 6)
	for i in range(n):
		var a := r.randf() * TAU
		list.append({"p": (h.p as Vector2) + Vector2.from_angle(i * 2.4) * (110.0 + 95.0 * sqrt(i)), "v": Vector2.from_angle(a) * 30.0, "a": a, "z": r.randf_range(-20.0, 90.0), "s": r.randf_range(0.42, 0.62), "beat": r.randf() * TAU, "rate": 0.0, "ph": r.randf() * TAU, "scare": 0.0})

func step(dt: float):
	t += dt
	var me: Vector2 = g.S.player
	if g.lightspeed.busy():
		return clear()
	var home := {}
	for h in homes(int(g.S.current)):
		var off := me.distance_to(h.p)
		if off < SEE * (1.3 if at == str(h.id) else 1.0) and home.is_empty():
			home = h
	if home.is_empty():
		return clear()
	if at != str(home.id):
		_come(home)
	var pace: float = (g.S.velocity as Vector2).length()
	still = still + dt if pace < 45.0 else 0.0
	# the group goes slowly round its place, or round you
	var goal: Vector2 = (home.p as Vector2) + Vector2.from_angle(t * 0.05) * (430.0 if at == "star" else 260.0)
	if still > STILL and me.distance_to(home.p) < 1100.0:
		goal = me
	for i in range(list.size()):
		var b: Dictionary = list[i]
		b.scare = maxf(0.0, float(b.scare) - dt)
		var o: Vector2 = (b.p as Vector2) - me
		if o.length() < SCARE and (pace > FAST or g.pilot.engaged()):
			b.scare = 2.5
		# each its own way round the middle of them, never on top of another
		var round_ := goal + Vector2.from_angle(t * 0.22 + float(b.ph) + i * TAU / list.size()) * (260.0 + 60.0 * sin(t * 0.3 + float(b.ph)))
		var to := (round_ - (b.p as Vector2)) * 0.5
		var most := 62.0
		if float(b.scare) > 0.0:
			to = o.normalized() * 260.0
			most = 260.0
		for q in list:
			var d: Vector2 = (b.p as Vector2) - (q.p as Vector2)
			if q != b and d.length() < 235.0:
				to += d.normalized() * (235.0 - d.length()) * 0.9
		to = to.limit_length(most) + Vector2.from_angle(t * 0.9 + float(b.ph) * 3.0) * 16.0
		b.v = (b.v as Vector2).lerp(to, minf(1.0, dt * (2.4 if float(b.scare) > 0.0 else 0.7)))
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.a = rotate_toward(float(b.a), (b.v as Vector2).angle(), dt * 1.1)
		# a few slow beats, then it glides
		var beats := 1.0 if float(b.scare) > 0.0 else smoothstep(-0.35, 0.25, sin(t * 0.55 + float(b.ph)))
		b.rate = lerpf(float(b.rate), beats, minf(1.0, dt * 2.0))
		b.beat = float(b.beat) + dt * (1.0 + 4.2 * float(b.rate) + (4.0 if float(b.scare) > 0.0 else 0.0))

func draw_voxel(v):
	for b in list:
		if g.drawer.visible(b.p, 180.0):
			_one(v, b)

func _one(v, b: Dictionary):
	var m = v.sprite(N + "wings")
	if m == null:
		return
	var k := float(b.s)
	var stroke := sin(float(b.beat))
	var lift := 0.30 + (0.18 + 0.52 * float(b.rate)) * stroke
	var bob := 7.0 * float(b.rate) * -cos(float(b.beat))
	var a := float(b.a)
	var way := Limbs.aim(Vector3(cos(a), sin(a), 0.10 * sin(t * 0.4 + float(b.ph))), Vector3(0.16 * sin(t * 0.5 + float(b.ph)), 0.42, 1.0).normalized())
	var at_ := Vector3(b.p.x, b.p.y, float(b.z) + bob)
	var order: float = b.p.y + float(b.z)
	var f := 1.0 / float(m.get("fine", 1.0))
	var side: Array = []
	var y := 0.0
	var z := 0.0
	for i in range(KNOTS):
		var e := float(i) / (KNOTS - 1)
		side.append([i * LONG / (KNOTS - 1) * f, y * f, z * f, 0.0, 0.0])
		var x := lift + 0.42 * float(b.rate) * e * -cos(float(b.beat)) - 0.10 * e
		y += maxf(0.15, cos(x)) * LONG / (KNOTS - 1)
		z += sin(x) * LONG / (KNOTS - 1)
	var none := [0.0, 0.0, 0.0]
	v.put_limb(N + "wings", at_, way, Vector3(0, 0, 4), k, 0.0, order, -INF, INF, 0.0, Bent.bend(Vector3(float(m.w), float(m.h), float(m.depth)), 4.0 * f, [side, side], {"veins": [none, none]}))
	v.put_limb(N + "body", at_, way, Vector3(0, 0, 16), k, 0.0, order + 1.0)
