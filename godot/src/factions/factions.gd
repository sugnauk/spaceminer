extends RefCounted
## AI factions and standing (factions stage 2).
##
## Three factions share the atlas with the player: the Vharr Swarm (enemy),
## the Rustbanner Clans (neutral) and the Aurelian Concord (friendly). Their
## territory, garrisons, colonies and wars live in the galaxy sim
## (galaxy_sim.gd, S.galaxy); this file keeps their standing with the player
## (-100 to +100), their treasuries (econ) and their ring sectors in the five
## hand-built systems (HOLDINGS), where their miners strip rocks.
##
## Standing moves with their contracts (which also shift their power through
## influence.gd), gifts (tribute for the Vharr), and falls when the player
## mines rocks in their sectors. The old contract divisions (Kepler Mining
## Authority and the rest) are Concord bodies now (orgs.gd): their board work
## counts as Concord work. Standing reads as one ladder of named ranks with
## unlocks and discounts in reputation.gd.

const DEFS := [
	{"key": "vharr", "name": "Vharr Swarm", "short": "Vharr", "role": "Enemy", "start": -60.0,
		"col": Color("#e0303a"), "dark": Color("#2a0c10"), "glow": Color("#ff3b3b"),
		"desc": "Hostile aliens who strip asteroid belts bare. They never sell land; tribute buys a truce at best.",
		"floor": -100.0, "ceil": -16.0, "sells": false},
	{"key": "rust", "name": "Rustbanner Clans", "short": "Rustbanner", "role": "Neutral", "start": 0.0,
		"col": Color("#8a9a3c"), "dark": Color("#3a2c18"), "glow": Color("#4dff9a"),
		"desc": "Human salvagers and haulers who live by their own, looser law and take no side but their own. They don't fight the Concord, and they don't take its orders either. They buy scrap and ore, sell salvage and mercenaries, and defend what is theirs against the Vharr.",
		"floor": -100.0, "ceil": 100.0, "sells": true},
	{"key": "concord", "name": "Aurelian Concord", "short": "Concord", "role": "Friendly", "start": 20.0,
		"col": Color("#e8dcc0"), "dark": Color("#6b5424"), "glow": Color("#3ee8d8"),
		"desc": "The settled power at the heart of charted space, and the law in your starting systems. Their relic order trades exotic tech for refined goods; they send escorts to their allies.",
		"floor": -100.0, "ceil": 100.0, "sells": true},
]
## Named ranks (v0.26, reputation.gd): Hostile at -50 and below (they attack
## on sight), then Unfriendly, Neutral, Friendly, Trusted and Honoured.
const TIERS := [[-50.0, "Hostile"], [-15.0, "Unfriendly"], [15.0, "Neutral"], [50.0, "Friendly"], [80.0, "Trusted"], [101.0, "Honoured"]]

## Sectors each faction holds per planet, by star system index. The first
## planet of the home system is left to the player. All five are now in the
## atlas: Kepler Reach (Clan traders), Ember Verge (Clan settlers), Glacier
## Drift (Concord ice and Clan haulers), Aurora Expanse (Concord resorts,
## deep in Concord space, so no Vharr) and Eidolon Rift (Concord relic hunters
## and Vharr broods, out past the Vharr border).
const HOLDINGS := [
	[["rust", 1]],
	[["rust", 4]],
	[["concord", 2], ["rust", 2]],
	[["concord", 3]],
	[["concord", 4], ["vharr", 2]],
]
## Order in which faction holdings fill a ring: from the far side, outwards.
const FILL := [6, 5, 7, 4, 8, 3, 9, 2, 10]

const NPC_PER_SECTOR := 2
const NPC_SPEED := 70.0
const NPC_RATE := 0.6          # ore per second a faction miner strips
const POACH_LOSS := 3.0        # standing lost per rock the player breaks in their sector

var g
var by_key := {}
var poach_note := {}

func _init(game):
	g = game
	for d in DEFS:
		by_key[d.key] = d

func is_ai(key: String) -> bool:
	return by_key.has(key)

func def(key: String) -> Dictionary:
	return by_key.get(key, {})

func color(key: String) -> Color:
	return Color(def(key).get("col", Color.WHITE))

func standing(key: String) -> float:
	var st: Dictionary = g.S.get("standing", {})
	if not st.has(key):
		return float(def(key).get("start", 0.0))
	return float(st[key])

func tier(key: String) -> String:
	return _tier_of(standing(key))

func change(key: String, delta: float, why := "") -> float:
	if not is_ai(key):
		return 0.0
	if not g.S.has("standing"):
		g.S.standing = {}
	var d: Dictionary = def(key)
	var before := standing(key)
	var after := maxf(before + delta, float(d.floor))
	if delta > 0:
		after = minf(before + delta, maxf(before, float(d.ceil)))
	after = clampf(after, -100.0, 100.0)
	g.S.standing[key] = after
	if why != "" and tier(key) != _tier_of(before):
		g.notify("%s now regard you as %s (%s)" % [d.name, tier(key), why], color(key))
	return after - before

func _tier_of(v: float) -> String:
	if v <= float(TIERS[0][0]):
		return str(TIERS[0][1])
	for t in TIERS:
		if v < float(t[0]):
			return str(t[1])
	return "Honoured"

# --------------------------------------------------------------- territory

## Faction holdings for a planet: [[key, sectors], ...].
func holdings(pi: int) -> Array:
	var si: int = g.db.system_of(pi)
	var first := int(g.db.systems[si].first)
	if pi == first and si == 0:
		return []
	# the five hand-built systems (the starting region and Eidolon Rift)
	if si < HOLDINGS.size():
		return HOLDINGS[si]
	# generated systems: whoever holds the system holds most of its rings;
	# the Clans keep trading posts in every free port
	var sy: Dictionary = g.db.systems[si]
	var who: String = g.galaxy.owner(si)
	if str(sy.archetype) == "commercial":
		return [["rust", 2], ["concord", 1]]
	if not is_ai(who):
		return []
	if str(sy.archetype) == "stronghold":
		return [[who, 9]]
	return [[who, 7 if bool(sy.protected) else 4]]

## Give a world's untouched sectors to the factions that hold them. Runs once
## per world (also for worlds whose sectors existed before factions).
func seed_sectors(wi: int, secs: Array):
	var w: Dictionary = g.S.worlds[wi]
	if w.get("factions_seeded", false):
		return
	w.factions_seeded = true
	var fi := 0
	for h in holdings(int(w.get("planet", wi))):
		var n := int(h[1])
		while n > 0 and fi < FILL.size():
			var k: int = FILL[fi]
			fi += 1
			if k >= secs.size() or str(secs[k].owner) != "":
				continue
			secs[k].owner = str(h[0])
			secs[k].stage = 2
			n -= 1

func sectors_of(key: String) -> int:
	var n := 0
	for wi in range(g.S.worlds.size()):
		var w: Dictionary = g.S.worlds[wi]
		if w.get("stub", false):
			continue
		for s in g.claims.sectors(wi):
			if str(s.owner) == key:
				n += 1
	return n

## The player broke a rock: if it lay in a faction's sector, they notice.
func on_player_break(wi: int, p: Vector2):
	var k: int = g.claims.sector_at(wi, p)
	var o: String = g.claims.owner(wi, k)
	if not is_ai(o) or (g.get("plots") != null and g.plots.has_rights(wi, k)):
		return
	change(o, -POACH_LOSS, "poaching")
	if g.ftech != null:
		g.ftech.on_poach(o)
	var t := float(g.S.play_time)
	if t - float(poach_note.get(o, -999.0)) > 45.0:
		poach_note[o] = t
		g.notify("%s: you are mining our claim in sector %d. Standing %d (%s)" % [def(o).name, k + 1, int(standing(o)), tier(o)], color(o))

# ------------------------------------------------------------------ gifts

func gift_cost(key: String) -> float:
	return float(g.price(300.0 * pow(maxi(1, int(g.S.unlocked)), 1.4), 1.25, int(g.S.get("gifts", {}).get(key, 0))))

func gift_lock(key: String) -> String:
	if standing(key) >= float(def(key).ceil):
		return "They will accept nothing more" if key == "vharr" else "Already Honoured"
	if float(g.S.credits) < gift_cost(key):
		return "Not enough credits"
	return ""

func gift(key: String) -> bool:
	if gift_lock(key) != "":
		return false
	g.S.credits = float(g.S.credits) - gift_cost(key)
	if not g.S.has("gifts"):
		g.S.gifts = {}
	g.S.gifts[key] = int(g.S.gifts.get(key, 0)) + 1
	change(key, 4.0 if key == "vharr" else 6.0, "gift")
	g.notify("%s %s: standing %d (%s)" % ["Tribute paid to" if key == "vharr" else "Gift sent to", def(key).name, int(standing(key)), tier(key)], color(key))
	return true

## A faction willing to offer the player work. The Vharr Swarm posts work
## too (Angus, 20 Dec 2026) once you are no longer Hostile to it (tribute).
func contract_faction() -> String:
	var pool: Array = []
	for d in DEFS:
		if d.key == "vharr":
			# the Swarm deals from anywhere it holds a system
			if standing("vharr") > -50.0 and (sectors_of("vharr") > 0 or (g.get("gsim") != null and not g.gsim.systems_of("vharr").is_empty())):
				pool.append("vharr")
		elif standing(d.key) > -15.0 and sectors_of(d.key) > 0:
			pool.append(d.key)
	return "" if pool.is_empty() else str(pool[randi() % pool.size()])

# ------------------------------------------------------------ faction miners

func npc_target(wi: int, k: int, from: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for r in g.S.worlds[wi].rocks:
		if r.has("layers"):
			continue
		var d: float = from.distance_squared_to(r.p)
		if d < bd and g.claims.sector_at(wi, r.p) == k:      # the dear test last
			bd = d
			best = r
	return best

## Faction miners: they work their own sectors and carry the ore away.
func step_world(wi: int, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	if w.get("stub", false):
		return
	var secs: Array = g.claims.sectors(wi)
	if not w.has("npcs"):
		w.npcs = []
		for k in range(secs.size()):
			if is_ai(str(secs[k].owner)):
				for i in range(NPC_PER_SECTOR):
					w.npcs.append({"fac": str(secs[k].owner), "home": k, "p": g.claims.centre(wi, k), "a": 0.0, "tid": -1, "load": 0.0, "state": "seek"})
	var dead: Array = []
	var looked := false
	for n in w.npcs:
		var k := int(n.home)
		if str(secs[k].owner) != str(n.fac):
			dead.append(n)
			continue
		var port: Vector2 = g.claims.centre(wi, k)
		if n.state == "home":
			if move(n, port, dt):
				n.load = 0.0
				n.state = "seek"
			continue
		var t: Dictionary = g.rocks.by_id(wi, int(n.tid)) if int(n.tid) >= 0 else {}
		if t.is_empty() or g.claims.sector_at(wi, t.p) != k:
			# a search goes through every rock of the belt, so one miner a step
			# looks, and one who found nothing left to dig waits before the next
			t = {}
			n.idle = maxf(0.0, float(n.get("idle", 0.0)) - dt)
			if n.idle == 0.0 and not looked:
				looked = true
				t = npc_target(wi, k, n.p)
				n.idle = 3.0 if t.is_empty() else 0.0
			n.tid = int(t.get("id", -1))
			if t.is_empty():
				move(n, port, dt)
				continue
		if n.p.distance_to(t.p) > 40.0 + float(t.size) * 0.5:
			move(n, t.p, dt)
			continue
		n.a = (t.p - n.p).angle()
		var take := minf(float(t.amount), NPC_RATE * dt)
		n.load = float(n.load) + take
		n["acc"] = float(n.get("acc", 0.0)) + take
		if float(n.acc) >= 1.0:
			var whole := mini(int(t.amount), int(n.acc))
			t.amount = int(t.amount) - whole
			n.acc = float(n.acc) - whole
			g.S.stats["faction_mined"] = int(g.S.stats.get("faction_mined", 0)) + whole
			earn(str(n.fac), whole, int(t.type))
		if int(t.amount) <= 0:
			w.rocks.erase(t)
			g.rocks.rt(wi).by_id.erase(int(t.id))
			n.tid = -1
		if float(n.load) >= 12.0:
			n.state = "home"
	for n in dead:
		w.npcs.erase(n)

## Faction economies: what their miners take funds their treasury, which
## pays for their fleets and expansion in later stages.
func econ(key: String) -> Dictionary:
	if not g.S.has("fac_econ"):
		g.S.fac_econ = {}
	if not g.S.fac_econ.has(key):
		g.S.fac_econ[key] = {"credits": 0.0, "mined": 0}
	return g.S.fac_econ[key]

func earn(key: String, n: int, t: int):
	var e := econ(key)
	e.mined = int(e.mined) + n
	e.credits = float(e.credits) + n * float(g.db.res(t).value)

func move(n: Dictionary, to: Vector2, dt: float) -> bool:
	var d: Vector2 = to - n.p
	var step := NPC_SPEED * dt
	if d.length() <= step:
		n.p = to
		return true
	n.a = d.angle()
	n.p = n.p + d.normalized() * step
	return false

# ------------------------------------------------------------------ drawing

## Placeholder silhouettes until the voxel faction models are wired in.
func draw(d, wi: int):
	var w: Dictionary = g.S.worlds[wi]
	var ci: CanvasItem = d.ci
	var secs: Array = g.claims.sectors(wi)
	for k in range(secs.size()):
		var o := str(secs[k].owner)
		if is_ai(o) and not g.claims.voxel_ok("vx_%s_outpost" % o):
			draw_outpost(d, g.claims.centre(wi, k), o, g.claims.mid_angle(k))
	for n in w.get("npcs", []):
		if d.visible(n.p, 30.0) and not d.behind(n.p) and not g.claims.voxel_ok("vx_%s_hauler" % str(n.fac)):
			draw_ship(ci, n.p, float(n.a), str(n.fac), 1.0)

## Voxel faction outposts and miners (when the voxel layer is on).
func draw_voxel(v, wi: int):
	var w: Dictionary = g.S.worlds[wi]
	var d = g.drawer
	var secs: Array = g.claims.sectors(wi)
	for k in range(secs.size()):
		var o := str(secs[k].owner)
		var name := "vx_%s_outpost" % o
		if is_ai(o) and v.has_sprite(name):
			var p: Vector2 = g.claims.centre(wi, k)
			if d.visible(p, 160.0) and not d.behind(p):
				v.put(name, p, g.claims.mid_angle(k))
				for l in v.anchor(name, "lights", p, g.claims.mid_angle(k)) + v.anchor(name, "core", p, g.claims.mid_angle(k)):
					v.add_light(l, 8.0, 50.0, def(o).glow, 0.7)
	for n in w.get("npcs", []):
		var name2 := "vx_%s_hauler" % str(n.fac)
		if v.has_sprite(name2) and d.visible(n.p, 60.0) and not d.behind(n.p):
			v.put(name2, n.p, float(n.a))
			if n.state != "mining":
				for e in v.anchor(name2, "engine", n.p, float(n.a)):
					v.add_light(e - Vector2.from_angle(float(n.a)) * 6.0, 5.0, 35.0, def(str(n.fac)).glow, 0.8)

func draw_ship(ci: CanvasItem, p: Vector2, a: float, key: String, s: float):
	var df: Dictionary = def(key)
	var f := Vector2.from_angle(a)
	var r := f.orthogonal()
	var col: Color = df.col
	var dark: Color = df.dark
	var glow: Color = df.glow
	var pts: PackedVector2Array
	match key:
		"vharr":  # swept, spiky
			pts = [p + f * 14 * s, p + r * 5 * s - f * 2 * s, p + r * 11 * s - f * 9 * s, p - f * 6 * s, p - r * 11 * s - f * 9 * s, p - r * 5 * s - f * 2 * s]
		"rust":   # boxy hauler
			pts = [p + f * 11 * s + r * 4 * s, p + f * 11 * s - r * 4 * s, p - f * 9 * s - r * 6 * s, p - f * 9 * s + r * 6 * s]
		_:        # sleek, with a ring
			pts = [p + f * 15 * s, p + r * 4 * s, p - f * 10 * s + r * 3 * s, p - f * 10 * s - r * 3 * s, p - r * 4 * s]
	ci.draw_colored_polygon(pts, dark)
	pts.append(pts[0])
	ci.draw_polyline(pts, col, 1.6 * s)
	ci.draw_circle(p - f * 10 * s, 2.6 * s, glow)
	if key == "concord":
		ci.draw_arc(p - f * 2 * s, 6.0 * s, 0, TAU, 14, Color(glow, 0.7), 1.2 * s)

func draw_outpost(d, p: Vector2, key: String, ang: float):
	if not d.visible(p, 60.0) or d.behind(p):
		return
	var ci: CanvasItem = d.ci
	var df: Dictionary = def(key)
	var pulse := 0.5 + 0.5 * sin(float(g.time) * 2.0 + ang * 3.0)
	match key:
		"vharr":
			for i in range(6):
				var dir := Vector2.from_angle(ang + i * TAU / 6.0)
				ci.draw_colored_polygon(PackedVector2Array([p + dir.orthogonal() * 7, p + dir * 34, p - dir.orthogonal() * 7]), df.dark)
				ci.draw_line(p + dir * 10, p + dir * 32, df.col, 2.0)
			ci.draw_circle(p, 12.0, df.dark)
			ci.draw_circle(p, 6.0 + pulse * 3.0, Color(df.glow, 0.8))
		"rust":
			ci.draw_rect(Rect2(p - Vector2(26, 14), Vector2(52, 28)), df.dark)
			ci.draw_rect(Rect2(p - Vector2(26, 14), Vector2(52, 28)), df.col, false, 2.0)
			ci.draw_line(p + Vector2(-18, -14), p + Vector2(-18, -34), Color("#c9a040"), 3.0)
			ci.draw_line(p + Vector2(-18, -34), p + Vector2(14, -34), Color("#c9a040"), 3.0)
			ci.draw_rect(Rect2(p + Vector2(-6, -12), Vector2(10, 16)), Color("#4f7a3a"))
			ci.draw_circle(p + Vector2(18, 0), 3.0, Color(df.glow, 0.5 + pulse * 0.5))
		_:
			ci.draw_arc(p, 28.0, 0, TAU, 32, df.col, 4.0)
			ci.draw_arc(p, 28.0, 0, TAU, 32, Color("#c9a040"), 1.5)
			ci.draw_circle(p, 13.0, df.col)
			ci.draw_arc(p, 18.0, PI, TAU, 16, Color(df.glow, 0.35 + pulse * 0.4), 3.0)
			ci.draw_circle(p, 5.0, df.glow)
