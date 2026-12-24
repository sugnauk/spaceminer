extends RefCounted
## Autonomous vehicles: targeting, mining, robot attachment, collection and
## field logistics. Units are plain dictionaries (saved); references to other
## objects are never stored in them, only ids, so saves cannot duplicate ore.

var g
const Odd := preload("res://src/galaxy/odd_rocks.gd")
var urt := {}   # uid -> runtime data {ore: chunk ref, th: thrust anim, door, flash}

const BEHAVIORS := ["balanced", "nearest", "value", "largest", "smallest"]

func _init(game):
	g = game

func spec(u: Dictionary) -> Dictionary:
	return g.db.unit(int(u.kind))

func role(u: Dictionary) -> String:
	return str(spec(u).role)

func is_transport(u: Dictionary) -> bool:
	return role(u) == "transport" and float(u.get("transit", 0.0)) <= 0.0

func capacity(u: Dictionary) -> int:
	var c := int(spec(u).cap)
	if role(u) == "transport" and g.has_plan("bulk"):
		c = int(c * 1.35)
	return c

func R(u: Dictionary) -> Dictionary:
	var id := int(u.uid)
	if not urt.has(id):
		urt[id] = {"ore": {}, "th": 0.0, "door": 0.0, "retarget": randf() * 0.5, "arm": 0.0}
	return urt[id]

## v0.23: your mining vehicles no longer work on their own. They stay parked
## at your home base until you bring them on a mission (hire them into your
## wing: they become companions and follow you), so income comes from runs
## you fly. Refineries and tankers still work at the base.
const PARKED_ROLES := ["miner", "collector", "robot", "transport", "minehauler", "capital", "platform"]

func parked(u: Dictionary) -> bool:
	return not u.get("companion", false) and PARKED_ROLES.has(role(u))

## Where a parked vehicle sits: a ring of berths round the base.
func berth(u: Dictionary, i: int) -> Vector2:
	if g.base_hull.on(int(g.base.st().wi)):
		return g.base_hull.berth(i)
	var ring := i / 12
	var a := float(i % 12) / 12.0 * TAU + ring * 0.26
	return Vector2.from_angle(a) * (g.industry.HUB_BODY_R + 70.0 + ring * 46.0)

## Bring parked vehicles of a kind from your base into your wing (they fly
## to you); returns how many came. Limited by wing_size().
func hire(kind: int, n := 1) -> int:
	var bw: int = g.base.st().wi
	var got := 0
	for u in g.S.worlds[bw].units.duplicate():
		if got >= n or wing().size() >= wing_size():
			break
		if int(u.kind) == kind and parked(u):
			g.S.worlds[bw].units.erase(u)
			claim(bw, u, -1)
			u.companion = true
			u.hired = true
			u.state = "idle"
			u.tid = -1
			u.p = g.S.player + Vector2.from_angle(randf() * TAU) * 60.0
			u.transit = 0.0 if bw == int(g.S.current) else 12.0
			g.world().units.append(u)
			got += 1
	return got

## Vehicles you've brought along on this run.
func wing() -> Array:
	var out: Array = []
	for u in g.world().units:
		if u.get("hired", false):
			out.append(u)
	return out

func wing_size() -> int:
	return 4 + 2 * int(g.db.hull(int(g.S.hull_id)).drones) + int(g.S.upgrades.get("droneTech", 0))

## Send your wing back to the base (their cargo goes to your hold first,
## then to the base's stores).
func send_wing_home() -> int:
	var bw: int = g.base.st().wi
	var n := 0
	for u in wing():
		g.world().units.erase(u)
		claim(int(g.S.current), u, -1)
		if g.total(u.cargo) > 0:
			g.industry.deliver(bw, u.cargo, Vector2.ZERO, false)
		u.companion = false
		u.hired = false
		u.state = "idle"
		u.tid = -1
		u.transit = 0.0 if bw == int(g.S.current) else 12.0
		g.S.worlds[bw].units.append(u)
		n += 1
	return n

## Parked vehicles at your base, by kind.
func parked_counts() -> Dictionary:
	var out := {}
	for u in g.S.worlds[g.base.st().wi].units:
		if parked(u):
			out[int(u.kind)] = int(out.get(int(u.kind), 0)) + 1
	return out

func new_unit(kind: int, pos: Vector2, fleet_i := 0, companion := false) -> Dictionary:
	var uid := int(g.S.next_uid)
	g.S.next_uid = uid + 1
	return {"uid": uid, "kind": kind, "p": pos, "angle": randf() * TAU, "cargo": g.empty_cargo(), "fleet": fleet_i,
		"state": "idle", "tid": -1, "companion": companion, "mined": 0.0, "hauled": 0.0, "transit": 0.0, "src": -1}

## Move up to `n` units of cargo from one hold to another (real inventory).
func move_cargo(from: Array, to: Array, n: int, cap: int) -> int:
	var room = cap - g.total(to)
	var moved := 0
	for i in range(from.size()):
		if moved >= n or room <= 0:
			break
		var k := mini(int(from[i]), mini(n - moved, room))
		if k > 0:
			from[i] = int(from[i]) - k
			to[i] = int(to[i]) + k
			moved += k
			room -= k
	return moved

## Brownout: an underpowered grid slows vehicles (down to half speed) and
## cuts their mining damage in proportion to the shortfall.
func speed(u: Dictionary, wi: int) -> float:
	if not c_sm.has(wi):
		c_sm[wi] = speed_mult(wi)
	return float(spec(u).spd) * float(c_sm[wi])

## The speed factor every vehicle on a world shares. The modifier, plan and
## ship lookups behind it are slow next to the per-vehicle work, so the world
## step works it out once (c_sm) instead of once per vehicle per frame.
func speed_mult(wi: int) -> float:
	var s: float = (0.5 + 0.5 * c_power(wi)) * (1.0 + g.fmod("drone_speed"))
	if g.has_plan("chrono"):
		s *= 1.2
	if g.mega_done("logistics_gate"):
		s *= 1.15
	if wi == int(g.S.current) and g.ship.spec("command") >= 2:
		s *= 1.15
	if g.get("colonies") != null and g.colonies.has_bonus(wi, "mining"):
		s *= 1.25
	return s

var c_sm := {}   # wi -> shared vehicle speed factor, refreshed once per world step

var c_pr := {}   # wi -> grid power ratio, refreshed once per world step

func c_power(wi: int) -> float:
	if not c_pr.has(wi):
		c_pr[wi] = g.industry.power_ratio(wi)
	return float(c_pr[wi])

func damage_mult(wi: int) -> float:
	var m := (1.0 + int(g.S.upgrades.droneTech) * 0.35) * c_power(wi)
	if g.has_plan("swarm_coord"):
		m *= 1.15
	if wi == int(g.S.current):
		m *= 1.0 + float(g.ship.E("aux").get("drone_boost", 0.0))
		var c := int(g.ship.spec("command"))
		m *= (1.25 if c >= 3 else (1.1 if c >= 1 else 1.0))
	return m

func fleet_of(u: Dictionary) -> Dictionary:
	var fl: Array = g.S.fleets
	return fl[clampi(int(u.get("fleet", 0)), 0, fl.size() - 1)]

const CRUISE_K := 3.0          # top cruise multiple on long legs
const CRUISE_NEAR := 300.0     # working speed inside this distance, full cruise past twice it

func move(u: Dictionary, to: Vector2, spd: float, dt: float) -> bool:
	var d: float = u.p.distance_to(to)
	var r := R(u)
	if d < 1.0:
		r.th = maxf(0.0, float(r.th) - dt * 3)
		return true
	var want: float = (to - u.p).angle()
	u.angle = lerp_angle(float(u.angle), want, minf(1.0, dt * 6.0))
	# v0.65: vehicles cruise the long legs of the bigger planet space, easing
	# back to working speed over the last stretch
	spd *= lerpf(1.0, CRUISE_K, clampf((d - CRUISE_NEAR) / CRUISE_NEAR, 0.0, 1.0))
	u.p = u.p.move_toward(to, spd * dt)
	r.th = minf(1.0, float(r.th) + dt * 4)
	return d <= spd * dt

## Nearest drop-off (hub or field structure).
## Your hub (base or an old outpost), the nearest depot structure, else what
## sits at the centre: "station" (trade station: fuel, no ore drop) or "none".
## Vehicles still unload at the centre point; their ore ships home.
func dropoff(w: Dictionary, pos: Vector2) -> Dictionary:
	var kind: String = g.base.hub_kind(int(w.get("planet", g.S.current))) if g.base != null else "hub"
	var best := {"p": Vector2.ZERO, "key": kind}
	var bd := pos.distance_squared_to(Vector2.ZERO) if kind == "hub" else INF
	for b in w.structures:
		if g.db.struct_by_key.get(b.key, {}).has("dropoff"):
			var d: float = pos.distance_squared_to(b.p)
			if d < bd:
				bd = d
				best = b
	return best

## Score-based target choice with claims so units spread out.
func choose_rock(wi: int, u: Dictionary, near_pos: Vector2, whole := false) -> Dictionary:
	var w: Dictionary = g.S.worlds[wi]
	var fl := fleet_of(u)
	var sp := spec(u)
	var pref := str(sp.get("pref", ""))
	var rk := str(sp.get("robot", ""))
	var behavior := str(fl.get("behavior", "balanced"))
	var want := int(fl.get("pref", -1))
	var sector := int(fl.get("sector", -1))
	var claims: Dictionary = g.rocks.rt(wi).claims
	var cands: Array = g.rocks.query(wi, near_pos, 700.0)
	if cands.size() < 4 or whole:
		cands = w.rocks
	var best: Dictionary = {}
	var bs := -INF
	var checked := 0
	# a wing vehicle drops any rock more than WING_REACH from you
	# (mine_target), so it must not pick one: it would never start cutting
	var leash: float = WING_REACH if u.get("companion", false) else INF
	for r in cands:
		# vehicles work sectors no other faction holds (claims.gd)
		if not g.claims.can_mine(wi, r.p):
			continue
		if Odd.kind(r) != "":
			continue                  # yours to break: a drone would only spoil it
		if near_pos.distance_to(r.p) > leash:
			continue
		checked += 1
		if checked > 260:
			break
		var size := float(r.size)
		if sector >= 0 and g.sector_of(r.p) != sector:
			continue
		if rk == "heavy" and size < 34.0:
			continue
		var maxc := maxi(1, int(size / 12.0))
		var c := int(claims.get(int(r.id), 0))
		if c >= maxc:
			continue
		var s := 1.0
		match behavior:
			"value": s = pow(float(g.db.res(int(r.type)).value), 0.6)
			"largest": s = size
			"smallest": s = 60.0 - size
			"nearest": s = 1.0
			_: s = pow(float(g.db.res(int(r.type)).value), 0.3)
		match pref:
			"small": s *= 1.6 if size < 26.0 else (0.15 if r.has("layers") else 0.8)
			"medium": s *= 1.5 if size >= 20.0 and size <= 42.0 else 0.8
			"large": s *= 2.2 if size >= 34.0 else 0.35
		if rk == "deep" and (r.has("layers") or float(r.max) > 1500.0):
			s *= 3.0
		if rk == "surface" and r.has("layers"):
			s *= 0.4
		if want >= 0 and int(r.type) == want:
			s *= 4.0
		s /= (1.0 + c * 0.8)
		s /= (near_pos.distance_to(r.p) + 120.0)
		if s > bs:
			bs = s
			best = r
	if best.is_empty() and sector >= 0 and cands != w.rocks:
		# nothing left in the assigned sector nearby: search the whole belt
		for r2 in w.rocks:
			if g.sector_of(r2.p) == sector and g.claims.can_mine(wi, r2.p):
				return r2
	if best.is_empty() and sector < 0 and cands != w.rocks and leash == INF:
		# nothing workable nearby: look across the whole belt
		return choose_rock(wi, u, near_pos, true)
	return best

func claim(wi: int, u: Dictionary, rid: int):
	var claims: Dictionary = g.rocks.rt(wi).claims
	var old := int(u.get("tid", -1))
	if old >= 0 and claims.has(old):
		claims[old] = maxi(0, int(claims[old]) - 1)
	u.tid = rid
	if rid >= 0:
		claims[rid] = int(claims.get(rid, 0)) + 1

func rebuild_claims(wi: int):
	var claims := {}
	for u in g.S.worlds[wi].units:
		var t := int(u.get("tid", -1))
		if t >= 0:
			claims[t] = int(claims.get(t, 0)) + 1
	g.rocks.rt(wi).claims = claims
	for o in g.S.worlds[wi].ore:
		o["c"] = 0
	for u in g.S.worlds[wi].units:
		var oc: Dictionary = urt.get(int(u.get("uid", -1)), {}).get("ore", {})
		if not oc.is_empty() and int(oc.get("n", 0)) > 0:
			oc["c"] = int(oc.get("c", 0)) + 1

## Per-step caches so per-unit AI stays O(1) in the number of units.
var c_dm := 1.0
var c_transports: Array = []
var c_centres := {}

func step_world(wi: int, dt: float, vis: bool):
	var w: Dictionary = g.S.worlds[wi]
	rebuild_claims(wi)
	c_pr[wi] = g.industry.power_ratio(wi)
	c_sm[wi] = speed_mult(wi)
	c_dm = damage_mult(wi)
	c_transports = []
	c_centres = {}
	var sums := {}
	for u in w.units:
		var ro := role(u)
		if ro == "transport" and float(u.get("transit", 0.0)) <= 0.0 and not spec(u).has("hauler"):
			c_transports.append(u)
		elif ro in ["minehauler", "capital", "miner"]:
			var fi := int(u.get("fleet", 0))
			if not sums.has(fi):
				sums[fi] = [Vector2.ZERO, 0]
			sums[fi][0] += u.p
			sums[fi][1] += 1
	for fi in sums:
		c_centres[fi] = [sums[fi][0] / float(sums[fi][1]), sums[fi][1]]
	var berth_i := 0
	for u in w.units:
		if float(u.get("transit", 0.0)) > 0.0:
			u.transit = maxf(0.0, float(u.transit) - dt)
			continue
		if parked(u):
			# parked at the base: taxi to a berth and wait
			if int(u.get("tid", -1)) >= 0:
				claim(wi, u, -1)
			u.state = "parked"
			var bp := berth(u, berth_i)
			berth_i += 1
			if u.p.distance_to(bp) > 2.0:
				move(u, bp, speed(u, wi) * 0.6, dt)
			continue
		if float(u.get("disabled", 0.0)) > 0.0:
			# knocked out by raiders: drifts until its systems reboot
			u.disabled = maxf(0.0, float(u.disabled) - dt)
			continue
		match role(u):
			"miner": miner(wi, w, u, dt, vis)
			"collector": collector(wi, w, u, dt, vis)
			"robot": robot(wi, w, u, dt, vis)
			"transport":
				if spec(u).has("hauler"):
					hauler(wi, w, u, dt, vis)
				else:
					transport(wi, w, u, dt, vis)
			"minehauler", "capital": minehauler(wi, w, u, dt, vis)
			"refiner": refiner(wi, w, u, dt, vis)
			"platform": platform(wi, w, u, dt, vis)
			"tanker": g.fuel.tanker(wi, w, u, dt, vis)
	# Seed swarm blueprint: drone factories assemble free drones over time.
	if g.has_plan("seed_swarm"):
		var fabs := 0
		for b in w.structures:
			if b.key == "dronefab":
				fabs += 1
		if fabs > 0 and not w.rocks.is_empty():
			w["seed_t"] = float(w.get("seed_t", 0.0)) + dt * fabs
			if float(w.seed_t) >= 90.0 and int(w.get("seeded", 0)) < 12:
				w.seed_t = 0.0
				w.seeded = int(w.get("seeded", 0)) + 1
				w.units.append(new_unit(0, Vector2.ZERO))
				if vis:
					g.notify("Seed swarm: a drone factory assembled a free mining drone", Color("#8ff0c8"))

## How far from you a wing vehicle will cut rock.
const WING_REACH := 450.0

func companion_anchor(u: Dictionary) -> Vector2:
	return g.S.player + Vector2.from_angle(float(u.uid) * 2.4 + g.time * 0.4) * 70.0

func near_pos(u: Dictionary) -> Vector2:
	return g.S.player if u.get("companion", false) else u.p

## Shared mining action. Returns true while in range and cutting.
func mine_target(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool, dmg_scale := 1.0) -> bool:
	var r := R(u)
	r.retarget = float(r.retarget) - dt
	var t: Dictionary = g.rocks.by_id(wi, int(u.get("tid", -1)))
	if not t.is_empty() and u.get("companion", false) and t.p.distance_to(g.S.player) > WING_REACH:
		t = {}
	if t.is_empty():
		if int(u.get("tid", -1)) >= 0:
			claim(wi, u, -1)
		if float(r.retarget) > 0.0:
			return false
		t = choose_rock(wi, u, near_pos(u))
		r.retarget = 0.5
		claim(wi, u, int(t.id) if not t.is_empty() else -1)
	if t.is_empty():
		return false
	var reach: float = (130.0 if role(u) in ["capital", "platform"] else 70.0) + float(t.size) * 0.35
	var spd := speed(u, wi)
	if u.p.distance_to(t.p) > reach:
		move(u, t.p, spd, dt)
		return false
	u.angle = lerp_angle(float(u.angle), (t.p - u.p).angle(), minf(1.0, dt * 8))
	r.th = maxf(0.0, float(r.th) - dt * 3)
	var dmg := float(spec(u).dmg) * c_dm * dt * dmg_scale
	var flags := 1 if role(u) in ["capital", "platform"] or spec(u).get("robot", "") == "deep" else 0
	var before := int(t.amount)
	r.cut = g.time               # its cutters turn (art/machines.gd)
	if vis:
		g.add_beam(g.drawer.unit_muzzle(u), t.p, Color(spec(u).color), clampf(log(dmg / dt + 1.0) * 0.4, 1.0, 6.0), "unit")
	g.rocks.damage(wi, t, dmg, u.p, vis, flags)
	u.mined = float(u.mined) + maxf(0.0, before - int(t.amount)) + dmg / maxf(1.0, float(t.max)) * float(t.get("a0", 1))
	if spec(u).key == "excavator":
		for o in g.rocks.query(wi, t.p, 105.0):
			if o != t:
				g.rocks.damage(wi, o, dmg * 0.45, u.p, vis, flags | 4)
	if float(t.hp) <= 0.0 or g.rocks.by_id(wi, int(t.id)).is_empty():
		claim(wi, u, -1)
	return true

func miner(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	if not mine_target(wi, w, u, dt, vis):
		var home: Vector2 = companion_anchor(u) if u.get("companion", false) and wi == int(g.S.current) else Vector2.from_angle(float(u.uid)) * 90.0
		move(u, home, speed(u, wi) * 0.5, dt)

## Collect nearby ore into the unit's hold. Returns true if it touched ore.
func scoop(wi: int, w: Dictionary, u: Dictionary, reach: float, dt: float) -> bool:
	var hold: Array = u.cargo
	var room = capacity(u) - g.total(hold)
	if room <= 0:
		return false
	var got := false
	for o in g.rocks.query(wi, u.p, reach, true):
		if int(o.n) <= 0:
			continue
		o.p = o.p.move_toward(u.p, 380.0 * dt)
		if wi == int(g.S.current) and g.grav_links.size() < 160:
			g.grav_links.append([u.p, o])
		if u.p.distance_to(o.p) <= 12.0:
			var n := mini(room, int(o.n))
			hold[int(o.type)] = int(hold[int(o.type)]) + n
			o.n = int(o.n) - n
			room -= n
			got = true
			if int(o.n) <= 0:
				w.ore.erase(o)
			if room <= 0:
				break
	if got:
		R(u).door = 1.0
	return got

func seek_ore(wi: int, w: Dictionary, u: Dictionary, dt: float) -> bool:
	var r := R(u)
	var o: Dictionary = r.ore
	if o.is_empty() or int(o.get("n", 0)) <= 0:
		var fl := fleet_of(u)
		var want := int(fl.get("pref", -1))
		var np := near_pos(u)
		o = {}
		var bd := INF
		var cands: Array = g.rocks.query(wi, np, 900.0, true)
		if cands.is_empty():
			cands = w.ore
		var n := 0
		for c in cands:
			n += 1
			if n > 300:
				break
			if int(c.n) <= 0:
				continue
			var d: float = np.distance_squared_to(c.p) * (1.0 + 2.0 * int(c.get("c", 0)))
			if want >= 0 and int(c.type) == want:
				d *= 0.3
			if d < bd:
				bd = d
				o = c
		r.ore = o
		if not o.is_empty():
			o["c"] = int(o.get("c", 0)) + 1
	if o.is_empty():
		return false
	move(u, o.p, speed(u, wi), dt)
	return true

func deliver_home(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool) -> bool:
	var d := dropoff(w, u.p)
	if move(u, d.p, speed(u, wi), dt) or u.p.distance_to(d.p) < 45.0:
		var n = g.total(u.cargo)
		u.hauled = float(u.hauled) + n
		g.industry.receive(wi, u.cargo, u.p, d.p, vis)
		if d.has("built"):
			recent_drop[d.p] = g.time   # an outlying drop-off: ferries come for the cargo
		u.state = "idle"
		return true
	return false

## Field drop-off position -> g.time of its last delivery (not saved). The base
## ferries (art/voxel_world.gd) fly only to structures with cargo to move.
var recent_drop: Dictionary = {}

## Find a field transport with room near pos.
func find_transport(w: Dictionary, pos: Vector2, reach: float, exclude: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bd := reach * reach
	for t in c_transports:
		if t == exclude:
			continue
		var room = capacity(t) - g.total(t.cargo)
		if room < 10:
			continue
		var d: float = pos.distance_squared_to(t.p)
		if d < bd:
			bd = d
			best = t
	return best

func unload(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	# prefer a nearby field transport, otherwise the nearest drop-off
	var t := find_transport(w, u.p, 520.0, u) if g.has_plan("logistics1") or role(u) != "collector" else {}
	if not t.is_empty() and t.p.distance_to(u.p) < dropoff(w, u.p).p.distance_to(u.p):
		if u.p.distance_to(t.p) > 40.0:
			move(u, t.p, speed(u, wi), dt)
		else:
			var moved := move_cargo(u.cargo, t.cargo, int(120.0 * dt) + 1, capacity(t))
			g.S.stats.transferred = int(g.S.stats.get("transferred", 0)) + moved
			u.hauled = float(u.hauled) + moved
			if vis and moved > 0:
				g.add_transfer(u.p, t.p)
			if g.total(u.cargo) == 0:
				u.state = "idle"
		return
	deliver_home(wi, w, u, dt, vis)

func collector(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	var full = g.total(u.cargo) >= capacity(u)
	if u.state == "return" or full or (g.total(u.cargo) > 0 and w.ore.is_empty()):
		u.state = "return"
		unload(wi, w, u, dt, vis)
		return
	scoop(wi, w, u, 50.0, dt)
	if not seek_ore(wi, w, u, dt):
		var home: Vector2 = companion_anchor(u) if u.get("companion", false) and wi == int(g.S.current) else Vector2.from_angle(float(u.uid)) * 110.0
		move(u, home, speed(u, wi) * 0.5, dt)

func robot(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	var t: Dictionary = g.rocks.by_id(wi, int(u.get("tid", -1)))
	if u.state == "attached" and not t.is_empty():
		var ang := float(t.spin) + float(u.get("att", 0.0))
		u.p = t.p + Vector2.from_angle(ang) * float(t.size) * 0.92
		u.angle = ang + PI
		var r := R(u)
		r.arm = fposmod(float(r.arm) + dt * 6.0, TAU)
		r.th = 0.0
		var dmg := float(spec(u).dmg) * c_dm * dt
		var flags := 1 if spec(u).robot == "deep" else 0
		if vis and randf() < 0.3:
			g.fx_spark(u.p + Vector2.from_angle(u.angle) * 4.0, Color("#ffd27a"), dmg / dt)
		var before := int(t.amount)
		g.rocks.damage(wi, t, dmg, u.p + Vector2.from_angle(ang) * 30.0, vis, flags)
		u.mined = float(u.mined) + maxf(0.0, before - int(t.get("amount", before)))
		if g.rocks.by_id(wi, int(t.id)).is_empty() or float(t.hp) <= 0.0:
			u.state = "idle"
			claim(wi, u, -1)
		return
	if u.state == "attached":
		u.state = "idle"
		claim(wi, u, -1)
	if t.is_empty():
		var rr := R(u)
		rr.retarget = float(rr.retarget) - dt
		if float(rr.retarget) > 0.0:
			move(u, Vector2.from_angle(float(u.uid)) * 100.0, speed(u, wi) * 0.5, dt)
			return
		rr.retarget = 0.5
		t = choose_rock(wi, u, near_pos(u))
		if t.is_empty():
			move(u, Vector2.from_angle(float(u.uid)) * 100.0, speed(u, wi) * 0.5, dt)
			return
		claim(wi, u, int(t.id))
		u.att = randf() * TAU
	var ang2 := float(t.spin) + float(u.get("att", 0.0))
	var spot: Vector2 = t.p + Vector2.from_angle(ang2) * float(t.size) * 0.92
	if move(u, spot, speed(u, wi), dt) or u.p.distance_to(spot) < 6.0:
		u.state = "attached"
		if vis:
			g.audio.play("clamp", u.p, -6.0)

func transport(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	var cap := capacity(u)
	var load = g.total(u.cargo)
	if u.state == "return" or load >= cap * 0.85 or (load > 0 and w.ore.is_empty() and w.rocks.is_empty()):
		u.state = "return"
		if deliver_home(wi, w, u, dt, vis):
			u.state = "idle"
		return
	scoop(wi, w, u, 60.0, dt)
	if u.get("companion", false) and wi == int(g.S.current):
		move(u, companion_anchor(u), speed(u, wi), dt)
		return
	# act as a field depot: hover near the fleet's active miners
	var cn: Array = c_centres.get(int(u.get("fleet", 0)), [Vector2.ZERO, 0])
	var centre: Vector2 = cn[0]
	var n: int = cn[1]
	if n >= 2 and not w.rocks.is_empty():
		var slot: Vector2 = centre + Vector2.from_angle(float(u.uid) * 1.7) * 60.0
		if not R(u).ore.is_empty() and int(R(u).ore.get("n", 0)) > 0 and u.p.distance_to(R(u).ore.p) < 350.0:
			move(u, R(u).ore.p, speed(u, wi), dt)
		elif not seek_ore_near(wi, w, u, centre, dt):
			move(u, slot, speed(u, wi) * 0.6, dt)
		return
	if not seek_ore(wi, w, u, dt):
		if load > 0:
			u.state = "return"
		else:
			move(u, Vector2.from_angle(float(u.uid)) * 130.0, speed(u, wi) * 0.5, dt)

func seek_ore_near(wi: int, w: Dictionary, u: Dictionary, centre: Vector2, dt: float) -> bool:
	var o: Dictionary = g.rocks.nearest(wi, centre, 320.0, Callable(), true)
	if o.is_empty():
		return false
	R(u).ore = o
	move(u, o.p, speed(u, wi), dt)
	return true

## Bulk haulers move stock from field transports and platforms to drop-offs.
func hauler(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	var cap := capacity(u)
	if u.state == "return" or g.total(u.cargo) >= cap * 0.9:
		u.state = "return"
		if deliver_home(wi, w, u, dt, vis):
			u.state = "idle"
		return
	var src: Dictionary = {}
	var best := 0.0
	for t in w.units:
		if t == u or t.get("companion", false):
			continue
		if not (role(t) in ["transport", "platform", "capital", "minehauler"]) or spec(t).has("hauler"):
			continue
		var load := float(g.total(t.cargo)) / maxf(1.0, capacity(t))
		if load > 0.3 and load > best:
			best = load
			src = t
	if src.is_empty():
		if g.total(u.cargo) > 0:
			u.state = "return"
		else:
			move(u, Vector2.from_angle(float(u.uid)) * 150.0, speed(u, wi) * 0.4, dt)
		return
	if u.p.distance_to(src.p) > 50.0:
		move(u, src.p, speed(u, wi), dt)
	else:
		var moved := move_cargo(src.cargo, u.cargo, int(240.0 * dt) + 1, cap)
		g.S.stats.transferred = int(g.S.stats.get("transferred", 0)) + moved
		if vis and moved > 0:
			g.add_transfer(src.p, u.p)

func minehauler(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	var cap := capacity(u)
	var load = g.total(u.cargo)
	if u.state == "return" or load >= cap or (load > 0 and w.rocks.is_empty() and w.ore.is_empty()):
		u.state = "return"
		claim(wi, u, -1)
		unload(wi, w, u, dt, vis)
		return
	if spec(u).key == "crusher":
		# swallow small fragments whole into the crusher drums
		for o in g.rocks.query(wi, u.p, 70.0):
			if float(o.size) <= 16.0 and not o.has("layers") and capacity(u) - g.total(u.cargo) >= int(o.amount):
				u.cargo[int(o.type)] = int(u.cargo[int(o.type)]) + int(o.amount)
				u.mined = float(u.mined) + int(o.amount)
				o.amount = 0
				w.rocks.erase(o)
				g.rocks.rt(wi).by_id.erase(int(o.id))
				R(u).arm = 1.0
				if vis:
					g.fx_explosion(o.p, 8.0, int(o.type))
					g.audio.play("crunch", u.p, -4.0)
	var mining := mine_target(wi, w, u, dt, vis)
	scoop(wi, w, u, 90.0 if role(u) == "capital" else 60.0, dt)
	if not mining and int(u.get("tid", -1)) < 0:
		if load > 0:
			u.state = "return"
		else:
			move(u, Vector2.from_angle(float(u.uid)) * 140.0, speed(u, wi) * 0.5, dt)

func refiner(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	if g.total(u.cargo) > 0:
		u.hauled = float(u.hauled) + g.total(u.cargo)
		g.industry.deliver(wi, u.cargo, u.p, vis, 0.12)
	scoop(wi, w, u, 60.0, dt)
	if not seek_ore(wi, w, u, dt):
		move(u, Vector2.from_angle(float(u.uid)) * 120.0, speed(u, wi) * 0.5, dt)

## Platforms anchor in the densest field and mine everything around them.
func platform(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	if u.state != "anchored":
		var spot: Vector2 = u.get("anchor", Vector2.INF)
		if spot == Vector2.INF or w.rocks.is_empty():
			spot = densest(wi)
			u.anchor = spot
		if move(u, spot, speed(u, wi), dt):
			u.state = "anchored"
			if vis:
				g.notify("Extraction platform anchored", Color("#b8f0ff"))
		return
	var r := R(u)
	r.arm = fposmod(float(r.arm) + dt * 0.8, TAU)
	r.th = 0.0
	r.cut = g.time
	var near: Array = g.rocks.query(wi, u.p, 280.0)
	if near.is_empty():
		u.state = "moving"
		u.anchor = densest(wi)
		return
	var dmg := float(spec(u).dmg) * c_dm * dt
	var arms := mini(4, near.size())
	for i in range(arms):
		var t: Dictionary = near[i]
		if float(t.hp) <= 0:
			continue
		var origin: Vector2 = u.p + Vector2.from_angle(float(r.arm) + i * PI / 2) * 60.0
		if vis:
			g.add_beam(origin, t.p, Color(spec(u).color), 4.0, "unit")
		g.rocks.damage(wi, t, dmg / arms, origin, vis, 1)
	scoop(wi, w, u, 300.0, dt)

func densest(wi: int) -> Vector2:
	var grid: Dictionary = g.rocks.rt(wi).grid
	var best := Vector2.ZERO
	var bn := -1
	for k in grid:
		if not g.claims.can_mine(wi, (Vector2(k) + Vector2(0.5, 0.5)) * g.rocks.CELL):
			continue
		var n := 0
		for r in grid[k]:
			n += int(r.amount)
		if n > bn:
			bn = n
			best = (Vector2(k) + Vector2(0.5, 0.5)) * g.rocks.CELL
	return best

## Relocate a unit to another planet. Travel takes time unless the
## logistics gate megastructure is complete.
func relocate(u: Dictionary, from_wi: int, to_wi: int):
	if from_wi == to_wi:
		return
	var a: Dictionary = g.S.worlds[from_wi]
	var b: Dictionary = g.S.worlds[to_wi]
	a.units.erase(u)
	claim(from_wi, u, -1)
	u.p = Vector2.from_angle(randf() * TAU) * 60.0
	u.state = "idle"
	u.tid = -1
	u.companion = false
	u.transit = 0.0 if g.mega_done("logistics_gate") else 20.0 + 8.0 * absi(to_wi - from_wi)
	b.units.append(u)
	urt.erase(int(u.uid))

## Live status text for the fleet dashboard.
func task(u: Dictionary) -> String:
	if float(u.get("transit", 0.0)) > 0.0:
		return "In transit " + str(int(u.transit)) + "s"
	match str(u.get("state", "idle")):
		"parked": return "Parked at base"
		"return": return "Returning cargo"
		"attached": return "Attached, extracting"
		"anchored": return "Anchored, mining"
	if int(u.get("tid", -1)) >= 0:
		return "Mining"
	if g.total(u.cargo) > 0:
		return "Collecting"
	return "Seeking work"
