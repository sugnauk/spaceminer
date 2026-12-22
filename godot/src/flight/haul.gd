extends RefCounted
## Cargo raids in space (v0.38): loader drones haul loose crates into your
## cargo grid.
##
## Bulk cargo (ore, trade goods, contraband) that ends up loose in space
## floats as crates: a cargo ship you board breaks its hold open, one you blow
## apart scatters what survives. Nothing teleports into your hold any more.
##
##  * Crates drift where they spilled. Fly near and press the haul key
##    (the interact key, {use}) to tag every loose crate in TAG_RANGE: your loader drones
##    launch from the hull, fly to each tagged crate, clamp it, and carry it
##    back to the cargo pods, where it is loaded into the open hold
##    (hold.load_units). You fly and fight while they work. The pod's lid
##    slides open for each crate (lid()).
##  * Drones per hull (bays()): none on ships with a hold under MIN_CELLS
##    (fighters, scouts); one, plus one per BAY_CELLS cells, up to MAX_BAYS;
##    a salvage hull (the Scrapjaw) carries one more.
##  * A full hold sends the drone back out to let the crate go beside you,
##    untagged. Fly further than LEASH from a drone and it drops its crate
##    and comes home. Docking or jumping out calls every drone in: crates
##    still out there are lost.
##  * A crate can carry a contract id (job): merc.on_hauled() counts it
##    towards a heist.
##
## Runtime only (crates and drones don't outlive the system); S.haul keeps
## the career counts.

const CargoFx := preload("res://src/art/cargo_fx.gd")

var g
var store_key := "haul"

const TAG_RANGE := 520.0
const LEASH := 1500.0
const MIN_CELLS := 10
const BAY_CELLS := 24
const MAX_BAYS := 4
const OUT_SPEED := 300.0
const BACK_SPEED := 210.0
const CLAMP_T := 0.9
const STOW_T := 0.7
const MAX_CRATES := 12
const DRIFT_DAMP := 0.35
const SCATTER_KEEP := 0.6       # share of the cargo that survives a kill
const LIFE := 900.0             # untouched crates drift off after this
const CRATE_SC := 0.72          # a loose crate's size
const REACH := 15.0             # how far ahead of a drone its jaws hold a crate
const BURN := 2.4               # s a crate blown out of a ship burns for

var crates: Array = []          # {id, p, v, a, spin, item, n, tag, job, t, held}
var drones: Array = []          # {i, p, a, st, crate, t, off}
var wi := -1
var next_id := 1
var rng := RandomNumberGenerator.new()
var _launch_t := 0.0
var lids := {}                  # cargo pod -> how far its lid is open, 0 to 1

func _init(game):
	g = game
	rng.seed = 2207

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"crates": 0, "units": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------------ drones

## Loader drones aboard the current hull.
func bays() -> int:
	if g.get("hold") == null:
		return 0
	var c: int = g.hold.cells()
	if c < MIN_CELLS:
		return 0
	var n := mini(MAX_BAYS, 1 + c / BAY_CELLS)
	if float(g.db.hull(int(g.S.hull_id)).get("salvage", 0.0)) > 1.0:
		n += 1
	return n

## Where a drone docks: the cargo pods on the hull (behind the cockpit).
func dock_point(i: int) -> Vector2:
	var ang := float(g.S.facing)
	var mounts: Array = []
	if g.get("vworld") != null and g.vworld != null:
		mounts = g.vworld.pod_mounts()
	var local := Vector2(-18.0, (8.0 if i % 2 == 0 else -8.0))
	if not mounts.is_empty():
		local = (mounts[i % mounts.size()] as Vector2) * float(g.vworld.hull_scale())
	return (g.S.player as Vector2) + local.rotated(ang)

## How far open the lid of cargo pod i is: it opens as a drone brings a crate
## in and shuts behind it (voxel_world.gd draw_cargo_pods).
func lid(i: int) -> float:
	return float(lids.get(i, 0.0))

func _step_lids(dt: float):
	var n := 0
	if g.get("vworld") != null and g.vworld != null:
		n = g.vworld.pod_mounts().size()
	if n == 0:
		return
	var want := {}
	for d in drones:
		if str(d.st) == "stow" or (str(d.st) == "carry" and (d.p as Vector2).distance_to(dock_point(int(d.i))) < 130.0) or (str(d.st) == "out" and float(d.age) < 0.4):
			want[int(d.i) % n] = true
	for i in range(n):
		lids[i] = move_toward(lid(i), 1.0 if want.has(i) else 0.0, dt * 2.8)

func busy() -> int:
	var n := 0
	for d in drones:
		if str(d.st) != "dock":
			n += 1
	return n

func _sync_drones():
	var n := bays()
	while drones.size() < n:
		var i := drones.size()
		drones.append({"i": i, "p": dock_point(i), "a": float(g.S.facing), "st": "dock", "crate": -1, "t": 0.0, "age": 0.0})
	while drones.size() > n:
		var d: Dictionary = drones.pop_back()
		_drop(d)

# ------------------------------------------------------------------ crates

## Hold item ids and units carried by a ship from combat.gd (merc traders,
## raided traffic): {item id: units}.
static func ship_items(o: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in o.get("items", {}):
		out[str(k)] = int(out.get(str(k), 0)) + int(o.items[k])
	for k in o.get("goods", {}):
		out["goods:" + str(k)] = int(out.get("goods:" + str(k), 0)) + int(o.goods[k])
	for k in o.get("drugs", {}):
		out["illicit:" + str(k)] = int(out.get("illicit:" + str(k), 0)) + int(o.drugs[k])
	return out

## Break a load into crates at p. scatter: blown apart (crates fly out and
## some of the cargo is lost) rather than spilled from an opened hold.
func spill(at_wi: int, p: Vector2, items: Dictionary, scatter: bool, job := -1) -> int:
	if at_wi != wi:
		clear()
		wi = at_wi
	var lots: Array = []
	var total := 0
	for k in items:
		var n := int(items[k])
		if scatter:
			n = int(floor(float(n) * SCATTER_KEEP))
		if n > 0:
			lots.append([str(k), n])
			total += n
	if lots.is_empty():
		return 0
	# one crate per few units, never more than MAX_CRATES for the whole load
	var cu := int(g.ship.CELL_UNITS) if g.get("ship") != null else 3
	var per := maxi(cu * 2, int(ceil(float(total) / float(MAX_CRATES))))
	var made := 0
	for l in lots:
		var left: int = l[1]
		while left > 0:
			var n := mini(left, per)
			left -= n
			var a := rng.randf() * TAU
			var r := rng.randf_range(10.0, 34.0) if not scatter else rng.randf_range(6.0, 20.0)
			var v := Vector2.from_angle(a) * (rng.randf_range(4.0, 14.0) if not scatter else rng.randf_range(30.0, 70.0))
			crates.append({"id": next_id, "p": p + Vector2.from_angle(a) * r, "v": v, "a": rng.randf() * TAU,
				"spin": rng.randf_range(-0.6, 0.6), "item": str(l[0]), "n": n, "tag": false, "job": job, "t": 0.0, "held": -1,
				"roll": a, "hot": BURN if scatter else 0.0})
			next_id += 1
			made += 1
	if made > 0 and g.get("vworld") != null and g.vworld != null and g.get("blasts") != null and g.blasts.ready():
		g.blasts.scraps(p, 26.0, 6 + made)       # bits of the hold come out with them
	return made

## Crates loose in this system and not on a drone.
func loose() -> Array:
	var out: Array = []
	if wi != int(g.S.current):
		return out
	for c in crates:
		if int(c.held) < 0:
			out.append(c)
	return out

func crate(id: int) -> Dictionary:
	for c in crates:
		if int(c.id) == id:
			return c
	return {}

func near(r := TAG_RANGE) -> Array:
	var out: Array = []
	for c in loose():
		if (c.p as Vector2).distance_to(g.S.player) <= r:
			out.append(c)
	return out

func label(c: Dictionary) -> String:
	var info: Dictionary = g.hold.item_info(str(c.item)) if g.get("hold") != null else {"name": str(c.item)}
	return "%s x%d" % [str(info.name), int(c.n)]

## The haul key: tag every loose crate in range (pressed again with all of
## them tagged, it calls the drones off).
func tag_near() -> int:
	var cs := near()
	if cs.is_empty():
		g.notify("No loose cargo in drone range", Color("#ffd27a"))
		return 0
	if bays() == 0:
		g.notify("This hull has no loader drones (a hold of %d cells or more carries them)" % MIN_CELLS, Color("#ff8a4a"))
		return 0
	var n := 0
	for c in cs:
		if not c.tag:
			c.tag = true
			n += 1
	if n == 0:
		for c in cs:
			c.tag = false
		g.notify("Drones called off: the crates stay where they are", Color("#ffd27a"))
		return 0
	g.notify("%d crate%s tagged: %d loader drone%s on the way" % [n, "" if n == 1 else "s", bays(), "" if bays() == 1 else "s"], Color("#8fd8ff"))
	if g.get("audio") != null:
		g.audio.play("clamp", Vector2.ZERO, -10.0)
	return n

func tagged_left() -> int:
	var n := 0
	for c in crates:
		if c.tag:
			n += 1
	return n

func clear():
	crates.clear()
	for d in drones:
		d.st = "dock"
		d.crate = -1

func _drop(d: Dictionary):
	var c := crate(int(d.crate))
	if not c.is_empty():
		c.held = -1
		c.p = d.p
		c.v = Vector2.ZERO
	d.crate = -1

# ------------------------------------------------------------------ step

func step(dt: float, docked: bool):
	var cur := int(g.S.current)
	if cur != wi:
		if busy() > 0 or tagged_left() > 0:
			g.notify("Loader drones recalled: crates left behind are lost", Color("#ff8a4a"))
		clear()
		wi = cur
	if docked:
		if busy() > 0:
			var lost := 0
			for d in drones:
				if int(d.crate) >= 0:
					lost += 1
			g.notify("Docking: loader drones recalled%s" % (", %d crate%s let go" % [lost, "" if lost == 1 else "s"] if lost > 0 else ""), Color("#ffd27a"))
		for d in drones:
			_drop(d)
			d.st = "dock"
		return
	_sync_drones()
	# crates drift and tumble, slowly losing what the spill gave them
	for c in crates.duplicate():
		if int(c.held) >= 0:
			continue
		c.t = float(c.t) + dt
		c.p = (c.p as Vector2) + (c.v as Vector2) * dt
		c.v = (c.v as Vector2) * maxf(0.0, 1.0 - DRIFT_DAMP * dt)
		c.a = float(c.a) + float(c.spin) * dt
		c.roll = float(c.roll) + float(c.spin) * 2.2 * dt
		c.hot = maxf(0.0, float(c.hot) - dt)
		if float(c.t) > LIFE and not c.tag:
			crates.erase(c)
	_launch_t = maxf(0.0, _launch_t - dt)
	for d in drones:
		d.age = float(d.age) + dt
		step_drone(d, dt)
	_step_lids(dt)

func _claimed() -> Dictionary:
	var out := {}
	for d in drones:
		if int(d.crate) >= 0:
			out[int(d.crate)] = true
	return out

func _next_crate(d: Dictionary) -> Dictionary:
	var taken := _claimed()
	var best: Dictionary = {}
	var bd := INF
	for c in crates:
		if not c.tag or int(c.held) >= 0 or taken.has(int(c.id)):
			continue
		var dd: float = (c.p as Vector2).distance_to(d.p)
		if dd < bd:
			bd = dd
			best = c
	return best

func _fly(d: Dictionary, to: Vector2, speed: float, dt: float) -> bool:
	var p: Vector2 = d.p
	var dv := to - p
	var L := dv.length()
	if L < 0.001:
		return true
	var target_a := dv.angle()
	d.a = lerp_angle(float(d.a), target_a, clampf(dt * 8.0, 0.0, 1.0))
	var step_l := speed * dt
	if step_l >= L:
		d.p = to
		return true
	# ease in the last few metres so the clamp reads as a gentle dock
	var k := clampf(L / 40.0, 0.35, 1.0)
	d.p = p + dv / L * step_l * k
	return false

func step_drone(d: Dictionary, dt: float):
	var home := dock_point(int(d.i))
	var pv: Vector2 = g.S.velocity if g.S.get("velocity") != null else Vector2.ZERO
	var chase := pv.length() + 60.0
	match str(d.st):
		"dock":
			d.p = home
			d.a = float(g.S.facing)
			if _launch_t > 0.0:
				return
			var c := _next_crate(d)
			if not c.is_empty():
				d.crate = int(c.id)
				d.st = "out"
				d.age = 0.0
				_launch_t = 0.35   # drones leave the bay one after another
		"out":
			var c := crate(int(d.crate))
			if c.is_empty() or not c.tag:
				d.crate = -1
				d.st = "back"
				return
			if (d.p as Vector2).distance_to(g.S.player) > LEASH:
				d.crate = -1
				d.st = "back"
				return
			if _fly(d, c.p, OUT_SPEED, dt):
				d.st = "clamp"
				d.t = 0.0
		"clamp":
			var c := crate(int(d.crate))
			if c.is_empty():
				d.st = "back"
				return
			d.p = c.p
			d.t = float(d.t) + dt
			# the clamp field stills it and squares it up with the jaws
			var k := minf(1.0, dt * 7.0)
			c.v = (c.v as Vector2) * (1.0 - k)
			c.a = lerp_angle(float(c.a), float(d.a), k)
			c.roll = lerp_angle(float(c.roll), 0.0, k)
			if float(d.t) >= CLAMP_T:
				c.held = int(d.i)
				c.v = Vector2.ZERO
				d.st = "carry"
				if g.get("audio") != null and int(g.S.current) == wi:
					g.audio.play("clamp", Vector2.ZERO, -14.0)
		"carry":
			var c := crate(int(d.crate))
			if c.is_empty():
				d.st = "back"
				return
			if (d.p as Vector2).distance_to(g.S.player) > LEASH:
				_drop(d)
				c.tag = false
				d.st = "back"
				g.notify("Out of drone range: a crate was let go", Color("#ffd27a"))
				return
			var arrived := _fly(d, home, maxf(BACK_SPEED, chase), dt)
			c.p = d.p
			c.a = float(d.a)
			if arrived:
				d.st = "stow"
				d.t = 0.0
		"stow":
			d.p = home
			d.a = float(g.S.facing)
			d.t = float(d.t) + dt
			var c := crate(int(d.crate))
			if not c.is_empty():
				c.p = home
			if float(d.t) >= STOW_T:
				stow(d)
		"back":
			if _fly(d, home, maxf(OUT_SPEED, chase), dt):
				d.st = "dock"

## The crate is at the pods: load what fits, let the rest go beside you.
func stow(d: Dictionary):
	var c := crate(int(d.crate))
	d.crate = -1
	d.st = "dock"
	if c.is_empty():
		return
	var put: int = g.hold.load_units(str(c.item), int(c.n))
	if put > 0:
		st().crates = int(st().crates) + 1
		st().units = int(st().units) + put
		if int(c.job) >= 0 and g.get("merc") != null and g.merc.has_method("on_hauled"):
			g.merc.on_hauled(int(c.job), put)
	if put >= int(c.n):
		crates.erase(c)
		if int(g.S.current) == wi:
			var info: Dictionary = g.hold.item_info(str(c.item))
			g.notify("Drone loaded %d %s" % [put, str(info.name).to_lower()], Color(info.col).lightened(0.3))
		return
	c.n = int(c.n) - put
	c.held = -1
	c.tag = false
	c.p = (g.S.player as Vector2) + Vector2.from_angle(rng.randf() * TAU) * 40.0
	c.v = Vector2.ZERO
	for c2 in crates:
		if str(c2.item).split(":")[0] == str(c.item).split(":")[0]:
			c2.tag = false
	g.notify("Hold full: the drone let the crate go beside you", Color("#ff8a4a"))

# ------------------------------------------------------------------ text

func hud_text() -> String:
	if wi != int(g.S.current):
		return ""
	var tg := tagged_left()
	if tg > 0 or busy() > 0:
		return "DRONES HAULING · %d crate%s to go" % [tg, "" if tg == 1 else "s"]
	var n := near(TAG_RANGE * 1.6).size()
	if n > 0:
		var key: String = g.controls.fill("{use}") if g.get("controls") != null else "\\"
		return "LOOSE CARGO · %d crate%s · %s tag for drones" % [n, "" if n == 1 else "s", key]
	return ""

func career_line() -> String:
	return "Loader drones: %d crates hauled aboard (%d units)" % [int(st().crates), int(st().units)]

# ------------------------------------------------------------------ drawing

func draw_voxel(v, at_wi: int):
	if at_wi != wi:
		return
	var d = g.drawer
	var now: float = g.time
	for c in crates:
		var p: Vector2 = c.p
		if int(c.held) >= 0 or not d.visible(p, 40):
			continue
		var lift := sin(now * 0.9 + int(c.id)) * 2.0
		CargoFx.loose(v, str(c.item), p, float(c.a), float(c.roll), CRATE_SC, lift, p.y)
		if float(c.hot) > 0.0:
			var k := float(c.hot) / BURN
			g.blasts.flame(v, p - (c.v as Vector2) * 0.06, now + int(c.id) * 0.13, 0.55 * k + 0.1, now + int(c.id), lift + 5.0, p.y + 2.0)
			v.add_light(p, 12.0, 46.0, Color(1.0, 0.5, 0.18), 1.2 * k)
		if c.tag:
			v.put("vx_cs_tag", p, now * 2.4 + int(c.id), 0.62, Color(0, 0, 0, 1), 22.0 + 2.0 * sin(now * 4.0 + int(c.id)), p.y + 6.0)
			v.add_light(p, 14.0, 34.0, Color(1.0, 0.65, 0.25), 0.45 + 0.2 * sin(now * 4.0 + int(c.id)))
	for dr in drones:
		if str(dr.st) != "dock" and d.visible(dr.p, 50):
			_draw_drone(v, dr, now)

## A drone holds its place (d.p, where the crate is) between its jaws.
func _draw_drone(v, dr: Dictionary, now: float):
	var ang := float(dr.a)
	var fwd := Vector2.from_angle(ang)
	var st_ := str(dr.st)
	# out of its pod it grows clear of the hull, and folds back in when it lands
	var out := clampf(float(dr.age) / 0.35, 0.0, 1.0) if st_ == "out" else 1.0
	if st_ == "back":
		out = clampf((dr.p as Vector2).distance_to(dock_point(int(dr.i))) / 40.0, 0.25, 1.0)
	var sc := 0.72 * (0.35 + 0.65 * out)
	var p: Vector2 = dr.p - fwd * REACH * out
	var z := 8.0 + 5.0 * sin(out * PI)
	var shut := 0.0
	if st_ == "clamp":
		shut = clampf(float(dr.t) / CLAMP_T * 1.6 - 0.6, 0.0, 1.0)
	elif st_ == "carry":
		shut = 1.0
	elif st_ == "stow":
		shut = 1.0 - clampf(float(dr.t) / STOW_T * 3.0, 0.0, 1.0)
	v.put("vx_drone_loader_%d" % roundi(shut * 3.0), p, ang, sc, Color(0, 0, 0, 1), z, p.y + 4.0)
	if st_ in ["out", "carry", "back"]:
		for s in [-1.0, 1.0]:
			var q: Vector2 = p + Vector2(-26.5, 9.4 * s).rotated(ang) * sc
			v.put("vx_cs_jet_%d" % (int(now * 18.0 + s + int(dr.i)) % 3), q, ang, sc, Color(0, 0, 0, 1), z + 3.0, p.y + 3.9)
		v.add_light(p - fwd * 22.0, z + 4.0, 30.0, Color(0.5, 0.85, 1.0), 0.7)
	var c := crate(int(dr.crate))
	if c.is_empty():
		return
	if st_ == "clamp":
		# a field ring closes round the crate, running up and down it
		var k := clampf(float(dr.t) / CLAMP_T, 0.0, 1.0)
		var at: Vector2 = c.p
		v.put("vx_cs_ring", at, now * 3.0, 1.15 - 0.5 * k, Color(0, 0, 0, 1), 6.0 + 7.0 * sin(k * TAU), at.y + 5.0)
		v.add_light(at, 14.0, 44.0, Color(0.4, 0.95, 1.0), 0.6 + 0.6 * k)
	elif int(c.held) >= 0:
		var sink := 0.0
		if st_ == "stow":
			sink = clampf(float(dr.t) / STOW_T * 1.4 - 0.4, 0.0, 1.0)      # let go, down into the open pod
		CargoFx.loose(v, str(c.item), dr.p, ang, 0.0, CRATE_SC * (1.0 - 0.45 * sink), z * (1.0 - sink), dr.p.y + 4.5)

func draw_fx(fx: Node2D):
	if wi != int(g.S.current):
		return
	var font := ThemeDB.fallback_font
	var pl: Vector2 = g.S.player
	for c in crates:
		var p: Vector2 = c.p
		if int(c.held) >= 0 or not g.drawer.visible(p, 40):
			continue
		var dist := pl.distance_to(p)
		if dist < 260.0:
			var al := clampf((260.0 - dist) / 100.0, 0.0, 1.0)
			fx.draw_string(font, p + Vector2(-60, 24), label(c), HORIZONTAL_ALIGNMENT_CENTER, 120, 9, Color(0.9, 0.92, 1.0, al * 0.85))

# ------------------------------------------------------------------ dev

## dev (-- --raid-demo [haul|chase]): a raid scene for screenshots. haul: a
## cracked bandit runner with its crates adrift and your drones at work;
## chase: a raid contract's marked runner flying its job.
func dev_demo(mode: String):
	var wi := int(g.S.current)
	var best := -1
	var bc := 0
	for i in range(g.db.data.HULLS.size()):
		var c := int(g.db.data.HULLS[i].get("cargo", 0))
		if c > bc and c < 120:
			bc = c
			best = i
	if best >= 0:
		g.S.hull_id = best
		g.ship.compute()
	var rg: Dictionary = g.rocks.ring(wi)
	var at: Vector2 = rg.c + Vector2(float(rg.out) + 2200.0, 0.0)
	g.S.player = at
	g.S.velocity = Vector2.ZERO
	g.S.facing = PI * 0.92
	if g.camera != null:
		g.camera.position = at
	if mode == "chase":
		var a: Dictionary = {}
		for x in g.traffic.agents:
			if str(x.role) == "bandit" and not x.has("lead"):
				a = x
				break
		if a.is_empty():
			return
		a.leg = {"k": "work", "wi": wi, "t": 0.0, "dur": 9999.0, "c": at + Vector2(-170, -40), "face": PI * 0.2}
		g.traffic.load_cargo(a, "contraband")
		var j := {"id": 7777, "kind": "runner", "role": "bandit", "wi": wi, "station": g.traffic.station_label(wi), "pay": 8400.0,
			"target": int(a.id), "call": str(a.call), "until": float(g.S.play_time) + 900.0, "got": 0}
		g.merc.st().jobs.append(j)
		a.mark = 7777
		return
	var o: Dictionary = g.combat.spawn(wi, "rust", "corvette", at + Vector2(-190, -30))
	o.model = "vx_rust_hauler" if g.vworld != null and g.vworld.layer.has_sprite("vx_rust_hauler") else ""
	if str(o.model) == "":
		o.erase("model")
	o.sc = 0.9
	o.a = 0.4
	o.disabled = true
	o.outlaw = true
	o.hp = 1.0
	spill(wi, o.p, {"illicit:burnrush": 14, "illicit:starsalt": 10, "ore:%d" % mini(6, g.db.res_count - 1): 40}, false)
	for c in crates:
		c.p = (o.p as Vector2) + ((c.p as Vector2) - (o.p as Vector2)) * 3.0
	tag_near()
