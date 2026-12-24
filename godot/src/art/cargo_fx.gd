extends RefCounted
## Cargo and the machines that move it, as real 3D models. Visual only.
## Models: art/voxel/pipeline/cargo.py.
##
##  * kind(): a crate shows what is in it: goods, open ore, black contraband;
##  * loose(): a crate tumbling in space (flight/haul.gd);
##  * step_bot() / draw_bot(): the loader robot's forks, tracks and the crate
##    on them (stations/hangar.gd, stations/derelict.gd);
##  * an instance holds the dust of crates being set down in one place, and
##    the shadows under what is in the air (stations/cargo_scene.gd).

const PUFFS := 7
const PUFF_T := 0.6
const BOT_GRIP := 17.0         # how far ahead of a robot its crate rides
const FORK_UP := 11.5          # height of raised forks
const BOT_LIFT := 2.6          # forks up or down, share per second
const SUN := Vector2(0.29, 0.52)     # shadow offset per unit of height

var puffs: Array = []          # {p, r, z, t}

# ---------------------------------------------------------------- crates

static var special := {}       # "job:<id>" -> hot, live or core (careers/special_cargo.gd)

static func kind(id: String) -> String:
	if special.has(id):
		return str(special[id])
	if id.begins_with("ore:"):
		return "ore"
	return "black" if id.begins_with("illicit:") else "crate"

## The colour slot that paints an ore crate's load (0 for the rest).
static func tint(id: String, flash := 0.0) -> Color:
	return Color(float(id.substr(4)) / 255.0 if id.begins_with("ore:") else 0.0, 0, flash, 1)

## Give a room's voxel layer the ore colours (space and hangars have them).
static func ore_tints(v, db):
	for i in range(mini(db.res_count, 48)):
		v.tints_img.set_pixel(i, 0, Color(str(db.res(i).color)))
	v.tints_tex.update(v.tints_img)

static func hold_crate(id: String, size: String) -> String:
	return "vx_int_%s_%s" % [kind(id), size]

## A crate in space; roll is how far it has turned about its long axis.
static func loose(v, id: String, p: Vector2, a: float, roll: float, sc: float, lift := 0.0, order = null):
	v.put("vx_cs_%s_%d" % [kind(id), posmod(roundi(roll / (TAU / 8.0)), 8)], p, a, sc, tint(id), lift, order)

# ---------------------------------------------------------- loader robots

## Move a robot's forks and tracks on. Returns the size of a crate that has
## just reached the ground ("" most of the time).
static func step_bot(b: Dictionary, dt: float, moving: bool) -> String:
	b.roll = float(b.get("roll", 0.0)) + (dt * 9.0 if moving else 0.0)
	b.lift = move_toward(float(b.get("lift", 0.0)), 1.0 if str(b.carry) != "" else 0.0, dt * BOT_LIFT)
	if not moving and b.has("look"):
		b.face = lerp_angle(float(b.face), float(b.look), minf(1.0, dt * 9.0))
	if str(b.get("down", "")) != "" and float(b.lift) <= 0.0:
		var was := str(b.down)
		b.down = ""
		return was
	return ""

## The robot takes a crate that stands at `from` onto its forks.
static func bot_take(b: Dictionary, size: String, from: Vector2):
	b.carry = size
	b.from = from
	b.turn = 0.0
	b.lift = 0.0
	b.look = (from - (b.p as Vector2)).angle() if from.distance_to(b.p) > 2.0 else float(b.face)

## It lowers what it carries, to stand at `to`, turned to `turn`.
static func bot_put(b: Dictionary, to: Vector2, turn := 0.0):
	b.down = b.carry
	b.carry = ""
	b.from = to
	b.turn = turn
	b.look = (to - (b.p as Vector2)).angle() if to.distance_to(b.p) > 2.0 else float(b.face)

static func draw_bot(v, b: Dictionary, paint: Color, load_paint: Color, z: float):
	var p: Vector2 = b.p
	var up := float(b.get("lift", 0.0))
	v.put("vx_int_loader_bot_%d%d" % [clampi(roundi(up * 3.0), 0, 3), int(float(b.get("roll", 0.0))) % 2], p, float(b.face), 1.0, paint, z, p.y + 0.2)
	var size := str(b.carry) if str(b.carry) != "" else str(b.get("down", ""))
	var ahead := Vector2.from_angle(float(b.face))
	if size != "":
		# off the ground first, then square on the forks
		var k := clampf(up * 1.6, 0.0, 1.0)
		var at: Vector2 = (b.get("from", p) as Vector2).lerp(p + ahead * BOT_GRIP, k)
		v.put("vx_int_crate_" + size, at, lerp_angle(float(b.get("turn", 0.0)), float(b.face), k), 0.8 if size == "2x2" else 1.0, load_paint, z + 1.0 + up * FORK_UP, maxf(at.y, p.y + 0.3) if ahead.y > -0.3 else at.y)
	v.add_light(p + ahead * 10.0, z + 14.0, 24.0, Color(0.4, 0.95, 1.0), 0.5)

# ------------------------------------------------------------------ dust

## A crate r units across comes down at p.
func puff(p: Vector2, r: float, z := 0.0):
	if puffs.size() < 24:
		puffs.append({"p": p, "r": r, "z": z, "t": 0.0, "a": randf() * TAU})

func step(dt: float):
	for f in puffs:
		f.t = float(f.t) + dt
	puffs = puffs.filter(func(f): return float(f.t) < PUFF_T)

func draw(v):
	for f in puffs:
		var u := float(f.t) / PUFF_T
		# the ring model is 48 units across at scale 1; it starts at the crate's foot
		v.put("vx_cb_puff_%d" % clampi(int(u * PUFFS), 0, PUFFS - 1), f.p, float(f.a), float(f.r) / 21.0, Color(0, 0, 0, 1), float(f.z), (f.p as Vector2).y - float(f.r) * 0.5)

# --------------------------------------------------------------- shadows

## The shadow on the floor of a box `size` big, z above it: softer and
## fainter the higher it hangs.
static func shadow(ci: CanvasItem, p: Vector2, size: Vector2, z: float, dark := 0.42):
	var at := p + SUN * z
	var soft := 1.0 + z * 0.09
	var a := dark / (1.0 + z * 0.02) / 3.0
	for i in range(3):
		var g := soft * (float(i) - 1.0)
		ci.draw_rect(Rect2(at - size * 0.5, size).grow(g), Color(0.0, 0.0, 0.02, a))

static func shadow_round(ci: CanvasItem, p: Vector2, r: float, z: float, dark := 0.36):
	var at := p + SUN * z
	for i in range(3):
		ci.draw_circle(at, maxf(1.0, r + (1.0 + z * 0.06) * (float(i) - 1.0)), Color(0.0, 0.0, 0.02, dark / (1.0 + z * 0.02) / 3.0))
