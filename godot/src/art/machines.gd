extends RefCounted
## Moving parts for robots and vehicles: picks the frame, tool or load a
## machine shows from what it is doing. Your fleet in space goes through
## draw_unit() (called from voxel_world.gd), the companion bots through
## bot_pose(). The mech puts itself together in planets/mech.gd.
## Models: art/voxel/pipeline/robots.py and companions.py. Visual only.

const Blasts := preload("res://src/art/blasts.gd")
## Whole-model frames while at work, and how many cycles a second.
const FRAMES := {"drone": [4, 2.6], "robot": [4, 1.5], "deeprobot": [4, 3.0], "titan": [4, 2.2], "crusher": [4, 2.4]}
const LOADS := {"freighter": 4, "hauler": 4}      # models a load is shown in
const CUT_HOLD := 0.35                            # s a cutter keeps turning after its last bite

var g
var st := {}                  # uid -> {on, ph, jaw, hose, t}

func _init(game):
	g = game

## Where a unit's moving parts are, eased from frame to frame.
func state(u: Dictionary, key: String) -> Dictionary:
	var id := int(u.uid)
	var s = st.get(id)
	if s == null:
		if st.size() > 400:
			st.clear()           # units long gone
		s = {"on": 0.0, "ph": float(id % 7) * 0.13, "jaw": 0.0, "hose": 0.0, "t": float(g.time)}
		st[id] = s
	var dt := clampf(float(g.time) - float(s.t), 0.0, 0.1)
	if dt <= 0.0:
		return s
	s.t = float(g.time)
	var r: Dictionary = g.fleet.R(u)
	s.on = move_toward(float(s.on), 1.0 if working(u, r) else 0.0, dt * 2.5)      # spins up, runs down
	s.ph = fposmod(float(s.ph) + dt * float(s.on) * (float(FRAMES[key][1]) if FRAMES.has(key) else 1.6), 1.0)
	s.jaw = move_toward(float(s.jaw), 1.0 if wants_jaw(u, r) else 0.0, dt * 3.5)
	s.hose = move_toward(float(s.hose), 1.0 if bool(r.get("hose", false)) else 0.0, dt * 2.0)
	return s

## Cutting rock right now (fleet.gd marks each bite).
func working(u: Dictionary, r: Dictionary) -> bool:
	return str(u.get("state", "")) == "attached" or float(g.time) - float(r.get("cut", -9.0)) < CUT_HOLD

## A collector opens up as it closes on a piece of ore.
func wants_jaw(u: Dictionary, r: Dictionary) -> bool:
	if str(u.get("state", "")) == "return":
		return false
	var o: Dictionary = r.get("ore", {})
	return not o.is_empty() and int(o.get("n", 0)) > 0 and (o.p as Vector2).distance_squared_to(u.p) < 130.0 * 130.0

## Share of its hold that is full, 0 to 1.
func load_of(u: Dictionary) -> float:
	return clampf(float(g.total(u.cargo)) / maxf(1.0, float(g.fleet.capacity(u))), 0.0, 1.0)

## The model unit u shows this frame. base: its plain name.
func unit_model(u: Dictionary, key: String, base: String) -> String:
	var s := state(u, key)
	if FRAMES.has(key):
		# the surface robot folds its legs as soon as it lets go
		if (str(u.get("state", "")) == "attached") if key == "robot" else float(s.on) > 0.02:
			return "%s_%d" % [base, int(float(s.ph) * 4.0) % 4]
		return base
	if key == "collector":
		if float(s.jaw) < 0.1 and load_of(u) > 0.35:
			return base + "_full"
		return "%s_%d" % [base, roundi(float(s.jaw) * 3.0)]
	if key == "tanker":
		return "%s_%d" % [base, roundi(float(s.hose) * 3.0)]
	if LOADS.has(key):
		var n := ceili(load_of(u) * int(LOADS[key]) - 0.02)
		return base if n >= int(LOADS[key]) else "%s_load%d" % [base, maxi(n, 0)]
	return base

func draw_unit(v, u: Dictionary, key: String, base: String):
	var name := unit_model(u, key, base)
	if not v.has_sprite(name):
		name = base
	var ang := float(u.angle)
	var s := state(u, key)
	v.put(name, u.p, ang)
	var spr = v.sprite(base)
	for tl in spr.get("tools", []):
		var n := int(tl.frames)
		var f := int(float(s.ph) * n) % n if str(tl.when) == "cut" else int(float(g.time) * 6.0) % n
		for at in tl.at:
			var p: Vector2 = u.p + Vector2(at[0], at[1]).rotated(ang)
			v.put("%s_%d" % [tl.sprite, f], p, ang, 1.0, Color(0, 0, 0, 1), float(tl.z), maxf(p.y, u.p.y - 0.1) + 0.1 if float(tl.z) > 0.0 else p.y + 0.1)
	if key == "robot":
		_arms(v, u, base, ang, s)
	if key == "refinery" and Blasts != null:
		# the furnace towers burn, harder with ore to melt
		var hot := 0.16 + 0.12 * clampf(load_of(u) * 4.0, 0.0, 1.0)
		var i := 0
		for p in v.anchor(base, "stack", u.p, ang):
			Blasts.flame(v, p, float(g.time) + i * 0.31, hot, i * 2.1, 33.0, u.p.y + 1.0)
			i += 1

## The surface robot's two arms reach, close on the rock and pull.
func _arms(v, u: Dictionary, base: String, ang: float, s: Dictionary):
	var k := 0
	for m in v.anchor(base, "arm", u.p, ang):
		var side := -1.0 if k == 0 else 1.0
		var c := fposmod(float(s.ph) + k * 0.5, 1.0)
		var on := float(s.on)
		var a := ang + side * (0.12 + 0.55 * (1.0 - on) + on * 0.5 * sin(c * TAU))
		var claw := clampi(int((1.0 - absf(c * 2.0 - 1.0)) * 3.0), 0, 2) if on > 0.1 else 1
		# the arm turns about its root, 7 voxels behind the model's middle
		var reach := 10.5 + on * 1.5 * cos(c * TAU)
		v.put("vx_drone_robot_arm_%d" % claw, m + Vector2(reach, 0).rotated(a), a, 1.0, Color(0, 0, 0, 1), 5.0, u.p.y + 0.1)
		k += 1

# ------------------------------------------------------------ companions

## Poses a bot has: frames of its walk. Look, cheer and work have two each.
const WALK := {"vx_bot_tink": 4, "vx_bot_rollo": 8, "vx_bot_glim": 2, "vx_bot_glimmer": 2, "vx_bot_sprig": 4}
## World units it covers in one walk cycle. Rollo's is a quarter turn of its
## ball (its plates repeat), so it rolls without slipping.
const STRIDE := {"vx_bot_tink": 15.0, "vx_bot_rollo": 8.8, "vx_bot_glim": 30.0, "vx_bot_glimmer": 30.0, "vx_bot_sprig": 13.0}

## The model a bot shows. pose: "", walk, look, cheer or work; t: seconds;
## gone: how far it has walked.
static func bot_pose(model: String, pose: String, t: float, gone := 0.0) -> String:
	match pose:
		"walk":
			var n := int(WALK.get(model, 1))
			if model in ["vx_bot_glim", "vx_bot_glimmer"]:
				return model + "_walk%d" % (int(t * 4.0) % 2)
			return model + "_walk%d" % (int(fposmod(gone / float(STRIDE.get(model, 12.0)), 1.0) * n) % n)
		"look":
			return model + "_look%d" % (int(t / 0.8) % 2)
		"cheer":
			return model + "_cheer%d" % (int(t * 6.0) % 2)
		"work":
			return model + "_work%d" % (int(t * 11.0) % 2)
	# at rest it blinks now and then
	return model + "_blink" if fposmod(t, 3.7) < 0.13 or fposmod(t, 8.3) < 0.12 else model
