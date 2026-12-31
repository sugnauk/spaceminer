extends RefCounted
## Missions play item 7, part 1: night fights on planet surface jobs.
## Static helpers over the surface scene `s` (src/planets/surface.gd), like
## site_dark.gd, so the scene only carries hooks:
##
##   look(s, lk)     the mission look turned to night (before the sky is made)
##   setup(s)        after the site is built: flares, the suit light
##   step(s, dt)     every frame: flares in the air and burning, how far off
##                   they spot you, the enemy's flares
##   throw(s)        the flare key (G / LS): a flare at the cursor
##   sight(s)        surface see_r(): the share of their reach
##   lights(s, v)    burning flares and your suit light on bodies and props
##   fx(s, vt)       flares in flight, burning cores
##   hud(s)          a Suit HUD line: lit or dark
##
## A job rolls `night` when it is offered (ground.gd surface_offer; old
## contracts have none and play by day). At night the site is moonlit and
## dark away from its own fires and floodlights. In the dark they only spot
## you at SIGHT_DARK of their reach (SIGHT_LAMP with your suit light on);
## standing in a flare's or a lamp's light, or shooting, they see you as
## far as by day. You carry FLARES: throw one to light a stretch of ground
## for BURN_T and see who is waiting there. They have flares too: once they
## know you are about and can't see you, one of them puts a red flare up
## over where you were.

const SiteDark := preload("res://src/stations/site_dark.gd")

const FLARES := 3                   # flares a night job starts you with (+1 from tier 4)
const THROW_R := 300.0              # wu
const FLY_T := 0.9                  # s in the air
const BURN_T := 22.0                # s a flare burns
const FADE_T := 4.0                 # s of the burn spent dying down
const FLARE_R := 230.0              # wu a flare lights
const ARC := 70.0                   # wu up at the top of the throw
const SIGHT_DARK := 0.38            # share of their reach in the dark, suit light off
const SIGHT_LAMP := 0.7             # ... with your suit light on
const SHOT_SHOW := 2.0              # s a shot gives you away
const LAMP_LIT := 0.55              # share of a lamp's reach that counts as lit
const ENEMY_CD := 16.0              # s between their flares
const ENEMY_REACH := 760.0          # they only flare for you this close
const MINE := Color(1.0, 0.86, 0.66)
const THEIRS := Color(1.0, 0.3, 0.18)

## Moonlight: a low, pale-blue moon, deep blue shadow, a navy sky. Airless
## worlds keep their black sky.
const NIGHT := {"sun_dir": Vector3(0.45, 0.24, 0.86), "sun_col": Color(0.6, 0.72, 1.0), "sun_power": 0.26, "amb_col": Color(0.045, 0.055, 0.1),
	"fill_col": Color(0.09, 0.11, 0.2), "rim_col": Color(0.45, 0.55, 1.0), "zenith": Color(0.01, 0.015, 0.045), "haze": Color(0.07, 0.09, 0.18),
	"ranges": Color(0.05, 0.06, 0.11), "fog": Color(0.06, 0.08, 0.17, 0.35)}

## Is this a night job (the contract says so)?
static func is_night(s) -> bool:
	return not s.contract.is_empty() and bool(s.contract.get("night", false)) and str(s.map.get("kind", "")) != "city"

static func on(s) -> bool:
	return not s.night.is_empty()

static func look(s, lk: Dictionary):
	var airless := int(s.map.biome) == 1
	for k in NIGHT:
		if airless and k in ["zenith", "haze", "ranges", "fog"]:
			continue
		lk[k] = NIGHT[k]
	# the site's own lamps carry further in the dark
	lk.lamp_k = maxf(1.1, float(lk.get("lamp_k", 0.35)) * 1.3)
	lk.lamp_r = maxf(170.0, float(lk.get("lamp_r", 110.0)))
	if not lk.has("lamp") or (lk.lamp as Color).get_luminance() > 0.8:
		lk.lamp = Color(1.0, 0.78, 0.5)

static func setup(s):
	s.night = {}
	if not is_night(s):
		return
	s.night = {"flares": FLARES + (1 if int(s.tier_n()) >= 4 else 0), "list": [], "cd": 4.0, "sight": 1.0, "lit": false,
		"hinted": false, "first": true}
	SiteDark.setup(s)              # the suit light: on as you step off the ramp

# ------------------------------------------------------------- every frame

static func step(s, dt: float):
	if not on(s):
		return
	var n: Dictionary = s.night
	for f in n.list:
		f.t = float(f.t) + dt
		if float(f.t) < FLY_T:
			f.p = (f.p0 as Vector2).lerp(f.p1, float(f.t) / FLY_T)
		else:
			f.p = f.p1
	n.list = (n.list as Array).filter(func(f): return float(f.t) < FLY_T + BURN_T)
	# how far off they spot you
	var lit := lit_at(s, s.player.p)
	n.lit = lit
	var shot: bool = s.t - float(s.player.get("last_shot", -99.0)) < SHOT_SHOW
	var d: Dictionary = s.dark
	if lit or shot:
		n.sight = 1.0
	elif bool(d.get("on", false)):
		n.sight = SIGHT_LAMP
	else:
		n.sight = SIGHT_DARK
	if not d.is_empty():
		d.dark = 0.25 if lit else 0.9
		d.sight = 1.0
		if bool(d.on):
			SiteDark._cast(s)
		SiteDark._beam(s)
		if d.beam != null:
			# drawn on the ground you stand on (station decks are flat), and
			# under the voxels so it doesn't wash over your ship's hull
			var bn: Node2D = d.beam
			bn.position = Vector2(0, -s.ground_lift(s.player.p) * s.vox.view_tan)
			if bn.get_index() > s.vox.get_index():
				s.world.move_child(bn, s.vox.get_index())
	if not bool(n.hinted) and s.t > 1.5:
		n.hinted = true
		s.g.notify(s.g.controls.fill("Night op. {foot_flare} throws a flare to light the ground (%d carried); {suit_light} switches your suit light: off, they only spot you up close" % int(n.flares)), Color("#a7e2d6"))
	_theirs(s, dt)
	var gn := _glow_node(s)
	if gn != null:
		gn.queue_redraw()

## Their flares: someone who knows you are about but can't see you puts a
## red flare up over you (the first one goes up as soon as they're alerted).
static func _theirs(s, dt: float):
	var n: Dictionary = s.night
	n.cd = float(n.cd) - dt
	if float(n.cd) > 0.0 or s.dead or s.leaving or s.duel.shut_in():
		return
	var who = null
	for e in s.enemies:
		if e.dead or str(e.state) != "fight" or s.flies(e) or e.get("rival", false) or str(e.get("role", "")) == "turret":
			continue
		if e.p.distance_to(s.player.p) > ENEMY_REACH:
			continue
		if bool(n.first) or not s.sees(e):
			who = e
			break
	if who == null:
		return
	var to: Vector2 = s.player.p + Vector2.from_angle(s.rng.randf() * TAU) * s.rng.randf_range(20.0, 70.0)
	_add(s, who.p, to, false)
	n.cd = ENEMY_CD
	if bool(n.first):
		n.first = false
		s.g.notify("They've put up a flare: you're lit. Get out of the light", Color("#ff8a4a"))
	s.g.audio.play("tick", Vector2.ZERO, -2.0)

## The flare key: one at the cursor (ahead of you on a pad).
static func throw(s) -> bool:
	if not on(s):
		return false
	var n: Dictionary = s.night
	if s.dead or s.driving() or float(s.player.roll) > 0.0:
		return false
	if int(n.flares) <= 0:
		if s.t - float(s.player.get("flare_warn", -9.0)) > 2.0:
			s.player.flare_warn = s.t
			s.g.notify("Out of flares", Color("#ffb347"))
		return false
	var to: Vector2 = s.player.p + s.aim * 220.0
	if not s.g.smoke and s.g.controls.device != "pad" and not s.g.touch:
		to = s.mouse_room()
	n.flares = int(n.flares) - 1
	_add(s, s.player.p, to, true)
	s.g.audio.play("clamp", Vector2.ZERO, -4.0)
	return true

static func _add(s, from: Vector2, to: Vector2, mine: bool):
	var d := to - from
	if d.length() > THROW_R:
		d = d.normalized() * THROW_R
	var land := from + d
	# it comes down on the ground, not in a cliff face or off the map
	var k := 0
	while not s.floor_at(land) and k < 20:
		land = land.lerp(from, 0.15)
		k += 1
	s.night.list.append({"p0": from, "p1": land, "p": from, "t": 0.0, "mine": mine})

## Is p in light: a burning flare's, or one of the site's lamps or fires?
static func lit_at(s, p: Vector2) -> bool:
	for f in s.night.get("list", []):
		if float(f.t) >= FLY_T and p.distance_to(f.p) < FLARE_R * 0.8 * _fade(f):
			return true
	for l in s.terrain.lamps:
		if p.distance_to(l[0]) < float(l[2]) * LAMP_LIT:
			return true
	return false

## A burning flare's strength: full, then dying down over its last FADE_T.
static func _fade(f: Dictionary) -> float:
	var left := FLY_T + BURN_T - float(f.t)
	return clampf(left / FADE_T, 0.0, 1.0)

static func sight(s) -> float:
	return float(s.night.get("sight", 1.0)) if on(s) and not s.wits.beam else 1.0

static func flares(s) -> int:
	return int(s.night.get("flares", 0)) if on(s) else 0

# ------------------------------------------------------------- drawing

## Live lights: the nearest burning flares, then your suit light's beam
## (at the ground's height, which site_dark.gd's station version isn't).
## Called first in draw_room so they get light slots.
static func lights(s, v):
	if not on(s):
		return
	var burning: Array = (s.night.list as Array).filter(func(f): return float(f.t) >= FLY_T)
	burning.sort_custom(func(a, b): return (a.p as Vector2).distance_to(s.player.p) < (b.p as Vector2).distance_to(s.player.p))
	for i in range(mini(3, burning.size())):
		var f: Dictionary = burning[i]
		var fl := 0.85 + 0.15 * sin(float(s.t) * 23.0 + float(i) * 2.0)
		v.add_light(f.p, 26.0 + s.ground_lift(f.p), FLARE_R, MINE if f.mine else THEIRS, 1.9 * _fade(f) * fl)
	for f in s.night.list:
		if float(f.t) < FLY_T:
			v.add_light(f.p, 30.0 + s.ground_lift(f.p) + _arc(f), 70.0, MINE if f.mine else THEIRS, 0.9)
			break
	var d: Dictionary = s.dark
	if d.is_empty() or not bool(d.get("on", false)) or s.dead:
		return
	var o: Vector2 = s.player.p
	for st in [[70.0, 80.0, 1.0], [150.0, 110.0, 0.8]]:
		var q: Vector2 = o + s.aim * float(st[0])
		v.add_light(q, 22.0 + s.ground_lift(q), float(st[1]), Color(0.9, 0.94, 1.0), float(st[2]) * float(d.get("dark", 0.9)))

static func _arc(f: Dictionary) -> float:
	var k := clampf(float(f.t) / FLY_T, 0.0, 1.0)
	return ARC * 4.0 * k * (1.0 - k)

## Flares in the air, and the white-hot core and the glow on the ground of
## the burning ones, over the voxels.
static func fx(s, vt: float):
	if not on(s):
		return
	var n = s.fx_node
	for f in s.night.list:
		var col: Color = MINE if f.mine else THEIRS
		var p: Vector2 = f.p
		var lift := Vector2(0, -(s.ground_lift(p) + 4.0) * vt)
		if float(f.t) < FLY_T:
			var up := Vector2(0, -(_arc(f) + 20.0) * vt)
			n.draw_circle(p + lift + up, 3.0, Color(1, 1, 1, 0.95))
			n.draw_circle(p + lift + up, 7.0, Color(col, 0.4))
			continue
		var k := _fade(f)
		var fl := 0.8 + 0.2 * sin(float(s.t) * 31.0 + p.x)
		var c := p + lift
		n.draw_circle(c, 9.0 * k * fl, Color(col, 0.55))
		n.draw_circle(c, 3.5 * k, Color(1.0, 1.0, 0.95, 0.95))
		# sparks spitting off it
		for j in range(3):
			var a := float(s.t) * 7.0 + float(j) * 2.1 + p.y
			var sp := c + Vector2(cos(a), sin(a) * 0.6 - 1.4) * (5.0 + fmod(float(s.t) * 30.0 + float(j) * 7.0, 9.0))
			n.draw_circle(sp, 1.2, Color(1.0, 0.9, 0.6, 0.8 * k))

## The glow on the ground round each burning flare, added over the ground
## (the baked terrain takes no live light) in a node of its own under the
## voxels (which take the flare's live light).
static func _glow_node(s) -> Node2D:
	var gn = s.night.get("glow")
	if gn == null and s.fx_node != null:
		gn = Node2D.new()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		gn.material = mat
		gn.draw.connect(func(): _draw_glow(s, gn))
		s.world.add_child(gn)
		s.world.move_child(gn, s.vox.get_index())
		s.night.glow = gn
	return gn

static var _soft: GradientTexture2D

static func _draw_glow(s, n: Node2D):
	var vt: float = s.vox.view_tan
	if s.map.has("lair"):              # a boss's own ground: whatever shines in the fight, shines on it
		if _soft == null:
			_soft = GradientTexture2D.new()
			_soft.width = 128
			_soft.height = 128
			_soft.fill = GradientTexture2D.FILL_RADIAL
			_soft.fill_from = Vector2(0.5, 0.5)
			_soft.fill_to = Vector2(1.0, 0.5)
			_soft.gradient = Gradient.new()
			_soft.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			_soft.gradient.colors = PackedColorArray([Color.WHITE, Color(0.42, 0.42, 0.42), Color.BLACK])
		for l in s.vox.lights:
			var rad := Vector2(1.0, 0.92) * float(l[2]) * 0.95
			var c: Vector2 = (l[0] as Vector2) - Vector2(0, s.ground_lift(l[0]) * vt)
			n.draw_texture_rect(_soft, Rect2(c - rad, rad * 2.0), false, Color(l[3]) * minf(0.55, float(l[4]) * 0.24))
	for f in s.night.list:
		if float(f.t) < FLY_T:
			continue
		var col: Color = MINE if f.mine else THEIRS
		var p: Vector2 = f.p
		var k := _fade(f)
		var fl := 0.85 + 0.15 * sin(float(s.t) * 23.0 + p.x)
		var c := p - Vector2(0, s.ground_lift(p) * vt)
		var pts := 28
		# a bright pool, then a wide soft fall-off
		for ring in [[FLARE_R * 0.45, 0.34], [FLARE_R * 1.0, 0.2]]:
			var rad: float = float(ring[0]) * (0.6 + 0.4 * k)
			var c0 := Color(col.r, col.g, col.b, float(ring[1]) * k * fl)
			var c1 := Color(col.r, col.g, col.b, 0.0)
			for i in range(pts):
				var a0 := TAU * float(i) / pts
				var a1 := TAU * float(i + 1) / pts
				var q0 := c + Vector2(cos(a0) * rad, sin(a0) * rad * 0.9)
				var q1 := c + Vector2(cos(a1) * rad, sin(a1) * rad * 0.9)
				n.draw_polygon(PackedVector2Array([c, q0, q1]), PackedColorArray([c0, c1, c1]))

## A Suit HUD line for the night: [text, colour], or [] by day.
static func hud(s) -> Array:
	if not on(s):
		return []
	var n: Dictionary = s.night
	var tail := "  ·  flares %d" % int(n.flares)
	if bool(n.lit):
		return ["Night op: you're in the light, they can see you" + tail, Color("#ffb347")]
	if bool(s.dark.get("on", false)):
		return ["Night op: dark, but your suit light shows" + tail, Color("#a7e2d6")]
	return ["Night op: dark, hard to spot" + tail, Color("#8fe07a")]
