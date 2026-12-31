extends RefCounted
## Space combat feedback (combat overhaul stage 1): everything that tells
## you a shot landed, or that you were hit. dogfight.gd and combat.gd call
## in; nothing here changes damage, and nothing is saved.
##
##  * Gun reports and muzzle flashes for your bolts and the enemy's
##    (sounds from tools/audio.py ship_sfx()).
##  * Hit markers round the ship you hit: blue ticks on its shield, white on
##    its hull, a red cross that holds when it dies. A shield hit ripples the
##    bubble on the side it was struck; a hull hit throws sparks and scraps.
##  * Kills break the ship apart by its size (art/blasts.gd kill()).
##  * Hits on your ship: a marker on the ring round your ship pointing at
##    where the shot came from (blue when the shield took it, red when the
##    hull did), a camera shake scaled to the hit, a thud, and a warning
##    tone while the hull is under 30% in a fight.

const MARK_T := 0.28            # a hit marker's life, seconds
const KILL_T := 0.7
const RIPPLE_T := 0.35
const HURT_T := 0.9             # the incoming-hit marker on your ring
const LOW_HULL := 0.3
const ALARM_GAP := 2.6
const SHIELD := Color("#7fd8ff")

var g
var marks: Array = []           # {id, p, r, k: 0 shield 1 hull 2 kill, t, max}
var ripples: Array = []         # {id, ang, r, t}
var hurts: Array = []           # {ang, shield, t, k}
var pops: Array = []            # {p, s, at}: secondary blasts still to go off
var alarm_t := 0.0
var flashes: Array = []         # {p, a, col, t, s}: muzzle flashes
var stats := {"marks": 0, "kills": 0, "hurts": 0, "alarms": 0}   # for the tests

func _init(game):
	g = game

func clear():
	marks.clear()
	ripples.clear()
	hurts.clear()
	pops.clear()
	flashes.clear()

func _vis() -> bool:
	return not g.smoke

# ------------------------------------------------------------- shooting

## A gun fired: a flash at the muzzle and the report. own: 0 yours, 1 enemy.
## sfx: the gun's report (default by side); k scales the flash.
func muzzle(p: Vector2, dir: Vector2, own: int, col: Color, sfx := "", k := 1.0, z := 0.0):
	if not _vis():
		return
	if g.strikes.muzzle(p, dir.angle(), col, (1.0 if own == 0 else 0.8) * k, z):
		pass                       # in 3D (art/strikes.gd)
	elif flashes.size() < 48:
		flashes.append({"p": p, "a": dir.angle(), "col": col, "t": 0.07, "s": (1.0 if own == 0 else 0.8) * k})
	if sfx == "":
		sfx = "sw_laser" if own == 0 else "sw_enemy"
	g.audio.play(sfx, p, -9.0 if own == 0 else -11.0)

# ----------------------------------------------------- hits you landed

## Your shot hit ship s at `at`. shield: the shield took (some of) it;
## hull: some got through to the hull; kill: it died.
func landed(s: Dictionary, at: Vector2, shield: bool, hull: bool, kill: bool, r: float):
	stats.marks = int(stats.marks) + 1
	if hull and g.get("fwounds") != null:
		g.fwounds.at(s, at)
	var k := 2 if kill else (1 if hull else 0)
	var id := int(s.get("id", -1))
	# one live marker per ship: the newest hit (a kill always wins)
	for m in marks:
		if int(m.id) == id:
			if int(m.k) == 2 and k < 2:
				return
			marks.erase(m)
			break
	var life := KILL_T if kill else MARK_T
	marks.append({"id": id, "p": s.p, "r": r, "k": k, "t": life, "max": life})
	if not _vis():
		return
	var dir: Vector2 = (at - s.p).normalized() if at.distance_squared_to(s.p) > 1.0 else Vector2.RIGHT
	if shield and not hull:
		if not g.strikes.shield(s.p, dir.angle(), g.strikes.bubble(s, r * 1.5), SHIELD, _vel(s)) and ripples.size() < 24:
			ripples.append({"id": id, "ang": dir.angle(), "r": r * 1.5, "t": RIPPLE_T})
		g.audio.play("hit_shield", at, -8.0)
		for i in range(2):
			g.part(at, dir.rotated(randf_range(-1.2, 1.2)) * randf_range(40, 110), randf_range(0.1, 0.2), Color("#bfeaff"), 1.4, 1)
	if hull and not kill:
		g.audio.play("hit_hull", at, -7.0)
		# sparks off the plating, and now and then a scrap of it
		for i in range(4):
			g.part(at, dir.rotated(randf_range(-0.9, 0.9)) * randf_range(70, 190), randf_range(0.12, 0.3), Color("#ffd58a"), 1.6, 1)
		if not g.strikes.spall(at, dir, clampf(9.0 + r * 0.35, 10.0, 24.0)):
			g.part(at, Vector2.ZERO, 0.12, Color("#fff0c8"), 4.0, 3)
		if randf() < 0.3 and g.vworld != null:
			g.vworld.add_debris({"p": at, "z": randf_range(2.0, 8.0), "v": dir.rotated(randf_range(-0.7, 0.7)) * randf_range(40, 90),
				"vz": randf_range(0, 30), "a": randf() * TAU, "av": randf_range(-10, 10), "m": [5, 7, 9][randi() % 3], "tint": 0.0,
				"s": 1, "life": randf_range(0.7, 1.3), "max": 0.0, "ore": false, "hot": 0.25 if randf() < 0.5 else 0.0})

## A warship died near you: a kill marker if it was yours, and it blows up the
## way its size does (art/blasts.gd LEVELS). Without 3D models: scraps of its
## hull, hot embers, a few secondary blasts and a deep boom.
func break_up(s: Dictionary, r: float):
	stats.kills = int(stats.kills) + 1
	if s.get("by_player", false):
		landed(s, s.p, false, true, true, r)
	if not _vis():
		return
	if g.blasts.kill(s, _vel(s)):
		return                     # by its size, in 3D (art/blasts.gd)
	g.fx_explosion(s.p, 20.0 + sqrt(float(g.combat.cls(str(s.cls)).hp)), -1)
	g.audio.play("ship_break", s.p, -2.0)
	var n := clampi(int(r * 1.2), 10, 44)
	if g.vworld != null:
		for i in range(n):
			var a := randf() * TAU
			var hot := randf() < 0.3
			g.vworld.add_debris({"p": s.p + Vector2.from_angle(a) * randf() * r * 0.7, "z": randf_range(2.0, r * 0.5),
				"v": Vector2.from_angle(a) * randf_range(30, 130) + _vel(s) * 0.5, "vz": randf_range(-10, 60), "a": randf() * TAU,
				"av": randf_range(-14, 14), "m": 49 if hot else [5, 6, 7, 8, 9][randi() % 5], "tint": 0.0, "s": 1 + randi() % (3 if r > 20.0 else 2),
				"life": randf_range(1.2, 2.6), "max": 0.0, "ore": false, "hot": randf_range(0.2, 0.5) if hot else 0.0})
	# secondary blasts ripple through the wreck after the first
	for i in range(clampi(int(r / 8.0), 2, 6)):
		pops.append({"p": s.p + Vector2.from_angle(randf() * TAU) * randf() * r * 0.8, "s": r * randf_range(0.5, 0.9), "at": randf_range(0.12, 0.6)})
	g.shake(clampf(r / 6.0, 1.5, 7.0) * (1.0 if s.p.distance_to(g.S.player) < 500.0 else 0.4))

func _vel(s: Dictionary) -> Vector2:
	var df = g.get("dogfight")
	return df.vel(s) if df != null else Vector2.ZERO

# -------------------------------------------------------- hits you took

## Your ship was hit from `from`: `shield` damage the shield took, `hull`
## what got through. Called by combat.hit_player.
func took(from: Vector2, shield: float, hull: float):
	if shield <= 0.0 and hull <= 0.0:
		return
	stats.hurts = int(stats.hurts) + 1
	var me: Vector2 = g.S.player
	var ang: float = (from - me).angle() if from != Vector2.INF and from.distance_squared_to(me) > 1.0 else float(g.S.facing)
	var mx: float = maxf(1.0, g.combat.flag_max())
	var k := clampf((shield * 0.4 + hull) / mx * 8.0, 0.25, 1.0)
	# merge with a marker already on that side
	var merged := false
	for h in hurts:
		if absf(wrapf(float(h.ang) - ang, -PI, PI)) < 0.35:
			h.ang = ang
			h.t = HURT_T
			h.shield = h.shield and hull <= 0.0
			h.k = maxf(float(h.k), k)
			merged = true
			break
	if not merged and hurts.size() < 8:
		hurts.append({"ang": ang, "shield": hull <= 0.0, "t": HURT_T, "k": k})
	if not _vis():
		return
	var way := Vector2.from_angle(ang)
	if hull > 0.0:
		g.strikes.spall(me + way * 10.0, way, 11.0 + 9.0 * k)
	else:
		g.strikes.shield(me, ang, g.strikes.own_bubble(), SHIELD, g.S.velocity)
	if hull > 0.0:
		g.audio.play("hit_take", me, -4.0)
		g.shake(clampf(hull / mx * 60.0, 0.8, 6.0))
		g.flash(Color("#ff3b2a"), clampf(hull / mx * 1.5, 0.04, 0.16))
	else:
		g.audio.play("hit_shield", me, -12.0)
		g.shake(0.4)

# ------------------------------------------------------------------ step

func step(dt: float):
	for m in marks.duplicate():
		m.t = float(m.t) - dt
		var s: Dictionary = g.combat.find(g.S.worlds[int(g.S.current)], int(m.id)) if int(m.k) < 2 else {}
		if not s.is_empty():
			m.p = s.p
		if float(m.t) <= 0.0:
			marks.erase(m)
	for r in ripples.duplicate():
		r.t = float(r.t) - dt
		if float(r.t) <= 0.0:
			ripples.erase(r)
	for h in hurts.duplicate():
		h.t = float(h.t) - dt
		if float(h.t) <= 0.0:
			hurts.erase(h)
	for f in flashes.duplicate():
		f.t = float(f.t) - dt
		if float(f.t) <= 0.0:
			flashes.erase(f)
	for p in pops.duplicate():
		p.at = float(p.at) - dt
		if float(p.at) <= 0.0:
			pops.erase(p)
			if _vis():
				g.fx_explosion(p.p, float(p.s), -1)
				g.audio.play("explode", p.p, -8.0)
	# low hull in a fight: a warning tone every few seconds
	alarm_t = maxf(0.0, alarm_t - dt)
	if alarm_t <= 0.0 and low_hull() and g.dogfight.in_fight():
		alarm_t = ALARM_GAP
		stats.alarms = int(stats.alarms) + 1
		g.audio.play("hull_alarm", Vector2.ZERO, -8.0)

func low_hull() -> bool:
	if g.combat.flag_down():
		return false
	return g.combat.flag_hp() < g.combat.flag_max() * LOW_HULL

# --------------------------------------------------------------- drawing

func draw(ci: CanvasItem, lw: float):
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	# muzzle flashes: a bright star at the gun
	for f in flashes:
		var k := float(f.t) / 0.07
		var p: Vector2 = f.p
		var a := float(f.a)
		var col: Color = f.col
		var s := float(f.s) * 7.0
		ci.draw_circle(p, s * 0.55 * k, Color(col.lightened(0.6), 0.9 * k))
		ci.draw_line(p, p + Vector2.from_angle(a) * s * 1.8 * k, Color(col.lightened(0.4), 0.8 * k), lw * 2.0)
		ci.draw_line(p - Vector2.from_angle(a + PI * 0.5) * s * 0.7 * k, p + Vector2.from_angle(a + PI * 0.5) * s * 0.7 * k, Color(col, 0.5 * k), lw * 1.2)
	# shield ripples on the side that was struck
	for r in ripples:
		var s: Dictionary = g.combat.find(w, int(r.id))
		if s.is_empty():
			continue
		var k := float(r.t) / RIPPLE_T
		var rr := float(r.r) * (1.0 + 0.15 * (1.0 - k))
		ci.draw_arc(s.p, rr, float(r.ang) - 0.75, float(r.ang) + 0.75, 12, Color(0.6, 0.9, 1.0, 0.85 * k), lw * 2.6)
		ci.draw_arc(s.p, rr * 0.92, float(r.ang) - 0.45, float(r.ang) + 0.45, 8, Color(0.85, 0.97, 1.0, 0.6 * k), lw * 1.4)
	# hit markers: four ticks round the ship (a cross when it died)
	for m in marks:
		var k := float(m.t) / float(m.max)
		var col: Color = [Color("#7fd8ff"), Color("#ffffff"), Color("#ff4a3a")][int(m.k)]
		var pop := 1.0 + 0.35 * (1.0 - k) if int(m.k) < 2 else 1.0 + 0.6 * pow(1.0 - k, 0.5)
		var r := (float(m.r) * 1.5 + 12.0) * pop
		var len := 8.0 + float(m.r) * 0.3
		for i in range(4):
			var a := PI * 0.25 + PI * 0.5 * i
			var d := Vector2.from_angle(a)
			ci.draw_line(m.p + d * r, m.p + d * (r + len), Color(col, minf(1.0, k * 1.6)), lw * (2.4 if int(m.k) == 2 else 1.8))
		if int(m.k) == 2:
			ci.draw_arc(m.p, r * 0.8, 0.0, TAU, 20, Color(col, 0.5 * k), lw * 1.2)
	# incoming hits: a wedge on the ring round your ship, pointing at the gun
	if not g.combat.flag_down():
		var me: Vector2 = g.S.player
		# just inside the visor's shield and hull arcs (hud.gd frame())
		var zk := maxf(0.2, g.zoom)
		var ui_k: float = float(g.ui.get("ui_scale")) if g.get("ui") != null and g.ui.get("ui_scale") != null else 1.0
		var rr := clampf(82.0 * sqrt(zk / 0.85), 62.0, 120.0) * ui_k * 0.86 / zk
		for h in hurts:
			var k := float(h.t) / HURT_T
			var col := Color("#7fd8ff") if h.shield else Color("#ff4a3a")
			var a := float(h.ang)
			var span := 0.32 + 0.25 * float(h.k)
			ci.draw_arc(me, rr, a - span, a + span, 10, Color(col, 0.85 * k), lw * (2.0 + 2.0 * float(h.k)))
			var tip := me + Vector2.from_angle(a) * (rr + 9.0)
			ci.draw_colored_polygon(PackedVector2Array([tip, me + Vector2.from_angle(a - 0.14) * (rr + 2.0), me + Vector2.from_angle(a + 0.14) * (rr + 2.0)]), Color(col, 0.9 * k))
