extends RefCounted
## Purpose-driven traffic (galaxy task 10.4). On top of each station's home
## fleet (traffic.gd), the sim's own events call up ships with a reason to
## be there, and send them home when the reason ends:
##
##   patrol    a faction's war patrol pair where it is fighting or holding:
##             a battle for the system, a siege or liberation on its way, a
##             blockade or raid on a route that ends there, or an occupation
##             it has to police. The controller flies them (Concord, Clan or
##             Swarm hulls); an unclaimed lawful system sends its own
##             security. Secured and patrolled systems send two pairs, the
##             frontier one, lawless space none.
##   refugee   civilian ships leaving a system under siege or in a battle
##             for it, and from an occupation the people resent (loyalty
##             under REFUGEE_LOYALTY), one way to the nearest station that is
##             safe (not fought over, not occupied, within MAX_HOPS). When
##             they dock there they settle: the host station's food and meds
##             run down (careers/market.gd stock), and the ship leaves the
##             traffic. Protected home regions shrug off border clashes.
##   salvager  crews that work the wreck field after a battle ends there
##             (AFTER_T) or a siege lifts, then fly the salvage home. The
##             lawful send one crew, the frontier and lawless two
##             (scavengers in lawless space). Salvagers can be raided.
##
## Nothing is scripted: wants(si) reads galaxy_sim contested battles,
## conflicts.gd events, galaxy.occupied()/loyalty() and authority security
## each SYNC seconds, and sync() spawns or retires ships to match. Ships
## are normal traffic agents (role patrol/refugee/salvager, `ev` "si:role",
## `why` their reason) so tags, scans, raids and the minimap see them. A
## ship whose reason is gone finishes its run and retires at home. Battle
## aftermath is remembered from the moment a battle leaves the sim; like
## the rest of the traffic none of it is saved.

var g
var tf                       # traffic.gd
var rng := RandomNumberGenerator.new()
var t := 0.0
var aftermath := {}          # si -> {t, why}
var seen := {}               # contested systems at the last look
var hosted := {}             # si -> refugees settled there (this session)

const SYNC := 5.0            # s between looks at the sim
const AFTER_T := 1200.0      # s salvagers work a battle's wreck field
const REFUGEE_LOYALTY := 50.0
const MAX_HOPS := 3
const MAX_LEADS := 36        # purpose ships across the galaxy, leads only
const SETTLE_USE := {"food": 6, "meds": 2}   # stock a settling refugee ship uses up
const FACTIONS := ["concord", "rust", "vharr"]
const ROLES := ["patrol", "refugee", "salvager"]

func _init(game, traffic):
	g = game
	tf = traffic

func reset():
	t = 0.0
	seen = {}
	rng.seed = 1044

func now() -> float:
	return float(g.time)

# ------------------------------------------------------------- reasons

## What a system's events call for: {role: {n, why, fac}} (roles absent
## when nothing calls for them).
func wants(si: int) -> Dictionary:
	var out := {}
	if si < 0 or si >= g.db.systems.size() or g.get("galaxy") == null:
		return out
	var name := str(g.db.systems[si].name)
	var owner: String = g.galaxy.owner(si)
	var level := _level(si)
	var fought := _contested(si)
	var siege := {}
	var route_ev := {}
	if g.get("conflicts") != null:
		for e in g.conflicts.at(si):
			var k := str(e.kind)
			if (k == "siege" or k == "liberation") and int(e.si) == si:
				siege = e
			elif route_ev.is_empty() and (k == "blockade" or k == "raid"):
				route_ev = e
	var occ: bool = g.galaxy.occupied(si)
	# patrols
	var why := ""
	if fought:
		why = "Defending %s" % name
	elif not siege.is_empty():
		why = "Bracing %s for the %s fleet" % [name, _short(str(siege.by))] if str(siege.phase) == "warn" else "Breaking the siege of %s" % name
	elif not route_ev.is_empty():
		if str(route_ev.kind) == "blockade":
			why = "Holding the blockade" if str(route_ev.by) == owner else "Guarding against the %s blockade" % _short(str(route_ev.by))
		else:
			why = "Hunting raiders on the lanes"
	elif occ:
		why = "Policing the occupation of %s" % name
	if why != "" and level != "lawless":
		var fac := owner if owner in FACTIONS else ("security" if g.universe.lawful(si) else "")
		if fac != "":
			out["patrol"] = {"n": 2 if level in ["secured", "patrolled"] else 1, "why": why, "fac": fac}
	# refugees
	if not g.galaxy.protected(si):
		if fought or (not siege.is_empty() and str(siege.phase) == "on"):
			out["refugee"] = {"n": 2, "why": "Fleeing the fighting at %s" % name}
		elif occ and g.galaxy.loyalty(si) < REFUGEE_LOYALTY:
			out["refugee"] = {"n": 1, "why": "Leaving occupied %s" % name}
	# salvagers
	var am: Dictionary = aftermath.get(si, {})
	if not fought and not am.is_empty() and now() - float(am.t) < AFTER_T:
		out["salvager"] = {"n": 1 if level in ["secured", "patrolled"] else 2, "why": str(am.why),
			"fac": "bandits" if level == "lawless" else "civilian"}
	return out

func _level(si: int) -> String:
	if g.get("authority") != null:
		return str(g.authority.numbers(si).get("level", "frontier"))
	return "frontier"

func _contested(si: int) -> bool:
	return g.get("gsim") != null and (g.gsim.gs().get("contested", {}) as Dictionary).has(str(si))

func _short(f: String) -> String:
	if g.get("factions") != null:
		return str(g.factions.def(f).get("short", f))
	return f

## A battle that has just left the sim leaves a wreck field.
func track_battles():
	if g.get("gsim") == null:
		return
	var cur: Dictionary = g.gsim.gs().get("contested", {})
	for k in seen:
		if not cur.has(k):
			var si := int(k)
			aftermath[si] = {"t": now(), "why": "Stripping the wrecks of the battle at %s" % str(g.db.systems[si].name)}
	seen = {}
	for k in cur:
		seen[k] = true
	for si in aftermath.keys():
		if now() - float(aftermath[si].t) >= AFTER_T:
			aftermath.erase(si)

# ---------------------------------------------------------------- sync

func step(dt: float):
	t += dt
	if t < SYNC:
		return
	t = 0.0
	track_battles()
	sync()

## Spawn ships an event calls for and retire those whose reason is gone.
func sync():
	var have := {}
	var leads := 0
	for a in tf.agents:
		if a.has("lead") or not a.has("ev"):
			continue
		leads += 1
		if not a.get("retire", false):
			(have.get_or_add(str(a.ev), []) as Array).append(a)
	var want := {}
	var done := {}
	for st in tf.stations:
		var si := int(st.si)
		if done.has(si) or bool(st.get("own", false)):
			continue
		done[si] = true
		var w := wants(si)
		for r in w:
			want["%d:%s" % [si, r]] = w[r]
	for key in have:
		var n := int(want.get(key, {}).get("n", 0))
		var list: Array = have[key]
		for i in range(list.size()):
			var a: Dictionary = list[i]
			if i >= n:
				a.retire = true
			else:
				a.why = str(want[key].why)
	for key in want:
		var parts: PackedStringArray = str(key).split(":")
		var si := int(parts[0])
		var role := parts[1]
		var miss := int(want[key].n) - (have.get(key, []) as Array).size()
		while miss > 0 and leads < MAX_LEADS:
			if spawn(si, role, want[key]).is_empty():
				break
			miss -= 1
			leads += 1
	sweep()

## A purpose ship for system si, starting at its station.
func spawn(si: int, role: String, w: Dictionary) -> Dictionary:
	var wi: int = tf.station_in(si)
	if wi < 0:
		return {}
	var st: Dictionary = tf.st_by_wi[wi].duplicate()
	var fac := str(w.get("fac", "civilian"))
	if role == "patrol" and fac in FACTIONS:
		st.cul = fac          # faction hulls
	var a: Dictionary = tf.make(role, st)
	a.ev = "%d:%s" % [si, role]
	a.why = str(w.why)
	a.fac = fac
	for wid in a.get("wings", []):
		tf.by_id[int(wid)].fac = fac
	a.leg = {"k": "dock", "wi": wi, "t": 0.0, "dur": rng.randf_range(2.0, 20.0)}
	return a

## Ships that have retired and sit docked leave the traffic.
func sweep():
	for a in tf.agents.duplicate():
		if a.has("lead") or not a.get("retire", false):
			continue
		var lg: Dictionary = a.leg
		if str(lg.k) == "dock" and bool(lg.get("gone", false)):
			tf.remove(a)

# ------------------------------------------------------------- planning

## The legs of a purpose ship's next run (traffic.plan() asks), or a final
## dock when its reason is gone.
func plan(a: Dictionary) -> Array:
	var home := int(a.home)
	if a.get("retire", false):
		a.task = "Stood down"
		return [{"k": "dock", "wi": home, "dur": 1.0e9, "gone": true}]
	match str(a.role):
		"patrol":
			a.task = str(a.why)
			var pts: Array = tf.patrol_pts(home)
			pts.insert(3, field_spot(home, 0.6))
			return [{"k": "lane_out", "wi": home},
				{"k": "fly", "wi": home, "pts": pts, "spd": tf.CRUISE * 0.85},
				{"k": "work", "wi": home, "c": field_spot(home, 0.6), "dur": rng.randf_range(30.0, 60.0), "face": rng.randf() * TAU},
				{"k": "fly", "wi": home, "pts": [field_spot(home, 0.6), tf.hold_c(home)], "spd": tf.CRUISE * 0.85},
				{"k": "hold", "wi": home},
				{"k": "lane_in", "wi": home},
				{"k": "dock", "wi": home, "dur": rng.randf_range(20.0, 45.0)}]
		"salvager":
			var spot := field_spot(home, rng.randf_range(-0.5, 0.5))
			a.task = str(a.why)
			return [{"k": "lane_out", "wi": home},
				{"k": "fly", "wi": home, "pts": tf.depart_pts(home, spot), "spd": tf.CRUISE},
				{"k": "work", "wi": home, "c": spot, "dur": rng.randf_range(80.0, 160.0), "face": rng.randf() * TAU, "salvage": true},
				{"k": "fly", "wi": home, "pts": [spot, tf.hold_c(home)], "spd": tf.CRUISE},
				{"k": "hold", "wi": home},
				{"k": "lane_in", "wi": home},
				{"k": "dock", "wi": home, "dur": rng.randf_range(40.0, 80.0), "sell": true}]
		"refugee":
			var dest := haven(g.db.system_of(home))
			if dest < 0:
				a.task = "Sheltering in the station: nowhere safe to run"
				return [{"k": "dock", "wi": home, "dur": rng.randf_range(60.0, 120.0)}]
			var legs: Array = tf.trip(a, home, dest, "refugees")
			a.task = "%s for %s" % [str(a.why), tf.station_label(dest)]
			legs = legs.slice(0, 7)       # one way: out, jump, in, dock
			legs[6].erase("swap")
			legs[6]["settle"] = true
			return legs
	return []

## Out past the belt where the battle line was (galaxy_events LINE).
func field_spot(wi: int, off: float) -> Vector2:
	if g.get("rocks") == null:
		return tf.station_c(wi) + Vector2(900, 1400)
	var rg: Dictionary = g.rocks.ring(wi)
	var ang: float = g.rocks.base_angle() + PI + off
	return (rg.c + Vector2.from_angle(ang) * (float(rg.r) + 900.0)).round()

## The nearest station a refugee from system si can reach that is safe.
func haven(si: int) -> int:
	var best := -1
	var bs := INF
	var sov: String = g.galaxy.sovereign(si)
	for st in tf.stations:
		var o := int(st.si)
		if o == si or bool(st.get("own", false)) or not bool(st.main) or not safe(o):
			continue
		var h: int = tf.lane_hops(si, o)
		if h < 1 or h > MAX_HOPS:
			continue
		# among equals, refugees go to their own people
		var sc := float(h) - (0.5 if g.galaxy.sovereign(o) == sov else 0.0)
		if sc < bs:
			bs = sc
			best = int(st.wi)
	return best

func safe(si: int) -> bool:
	if _contested(si) or g.galaxy.occupied(si):
		return false
	if g.get("conflicts") != null:
		for e in g.conflicts.at(si):
			if str(e.kind) in ["siege", "liberation"] and int(e.si) == si:
				return false
	return true

## A refugee ship docked at its haven: its people settle and the station
## feeds them out of its own stock.
func settle(a: Dictionary, wi: int):
	var si: int = g.db.system_of(wi)
	hosted[si] = int(hosted.get(si, 0)) + int(a.cargo.get("Refugees", 0))
	if g.get("market") != null:
		var d: Dictionary = g.market.inv(si)
		for k in SETTLE_USE:
			if d.has(k):
				d[k] = maxf(0.0, float(d[k]) - float(SETTLE_USE[k]))
	a.cargo = {}
	a.items = {}
	a.value = 0
	a.retire = true
	a.task = "Refugees settled at " + tf.station_label(wi)
	a.leg = {"k": "dock", "wi": wi, "t": 0.0, "dur": 1.0e9, "gone": true}

# --------------------------------------------------------------- panel

## One line for the map panel: who the events have brought here.
func summary(si: int) -> String:
	var n := {}
	for a in tf.agents:
		if a.has("lead") or not a.has("ev") or a.get("retire", false):
			continue
		var lg: Dictionary = a.leg
		var at := int(lg.get("wi", lg.get("from", -1)))
		if at < 0 or g.db.system_of(at) != si:
			continue
		n[str(a.role)] = int(n.get(str(a.role), 0)) + 1
	var parts: Array = []
	if n.has("patrol"):
		parts.append("%d war patrol%s" % [n.patrol, "s" if n.patrol > 1 else ""])
	if n.has("refugee"):
		parts.append("refugees leaving")
	if n.has("salvager"):
		parts.append("%d salvage crew%s" % [n.salvager, "s" if n.salvager > 1 else ""])
	if int(hosted.get(si, 0)) > 0:
		parts.append("%d refugees taken in" % int(hosted[si]))
	return ", ".join(parts)
