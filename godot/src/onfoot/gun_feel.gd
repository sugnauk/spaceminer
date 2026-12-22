extends RefCounted
## How an on-foot fight feels: what a shot does to the hands holding the gun
## and to the view, what a hit does to whoever takes it, and what you hear.
## One per on-foot scene (derelict.gd, and surface.gd, prison.gd and
## warbase_raid.gd through it) as scene.feel.
## Looks and sound only: it never changes damage, aim or timing, and it has
## its own dice, so a site plays out the same with or without it. The one
## thing it touches is the clock: a kill with a heavy gun or a strike holds
## the picture for a moment (slow()), never in the tests.
##  * kick: guns jump back in the hands that fire them, yours and theirs
##    (kick_of()), and the view is shoved the other way (offset());
##  * hits: they flinch away from the round, chips of plate or ichor fly, a
##    marker on your crosshair says what it did (white hit, blue shield or
##    blocked, red kill);
##  * the other side's guns: a flash, a casing and a report that fits the gun
##    in their hands, quieter with distance;
##  * near misses crack past; walls spit grit, keep the holes and sometimes
##    sing; an arc round the crosshair shows where you were hit from;
##  * a reload is heard part by part, and an empty gun clicks.

const FoeLook := preload("res://src/onfoot/foe_look.gd")
const GunData := preload("res://src/onfoot/gun_data.gd")
const GunFx := preload("res://src/onfoot/gun_fx.gd")

const KICK_BACK := 3.4           # world units a gun jumps back at full kick
const KICK_UP := 1.6
const KICK_T := 11.0             # how fast it comes back up
const PUNCH_T := 13.0
const FLINCH := 3.2              # how far a hit rocks them
const MARK_T := 0.22
const KILL_T := 0.4
const HURT_T := 0.9
const HOLES := 70                # bullet holes a site keeps
const MISS_R := 34.0             # a round this close to your head is a near miss
const FAR := 620.0               # beyond this their guns are barely heard
const HOLD_HEAVY := 0.055        # s the picture holds on a heavy kill

## The report the other side's guns make, by the gun they hold.
const FOE_SFX := {"vh_spine": "brood_spine", "pistol": "foe_light", "machpistol": "foe_light", "revolver": "foe_light", "smg": "foe_smg", "rifle": "foe_rifle", "lmg": "foe_rifle",
	"shotgun": "foe_shotgun", "maul": "foe_shotgun", "dmr": "foe_dmr", "reliquary": "foe_dmr"}

var s                            # the scene
var g
var rng := RandomNumberGenerator.new()
var kick := 0.0                  # your gun, 0..1
var heat := 0.0                  # how hot the barrel is: it smokes when you let go
var punch := Vector2.ZERO        # the view, in screen pixels
var hold := 0.0
var marks: Array = []            # {k: hit, ward, kill, t}
var hurts: Array = []            # {a, t, k, shield}
var holes: Array = []            # {p, z, sc}
var was_reload := 0.0
var clicked := -9.0

func _init(scene):
	s = scene
	rng.seed = 77

func t() -> float:
	return float(s.t)

func calm() -> bool:
	return g != null and g.settings.get("motion", false)

func sound(n: String, db := 0.0, pitch := 0.0):
	if s.g != null and s.g.get("audio") != null:
		s.g.audio.play(n, Vector2.ZERO, db, pitch)

## Volume of something at p, as you hear it.
func far_db(p: Vector2, near_db := -9.0) -> float:
	return near_db - 20.0 * clampf(p.distance_to(s.player.p) / FAR, 0.0, 1.4)

# ------------------------------------------------------------------- shots

## How hard a gun kicks, 0..1, from its own numbers.
static func weight(gs: Dictionary) -> float:
	return clampf(0.22 + float(gs.get("shake", 0.05)) * 2.2 + float(gs.get("flash", 6.0)) * 0.012, 0.25, 1.0)

## You fired one round.
func shot(gs: Dictionary, aim: Vector2):
	g = s.g
	var w := weight(gs)
	kick = minf(1.0, maxf(kick * 0.6, 0.0) + w)
	heat = minf(1.0, heat + 0.05 + 0.12 * w)
	if not calm():
		punch -= aim * (3.0 + 11.0 * w) * (0.55 if s.player.aim else 1.0)
		punch = punch.limit_length(16.0)
	# the last few rounds sound thin
	var left := int(s.player.ammo)
	if left > 0 and left <= maxi(1, int(ceil(float(gs.mag) * 0.2))):
		sound("dry", -10.0, 1.0 + 0.25 * (1.0 - float(left) / maxf(1.0, float(gs.mag) * 0.2)))

## Someone else fired: gun is a personal.gd WEAPONS key ("" for a bare
## muzzle: a drone, a turret, whose own code makes the noise).
func other_shot(e: Dictionary, a: float, gun: String, col: Color, quiet := false):
	g = s.g
	var d := Vector2.from_angle(a)
	var w: Dictionary = g.personal.WEAPONS.get(gun, {}) if g != null and g.get("personal") != null else {}
	e["kick"] = 1.0
	s.flashes.append({"p": (e.p as Vector2) + d * (20.0 if gun != "" and str(w.get("hold", "")) == "rifle" else 13.0), "a": a, "t": GunFx.blast_time(gun), "t0": GunFx.blast_time(gun), "size": float(w.get("flash", 5.0)), "col": col, "shot": "tracer", "gun": gun, "who": e.p, "k": 0.8})
	var cs := str(w.get("casing", ""))
	if cs != "" and s.casings.size() < 60 and s.visible_at(e.p, 30.0):
		var side := d.orthogonal()
		s.casings.append({"p": (e.p as Vector2) + d * 6.0 + side * 3.0, "v": side * rng.randf_range(50.0, 85.0), "z": 19.0, "vz": rng.randf_range(40.0, 70.0), "t": 1.4,
			"col": Color("#d9a84a"), "spin": rng.randf() * TAU, "big": cs == "shell"})
	if not quiet:
		sound(str(FOE_SFX.get(kin(gun), "foe_light")), far_db(e.p))

## The gun in an enemy's hands, as you see it.
func foe_gun(e: Dictionary) -> String:
	if e.has("gun"):
		return str(e.gun)
	if str(e.get("role", "")) in ["drone", "turret"]:
		return ""
	var crew := FoeLook.crew_of(str(e.get("model", s.foe.get("model", ""))))
	return str(FoeLook.LOOKS.get(crew, {}).get(FoeLook.look_of(e, crew), ""))

## The older gun an enemy handles this one like (gun_data.gd "kin").
func kin(gun: String) -> String:
	return str(GunData.WEAPONS.get(gun, {}).get("kin", gun))

## Pulled on nothing: a click, once a pull.
func dry():
	if t() - clicked > 0.35:
		sound("dry", -4.0)
	clicked = t()

# -------------------------------------------------------------------- hits

## A round, a strike or a blast landed on an enemy. blocked: a shield or
## cover took most of it. by_you: it was yours, so your crosshair says so.
func hit(e: Dictionary, from: Vector2, taken: float, blocked: bool, blast: bool, by_you := true):
	g = s.g
	var d: Vector2 = (e.p as Vector2) - from
	d = d.normalized() if d.length() > 0.5 else Vector2.RIGHT
	var killed: bool = float(e.hp) <= 0.0
	var share := clampf(taken / maxf(1.0, float(e.max_hp)), 0.0, 1.0)
	if not blocked:
		e["flinch"] = ((e.get("flinch", Vector2.ZERO) as Vector2) + d * FLINCH * (0.45 + 2.0 * share)).limit_length(FLINCH * 1.6)
		var husk := FoeLook.crew_of(str(e.get("model", s.foe.get("model", "")))) == "husk"
		if s.visible_at(e.p, 30.0) and not blast:
			var n := (7 if killed else 2) + int(share * 4.0)
			var piece := "vx_act_ichor" if husk else ("vx_act_plate" if rng.randf() < 0.6 or killed else "vx_act_spark")
			s.acts.chips(e.p, d if killed else -d, n, 18.0, piece, 1.0)
		if by_you:
			sound("foot_squelch" if husk else "foot_hit", -8.0)
	elif by_you:
		sound("foot_ward", -8.0)
	if not by_you:
		return
	mark("kill" if killed else ("ward" if blocked else "hit"))
	if killed:
		sound("foot_kill", -5.0)
		if blast or share > 0.45:
			hold = HOLD_HEAVY * (1.7 if e.boss else 1.0)

func mark(k: String):
	# a kill stays up: later hits don't wipe it
	for m in marks:
		if str(m.k) == "kill" and k != "kill" and t() - float(m.t) < KILL_T:
			return
	marks = [{"k": k, "t": t()}]

## A round met a wall at p.
func wall(p: Vector2, v: Vector2, z: float, shot_kind: String, near := true):
	if not s.visible_at(p, 20.0):
		return
	var d := v.normalized()
	if shot_kind not in ["plasma", "bolt"]:
		s.acts.chips(p, -d, 3, z, "vx_act_stone", 0.5)
		if rng.randf() < 0.5:
			s.acts.smoke(p - d * 3.0, z - 4.0, 0.45, true)
		# the hole shows on walls that face you
		if d.y < -0.35:
			if holes.size() >= HOLES:
				holes.pop_front()
			holes.append({"p": p, "z": z + rng.randf_range(-5.0, 5.0), "sc": rng.randf_range(0.8, 1.15)})
	if near:
		if rng.randf() < 0.14 and shot_kind in ["tracer", "needle", "slug"]:
			sound("foot_ricochet", far_db(p, -14.0))
		else:
			sound("foot_wall", far_db(p, -13.0))

## You were hit. shield: it was all taken by your shield.
func hurt(from: Vector2, dmg: float, shield: bool):
	g = s.g
	var a: float = (from - (s.player.p as Vector2)).angle()
	var k := clampf(dmg / 40.0, 0.15, 1.0)
	for h in hurts:
		if absf(angle_difference(float(h.a), a)) < 0.5:
			h.t = t()
			h.k = maxf(float(h.k), k)
			h.shield = shield
			sound("foot_ward" if shield else "foot_hurt", -7.0)
			return
	hurts.append({"a": a, "t": t(), "k": k, "shield": shield})
	if not calm():
		punch = (punch + Vector2.from_angle(a + PI) * (4.0 + 8.0 * k)).limit_length(16.0)
	sound("foot_ward" if shield else "foot_hurt", -7.0)

## One of theirs goes past from a to b this frame.
func passing(b: Dictionary, a: Vector2, to: Vector2):
	if b.has("whizz") or s.dead:
		return
	var q: Vector2 = Geometry2D.get_closest_point_to_segment(s.player.p, a, to)
	var d: float = q.distance_to(s.player.p)
	if d < MISS_R and d > 9.0 and q != to:
		b.whizz = true
		sound("foot_whizz", -12.0 - d * 0.15)

# -------------------------------------------------------------------- time

## The frame's time, held for a moment on a heavy kill.
func slow(dt: float) -> float:
	if hold <= 0.0:
		return dt
	hold -= dt
	if s.g == null or s.g.smoke or s.bot != null or calm():
		return dt
	return dt * 0.12

func step(dt: float):
	g = s.g
	kick = maxf(0.0, kick - kick * KICK_T * dt - 0.2 * dt)
	punch = punch.lerp(Vector2.ZERO, minf(1.0, dt * PUNCH_T))
	for e in s.enemies:
		if e.has("kick"):
			e.kick = maxf(0.0, float(e.kick) - dt * 7.0)
		if e.has("flinch"):
			e.flinch = (e.flinch as Vector2).lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	marks = marks.filter(func(m): return t() - float(m.t) < KILL_T)
	hurts = hurts.filter(func(h): return t() - float(h.t) < HURT_T)
	# a hot barrel smokes once you stop
	var idle: float = t() - float(s.player.get("last_shot", -99.0))
	if idle > 0.12:
		if heat > 0.35 and rng.randf() < dt * 14.0 * heat and not s.dead:
			s.acts.smoke((s.player.p as Vector2) + (s.aim as Vector2) * 20.0, 14.0, 0.28)
		heat = maxf(0.0, heat - dt * 0.55)
	_reload_parts()

## A reload in its parts: the magazine out, the new one home, the bolt.
func _reload_parts():
	var left := float(s.player.reload)
	if left > 0.0 or was_reload > 0.0:
		var full := maxf(0.05, float(s.stats().reload))
		var u := 1.0 - left / full
		var w := 1.0 - was_reload / full if was_reload > 0.0 else 0.0
		if left > 0.0 and w < 0.12 and u >= 0.12:
			sound("mag_out", -5.0)
		elif left > 0.0 and w < 0.58 and u >= 0.58:
			sound("mag_in", -4.0)
		elif was_reload > 0.0 and left <= 0.0 and was_reload < full * 0.3:
			sound("bolt", -4.0)
	was_reload = left

# -------------------------------------------------------------------- draw

## Where the view is shoved to.
func offset() -> Vector2:
	return punch

## Your gun in your hands, as carry.gd put_guns() takes it: gun_fx.gd pose().
func your_kick():
	return s.gfx.pose(calm())

static func kick_of(k: float, face: float) -> Vector2:
	return Vector2.from_angle(face) * -KICK_BACK * k

func draw(v):
	for h in holes:
		if s.visible_at(h.p, 10.0):
			v.put("vx_act_pock", h.p, 0.0, float(h.sc), Color(0, 0, 0, 1), s.ground_lift(h.p) + float(h.z), (h.p as Vector2).y + 0.6)

## Round the crosshair at m: what your shots did, and where theirs came from.
func draw_hud(ci: CanvasItem, m: Vector2):
	for q in marks:
		var kill := str(q.k) == "kill"
		var u := (t() - float(q.t)) / (KILL_T if kill else MARK_T)
		if u >= 1.0:
			continue
		var col: Color = {"hit": Color(1, 1, 1), "ward": Color("#7fd8ff"), "kill": Color("#ff4a3a")}[str(q.k)]
		col.a = 1.0 - u * u
		var r := 7.0 + (6.0 if kill else 3.0) * (1.0 - pow(1.0 - u, 3.0))
		var ln := 10.0 if kill else 7.0
		for i in range(4):
			var d := Vector2.from_angle(PI * 0.25 + PI * 0.5 * i)
			ci.draw_line(m + d * r, m + d * (r + ln), Color(0, 0, 0, 0.5 * col.a), 5.0 if kill else 4.0)
			ci.draw_line(m + d * r, m + d * (r + ln), col, 3.0 if kill else 2.0)
	for h in hurts:
		var u := (t() - float(h.t)) / HURT_T
		var col := Color("#7fd8ff") if h.shield else Color("#ff4a3a")
		col.a = 0.9 * (1.0 - u)
		var span := 0.25 + 0.3 * float(h.k)
		ci.draw_arc(m, 46.0, float(h.a) - span, float(h.a) + span, 14, Color(0, 0, 0, 0.4 * col.a), 7.0 + 3.0 * float(h.k))
		ci.draw_arc(m, 46.0, float(h.a) - span, float(h.a) + span, 14, col, 4.0 + 3.0 * float(h.k))
