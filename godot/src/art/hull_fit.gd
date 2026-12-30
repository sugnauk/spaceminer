extends RefCounted
## Fitted parts on the player's voxel hull: fixed combat guns, crewed
## turrets, radiator wings from the fitted cooling and a sensor mast from the
## fitted scanner (art/voxel/pipeline/hull_fittings.py builds the models and
## each hull's mount points; ship_guns.py there has a gun for each type and
## size, and the railgun's charge frames). Cargo pods (voxel_world.draw_cargo_pods) and
## mining laser heads (mining_fx.gd) are drawn by their own modules. Visual
## only: it reads the ship and never changes it.
## Reached as g.vworld.fit.

const BARREL_KICK := 5.0         # px a turret's barrel runs back
const TURRET := {"S": "vx_fit_turret_s", "M": "vx_fit_turret_m", "L": "vx_fit_turret_l", "XL": "vx_fit_turret_xl"}
const GUN_KICK := {"laser": 1.0, "cannon": 3.0, "scatter": 3.5, "rail": 4.5, "distort": 1.5}   # px a shot throws the gun back
const BARREL_Z := 4.5            # height of a fixed gun's barrel over its mount (model px)
const TURRET_RANGE := 320.0      # crewed turrets engage inside this (combat.step_player)
const TURRET_ARC := 2.4          # radians either side of the nose a turret can traverse
## Radiator wings and masts are built at small-ship size; bigger hulls carry
## them larger so they still read against the hull.
const KIT_K := {"S": 1.0, "M": 1.15, "L": 1.4, "XL": 1.8, "X": 2.1}
## Hulls whose turrets stay under their doors until there is something to shoot.
const FOLDS := ["goshawk"]

const Parts := preload("res://src/art/ship_parts.gd")

var g
var parts                        # Parts: drills, claws, missiles and the rest that moves
var aims: Array = []             # turret angles, relative to the hull's facing
var kick: Array = []             # turret recoil 0..1, per turret
var side: Array = []             # which of a turret's barrels fired last, 1 or -1
var gun_kick: Array = []         # fixed guns' recoil 0..1, per hardpoint
var up := 0.0                    # how far folding turrets are out of their doors, 0..1
var last_t := -1.0
var foe_p = null                 # Vector2 of the turrets' target this frame, or null

func _init(game):
	g = game
	parts = Parts.new(game)

## Model tier (a, b, c) from an equipment slot's index: the first item, the
## next two, then the rest.
static func tier(idx: int) -> String:
	return "a" if idx <= 0 else ("b" if idx <= 2 else "c")

static func rad_model(S: Dictionary) -> String:
	return "vx_fit_rad_" + tier(int(S.get("equipment", {}).get("cooling", 0)))

static func dish_model(S: Dictionary) -> String:
	return "vx_fit_dish_" + tier(int(S.get("equipment", {}).get("scanner", 0)))

## The model of a fixed gun; charge 0..1 lights the railgun's cells.
static func gun_model(kind: String, size: String, charge := 0.0) -> String:
	var nm := "vx_fit_gun_%s_%s" % [kind, size.to_lower()]
	if kind == "rail" and charge > 0.05:
		nm += "_c%d" % clampi(ceili(charge * 3.0 - 0.05), 1, 3)
	return nm

## The gun type on each hardpoint of the hull you fly (ship_guns.gd fit()).
static func kinds(S: Dictionary) -> Array:
	return S.get("sguns", {}).get("fit", {}).get(str(int(S.get("hull_id", 0))), [])

static func kind_at(ks: Array, i: int) -> String:
	var k := str(ks[i]) if i < ks.size() else "laser"
	return k if GUN_KICK.has(k) else "laser"

## Combat gun and turret sizes on a hull (mining mounts left out).
static func sizes(h: Dictionary, key: String) -> Array:
	var out: Array = []
	for sz in h.get(key, []):
		if not str(sz).ends_with("m"):
			out.append(str(sz))
	return out

## Mount points of a kind on a hull model: [x, y, hull height] in model px.
static func mounts(v, hull: String, key: String) -> Array:
	var s = v.sprite(hull)
	return s.anchors.get(key, []) if s != null else []

## Draw a hull's fittings. pos/ang/sc place the hull as it was drawn, lift is
## the hull's own height off the ground plane and order its sort key. aim:
## turret angles relative to the hull (empty = all facing forward). heat 0..1
## warms the radiator fins and, high up, the fixed guns. guns_back: each fixed gun's recoil; charge: the
## railgun's, 0..1; out: how far folding turrets (FOLDS) are up, 0..1.
static func draw_on(v, S: Dictionary, h: Dictionary, hull: String, pos: Vector2, ang: float, sc: float,
		lift: float, order: float, tint: Color, aim: Array = [], recoil: Array = [], heat := 0.0, t := 0.0,
		guns_back: Array = [], charge := 0.0, out := 0.0):
	var k := 0
	var ks := kinds(S)
	for key in ["fit_gun", "fit_turret"]:
		var ms: Array = mounts(v, hull, key)
		var szs: Array = sizes(h, "guns" if key == "fit_gun" else "turrets")
		var tall := out if key == "fit_turret" and FOLDS.has(str(h.get("key", ""))) else 1.0
		if tall < 0.05:
			continue
		for i in range(mini(ms.size(), szs.size())):
			var m: Array = ms[i]
			var a := ang
			var back := 0.0
			var model := ""
			if key == "fit_gun":
				var gk := kind_at(ks, i)
				model = gun_model(gk, szs[i], charge)
				back = float(guns_back[i]) * float(GUN_KICK[gk]) if i < guns_back.size() else 0.0
			else:
				model = str(TURRET.get(szs[i], TURRET["S"]))
				a += float(aim[i]) if i < aim.size() else 0.0
			var p: Vector2 = pos + (Vector2(m[0], m[1]) * sc).rotated(ang) - Vector2.from_angle(a) * back * sc
			if key == "fit_turret":
				put_turret(v, model, p, a, sc * lerpf(0.6, 1.0, tall), tint, lift + float(m[2]) * sc, order + 1.0 + k * 0.01, float(recoil[i]) if i < recoil.size() else 0.0)
			else:
				var hot := tint                  # the metal glows (flight/gun_heat.gd)
				hot.b = maxf(tint.b, clampf((heat - 0.35) / 0.65, 0.0, 1.0) * 0.95)
				v.put(model, p, a, sc, hot, lift + float(m[2]) * sc, order + 1.0 + k * 0.01)
			k += 1
	var rad := rad_model(S)
	var kk: float = sc * float(KIT_K.get(str(h.get("cls", "S")), 1.0))
	for m in mounts(v, hull, "fit_rad"):
		# the wing's fins reach to starboard; the port wing is turned round
		var a := ang + (PI if float(m[1]) < 0.0 else 0.0)
		var p: Vector2 = pos + (Vector2(m[0], m[1]) * sc).rotated(ang)
		var rt := tint
		rt.b = clampf(heat, 0.0, 1.0) * 0.35
		v.put(rad, p, a, kk, rt, lift + float(m[2]) * sc, order + 0.9 + k * 0.01)
		k += 1
	for m in mounts(v, hull, "fit_dish"):
		var p: Vector2 = pos + (Vector2(m[0], m[1]) * sc).rotated(ang)
		v.put(dish_model(S), p, ang + sin(t * 0.35) * 1.2, kk, tint, lift + float(m[2]) * sc, order + 1.0 + k * 0.01)
		k += 1

## A crewed turret, its barrels thrown back one at a time: kick 0..1, below 0
## for the starboard barrel.
static func put_turret(v, model: String, p: Vector2, a: float, sc: float, tint: Color, lift: float, order: float, kicked := 0.0):
	var barrel := model.replace("_turret_", "_barrel_")
	if not v.has_sprite(barrel):
		v.put(model, p, a, sc, tint, lift, order)
		return
	var tips: Array = v.sprite(model).anchors.get("tip", [])
	for t in tips:
		var s := 1.0 if float(t[1]) > 0.0 else -1.0
		var back := maxf(0.0, kicked * s) * BARREL_KICK
		v.put(barrel, p + Vector2(-back, float(t[1])).rotated(a) * sc, a, sc, tint, lift, order - 0.005)
	v.put(model.replace("_turret_", "_housing_"), p, a, sc, tint, lift, order)

## The turrets' target: the nearest hostile warship in range while a crew mans
## them (the same pick as combat.step_player).
func _foe():
	if g.get("pilot") == null or not g.pilot.crewed():
		return null
	var best = null
	var bd := TURRET_RANGE * TURRET_RANGE
	for s in g.S.worlds[int(g.S.current)].get("warships", []):
		if g.combat.foe_of_player(s) and g.pilot.targetable(s):
			var d2: float = s.p.distance_squared_to(g.S.player)
			if d2 < bd:
				bd = d2
				best = s.p
	return best

## Turrets swing onto the target (or sweep slowly when idle) and kick as
## they fire.
func step():
	var now: float = g.time
	var dt := clampf(now - last_t, 0.0, 0.1) if last_t >= 0.0 else 0.0
	last_t = now
	var n: int = sizes(g.db.hull(int(g.S.hull_id)), "turrets").size()
	aims.resize(n)
	kick.resize(n)
	side.resize(n)
	for i in range(gun_kick.size()):
		gun_kick[i] = maxf(0.0, float(gun_kick[i]) - dt * 6.0)
	foe_p = _foe() if n > 0 else null
	up = move_toward(up, 1.0 if foe_p != null else 0.0, dt * 2.5)
	var face := float(g.S.facing)
	for i in range(n):
		if aims[i] == null:
			aims[i] = 0.0
			kick[i] = 0.0
			side[i] = 1.0
		var want := sin(now * 0.4 + i * 1.7) * 0.6
		if foe_p != null:
			want = clampf(wrapf(((foe_p as Vector2) - g.S.player).angle() - face, -PI, PI), -TURRET_ARC, TURRET_ARC)
			# alternate turrets fire a beat apart
			if int(now * 6.0 + i) % 2 == 0 and float(kick[i]) < 0.2:
				kick[i] = 1.0
				side[i] = -float(side[i])
		aims[i] = lerp_angle(float(aims[i]), want, minf(1.0, dt * (7.0 if foe_p != null else 1.5)))
		kick[i] = maxf(0.0, float(kick[i]) - dt * 7.0)

## A fixed gun fired: throw it back on its mount.
func fired(i: int):
	while gun_kick.size() <= i:
		gun_kick.append(0.0)
	gun_kick[i] = 1.0

func draw_voxel(v):
	step()
	var vw = g.vworld
	var heat: float = g.gheat.frac()
	var back: Array = []
	for i in range(kick.size()):
		back.append(float(kick[i]) * float(side[i]))
	draw_on(v, g.S, g.db.hull(int(g.S.hull_id)), vw.hull_name(), g.S.player, float(g.S.facing), vw.hull_scale(),
		0.0, float(g.S.player.y), vw.paint_tint(), aims, back, heat, g.time,
		gun_kick, g.sguns.charge_frac() if g.get("sguns") != null else 0.0, up)

## Barrel mouth of the nearest turret to a target (ground plane), for the
## turrets' tracer lines; the hull centre when the hull has none.
func turret_muzzle(to: Vector2) -> Vector2:
	var out: Array = []
	for i in range(sizes(g.db.hull(int(g.S.hull_id)), "turrets").size()):
		out.append_array(tips("fit_turret", i))
	if out.is_empty():
		out = parts.ring_tips()
	return _nearest(out, to)

## Barrel mouth of the fixed gun nearest a target.
func gun_muzzle(to: Vector2) -> Vector2:
	var out: Array = []
	for i in range(sizes(g.db.hull(int(g.S.hull_id)), "guns").size()):
		out.append_array(tips("fit_gun", i))
	return _nearest(out, to)

func _nearest(pts: Array, to: Vector2) -> Vector2:
	return nearest(pts, to, g.S.player)

static func nearest(pts: Array, to: Vector2, best: Vector2) -> Vector2:
	var bd := INF
	for p in pts:
		var d: float = (p as Vector2).distance_squared_to(to)
		if d < bd:
			bd = d
			best = p
	return best

## Height of gun i's barrel over the flight plane (world px), 0 if not drawn.
func gun_lift(i: int) -> float:
	var vw = g.vworld
	if vw == null or not vw.ship_shown():
		return 0.0
	var ms: Array = mounts(vw.layer, vw.hull_name(), "fit_gun")
	return (float(ms[i][2]) + BARREL_Z) * vw.hull_scale() if i < ms.size() else 0.0

## World positions of the barrel mouths of gun or turret i on the hull you
## fly ([] when it isn't drawn or has no such mount).
func tips(key: String, i: int) -> Array:
	var vw = g.vworld
	if vw == null or not vw.ship_shown():
		return []
	var v = vw.layer
	var ms: Array = mounts(v, vw.hull_name(), key)
	var szs: Array = sizes(g.db.hull(int(g.S.hull_id)), "guns" if key == "fit_gun" else "turrets")
	var sc: float = vw.hull_scale()
	var ang := float(g.S.facing)
	if i >= mini(ms.size(), szs.size()):
		# a gun with no mount is the one the hull is built round (the Floe's
		# harpoon): it fires from the muzzle after the pair on the flanks
		var own: Array = v.anchor(vw.hull_name(), "muzzle", g.S.player, ang, sc) if key == "fit_gun" and i < szs.size() else []
		return own.slice(2)
	var p: Vector2 = g.S.player + (Vector2(ms[i][0], ms[i][1]) * sc).rotated(ang)
	if key == "fit_gun":
		return v.anchor(gun_model(kind_at(kinds(g.S), i), szs[i]), "tip", p, ang, sc)
	var a := ang + (float(aims[i]) if i < aims.size() and aims[i] != null else 0.0)
	return v.anchor(str(TURRET.get(szs[i], TURRET["S"])), "tip", p, a, sc)
