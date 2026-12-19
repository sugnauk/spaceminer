extends RefCounted
## Seeded procedural galaxy (stage 6). Pure data: no game state, no drawing.
##
## generate(db, seed, total) lays out `total` star systems on a spiral: the
## five hand-built systems form the player's home cluster at the outer end of
## arm 0, and the rest are generated around them. It returns
##   {"home": [extra fields for each home system], "systems": [new systems]}
## in the same shape as content.json SYSTEMS (name, star, nebula, desc,
## planets), plus strategic fields: pos (galaxy units, radius ~1), arm, lanes
## (system indices), archetype, faction (home-region owner), protected,
## capital, tier (jumps from the home cluster), rank (difficulty on the home
## cluster's planet scale), value and betweenness.
##
## Guarantees, all checked by tests over many seeds:
##   * every system is reachable from Kepler Reach along lanes;
##   * all eight archetypes appear;
##   * every raw resource occurs in a generated system outside the factions'
##     protected home regions, so nothing essential depends on war or on the
##     finite home belts;
##   * Kepler Reach has a generated neighbour that is not faction territory.
##
## Size is the single `total` argument: the same code builds 25 or 300+.

const HOME := 5
const MIN_TOTAL := HOME + 12
const ARCHETYPES := ["industrial", "junction", "chokepoint", "relic", "stronghold", "frontier", "commercial", "abandoned"]

const ARCH_INFO := {
	"home": {"label": "Home cluster", "desc": "Your corporation's home space."},
	"industrial": {"label": "Industrial system", "desc": "Dense, metal-rich belts around several worlds. Slow to clear and worth a lot of steel."},
	"junction": {"label": "Trade junction", "desc": "Many jump lanes meet here, so traffic and prices are high. Worth holding for its position alone."},
	"chokepoint": {"label": "Jump-lane chokepoint", "desc": "The only lane between two regions passes through here. Defenders fight at an advantage."},
	"relic": {"label": "Ancient relic system", "desc": "Anomalous worlds seeded with relics and exotic matter. Rare cores turn up more often here."},
	"stronghold": {"label": "Hostile stronghold", "desc": "A faction capital, heavily garrisoned. It cannot be taken, only contained."},
	"frontier": {"label": "Isolated frontier", "desc": "A dead end far from any market. Rare minerals, nobody to share them with."},
	"commercial": {"label": "Neutral commercial capital", "desc": "A free port that no faction may claim. Better prices and busy trade lanes."},
	"abandoned": {"label": "Abandoned industrial territory", "desc": "Half-stripped belts and derelict stations left by a collapsed company. Salvage waits in the wrecks."},
}

const FACTION_ARM := {"rust": 1, "vharr": 2, "concord": -1}   # -1 = the core

const SYL_A := ["Ka", "Vel", "Or", "Thal", "Myr", "Sa", "Dra", "Quel", "Ix", "Bel", "Cor", "Zan", "Ner", "Ul", "Pha", "Rho", "Tor", "Ves", "Lyr", "Ash", "Kor", "Mau", "Sel", "Tir", "Hal", "Bra", "Eo", "Cy"]
const SYL_B := ["", "a", "e", "o", "i", "an", "ar", "en", "il", "or"]
const SYL_C := ["ra", "x", "th", "nis", "dor", "lia", "on", "us", "mere", "vane", "ka", "rin", "del", "gar", "ion", "ste"]
const SUFFIX := {"junction": "Crossing", "chokepoint": "Gate", "relic": "Sanctum", "commercial": "Exchange", "frontier": "Outskirts", "abandoned": "Works"}
const STRONG_SUFFIX := {"vharr": "Hive", "rust": "Hold", "concord": "Spire"}
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

const STARS := ["#ffe9a8", "#ffd0a0", "#fff4e8", "#a8c8ff", "#ffb08a", "#d8e8ff", "#ff9a7a", "#c8f0ff"]
const NEBULAE := {
	"industrial": [["#3a2a1a", "#5a3a22", "#2a3a4a"], ["#2a2420", "#4a3020", "#203040"]],
	"junction": [["#1b2d4f", "#2f5a6b", "#3a2f6b"], ["#16485a", "#1b2d4f", "#4a3a6b"]],
	"chokepoint": [["#2a1a2a", "#1a1a3a", "#3a2a1a"], ["#201830", "#302040", "#182838"]],
	"relic": [["#3a1a5a", "#5a2a6b", "#1a3a5a"], ["#2a1a4a", "#6b2f6b", "#16485a"]],
	"stronghold": [["#4a1010", "#2a0c10", "#3a1a2a"], ["#3a2c18", "#2a3a18", "#4a3a1a"], ["#3a3a2a", "#1a4a4a", "#5a4a2a"]],
	"frontier": [["#101828", "#18202a", "#20283a"], ["#0c1420", "#1a2030", "#141c28"]],
	"commercial": [["#1b3a4f", "#3a5a6b", "#4a4a2a"], ["#2a4a5a", "#4a5a3a", "#1b2d4f"]],
	"abandoned": [["#2a2a24", "#3a3022", "#22282a"], ["#2a241c", "#382c20", "#1c2228"]],
}

const PLANET_TYPES := {
	"industrial": ["metallic", "volcanic", "desert", "temperate", "metallic"],
	"junction": ["temperate", "ocean", "gas", "desert"],
	"chokepoint": ["rogue", "frozen", "magnetic"],
	"relic": ["anomalous", "crystalline", "anomalous"],
	"frontier": ["rogue", "frozen", "magnetic", "toxic"],
	"commercial": ["temperate", "ocean", "gas"],
	"abandoned": ["metallic", "desert", "rogue"],
	"stronghold_vharr": ["volcanic", "toxic", "magnetic"],
	"stronghold_rust": ["desert", "metallic", "rogue"],
	"stronghold_concord": ["crystalline", "ocean", "anomalous"],
}
const PLANET_COUNT := {"industrial": [4, 6], "junction": [2, 4], "chokepoint": [1, 3], "relic": [2, 4], "stronghold": [3, 5], "frontier": [1, 3], "commercial": [2, 3], "abandoned": [3, 5]}
const ROCK_MULT := {"industrial": 1.35, "junction": 0.9, "chokepoint": 0.8, "relic": 0.9, "stronghold": 1.1, "frontier": 1.0, "commercial": 0.7, "abandoned": 1.0}
## Resources an archetype favours (added on top of the rank-appropriate pool).
const FAVOURS := {
	"industrial": [1, 2, 14, 16, 8, 3, 4, 1, 14],
	"junction": [15, 9, 10, 19, 18],
	"chokepoint": [8, 22, 21, 4],
	"relic": [13, 31, 12, 7, 30, 13],
	"frontier": [7, 20, 24, 27, 28, 29, 30],
	"commercial": [18, 19, 11, 6],
	"abandoned": [32, 1, 14, 2, 16, 15],
	"stronghold": [21, 22, 11, 6],
}
## Base economic weight of an archetype in the strategic value score.
const ARCH_VALUE := {"home": 1.0, "industrial": 1.4, "junction": 1.2, "chokepoint": 1.0, "relic": 1.5, "stronghold": 1.3, "frontier": 0.9, "commercial": 1.6, "abandoned": 0.8}

static func size_ok(total: int) -> int:
	return maxi(MIN_TOTAL, total)

## Raw (minable) resources: every one must stay obtainable.
static func raw_resources(db) -> Array:
	var out: Array = []
	for i in range(db.res_count):
		if str(db.res(i).get("cat", "")) != "refined":
			out.append(i)
	return out

static func generate(db, seed_v: int, total: int) -> Dictionary:
	total = size_ok(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 2654435761 + 97
	var m := total - HOME
	var arms := 3 if total < 80 else 4
	var pos: Array = []
	var arm_of: Array = []
	# --- layout: home cluster down the outer end of arm 0, Kepler outermost
	var twist := 2.6
	var arm0 := rng.randf() * TAU
	for h in range(HOME):
		var r := 0.95 - h * 0.075
		pos.append(_spiral(arm0, r, twist) + Vector2(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.02, 0.02)))
		arm_of.append(0)
	var core_n := maxi(2, roundi(m * 0.18))
	var min_d := 0.9 / sqrt(float(total)) * 0.55
	var tries := 0
	while pos.size() < total and tries < total * 400:
		tries += 1
		var k := pos.size() - HOME
		var p: Vector2
		var arm := -1
		if k < core_n:
			p = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.24
		else:
			arm = (k - core_n) % arms
			var r := rng.randf_range(0.26, 0.97 if arm != 0 else 0.6)
			var spread := 0.05 + 0.05 * r
			p = _spiral(arm0 + arm * TAU / arms, r, twist) + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
		var clear := true
		for q in pos:
			if p.distance_to(q) < min_d:
				clear = false
				break
		if clear:
			pos.append(p)
			arm_of.append(arm)
	while pos.size() < total:
		# dense fallback (never hit at sane sizes): loosen the spacing
		pos.append(Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.2, 0.95))
		arm_of.append(-1)
	# --- lanes: home chain, Euclidean MST backbone, then short extra links
	var n := total
	var adj: Array = []
	for i in range(n):
		adj.append([])
	var lanes: Array = []
	for h in range(HOME - 1):
		_link(adj, lanes, h, h + 1)
	var parent: Array = range(n)
	for h in range(HOME - 1):
		_union(parent, h, h + 1)
	var edges: Array = []
	for i in range(n):
		for j in range(i + 1, n):
			edges.append([pos[i].distance_squared_to(pos[j]), i, j])
	edges.sort_custom(func(a, b): return a[0] < b[0])
	for e in edges:
		var a: int = e[1]
		var b: int = e[2]
		if _find(parent, a) != _find(parent, b) and not _crosses(pos, lanes, a, b):
			_union(parent, a, b)
			_link(adj, lanes, a, b)
	for e in edges:
		# anything still split (a crossing blocked every short link) joins anyway
		if _find(parent, e[1]) != _find(parent, e[2]):
			_union(parent, e[1], e[2])
			_link(adj, lanes, e[1], e[2])
	for i in range(n):
		var near: Array = []
		for j in range(n):
			if j != i:
				near.append([pos[i].distance_to(pos[j]), j])
		near.sort_custom(func(a, b): return a[0] < b[0])
		var nd: float = near[0][0]
		for c in near.slice(0, 4):
			var j: int = c[1]
			if adj[i].has(j) or float(c[0]) > nd * 1.75 or adj[i].size() >= 4 or adj[j].size() >= 4:
				continue
			if i < HOME and j < HOME:
				continue
			if rng.randf() < 0.55 and not _crosses(pos, lanes, i, j):
				_link(adj, lanes, i, j)
	# Kepler always gets a generated neighbour for early exploration
	if not _has_generated_neighbour(adj, 0):
		var best := -1
		for j in range(HOME, n):
			if best < 0 or pos[0].distance_to(pos[j]) < pos[0].distance_to(pos[best]):
				best = j
		_link(adj, lanes, 0, best)
	# --- graph metrics
	var bc := _betweenness(adj)
	var art := _articulation(adj)
	var hops_home := _bfs(adj, range(HOME))
	# --- faction home regions: capital near the middle of its arm (Concord in the core)
	var faction: Array = []
	var protect: Array = []
	var capital: Array = []
	for i in range(n):
		faction.append("")
		protect.append(false)
		capital.append(false)
	var region_n := maxi(2, roundi(m * 0.11))
	var near_kepler := _generated_neighbours(adj, 0)
	for fk in ["concord", "rust", "vharr"]:
		var want: int = FACTION_ARM[fk]
		var cap_i := -1
		var best_score := -1e9
		for i in range(HOME, n):
			if faction[i] != "" or near_kepler.has(i):
				continue
			var r: float = pos[i].length()
			var score := 0.0
			if want < 0:
				score = -r * 4.0
			else:
				score = (3.0 if arm_of[i] == want else 0.0) - absf(r - 0.6) * 2.0 + float(hops_home[i]) * (0.15 if fk == "vharr" else 0.0)
			if score > best_score:
				best_score = score
				cap_i = i
		if cap_i < 0:
			continue
		capital[cap_i] = true
		var region := _bfs(adj, [cap_i])
		var order: Array = range(HOME, n)
		order.sort_custom(func(a, b): return region[a] < region[b] or (region[a] == region[b] and a < b))
		var got := 0
		for i in order:
			if got >= region_n:
				break
			if faction[i] != "" or near_kepler.has(i):
				continue
			faction[i] = fk
			protect[i] = true
			got += 1
	# --- archetypes
	var arch: Array = []
	for i in range(n):
		arch.append("home" if i < HOME else "")
	for i in range(HOME, n):
		if capital[i]:
			arch[i] = "stronghold"
	if m >= 60:
		# big galaxies: the Vharr fortify more of their space
		var extra := roundi(m * 0.02)
		for i in range(HOME, n):
			if extra > 0 and faction[i] == "vharr" and arch[i] == "":
				arch[i] = "stronghold"
				extra -= 1
	var free := func(i: int) -> bool: return i >= HOME and arch[i] == ""
	_take(arch, range(HOME, n).filter(func(i): return free.call(i) and art.has(i)), func(a, b): return bc[a] > bc[b], maxi(1, roundi(m * 0.1)), "chokepoint")
	if not arch.has("chokepoint"):
		_take(arch, range(HOME, n).filter(func(i): return free.call(i) and adj[i].size() <= 3), func(a, b): return bc[a] > bc[b], 1, "chokepoint")
	_take(arch, range(HOME, n).filter(func(i): return free.call(i) and adj[i].size() >= 3), func(a, b): return adj[a].size() > adj[b].size() or (adj[a].size() == adj[b].size() and bc[a] > bc[b]), maxi(1, roundi(m * 0.1)), "junction")
	if not arch.has("junction"):
		_take(arch, range(HOME, n).filter(free), func(a, b): return adj[a].size() > adj[b].size(), 1, "junction")
	_take(arch, range(HOME, n).filter(func(i): return free.call(i) and not protect[i]), func(a, b): return bc[a] > bc[b], maxi(1, roundi(m * 0.05)), "commercial")
	_take(arch, range(HOME, n).filter(free), func(a, b): return pos[a].length() < pos[b].length(), maxi(1, roundi(m * 0.1)), "relic")
	_take(arch, range(HOME, n).filter(func(i): return free.call(i) and not protect[i]), func(a, b): return adj[a].size() < adj[b].size() or (adj[a].size() == adj[b].size() and pos[a].length() > pos[b].length()), maxi(1, roundi(m * 0.12)), "frontier")
	var mids: Array = range(HOME, n).filter(func(i): return free.call(i) and not protect[i])
	_shuffle(mids, rng)
	_take(arch, mids, func(a, b): return false, maxi(1, roundi(m * 0.1)), "abandoned")
	for i in range(HOME, n):
		if arch[i] == "":
			arch[i] = "industrial"
	# a free port (centralised exchange) always lies within two jumps of Kepler
	# Reach, so every player can reach one early
	var dk := _bfs(adj, [0])
	var early := false
	for i in range(HOME, n):
		if arch[i] == "commercial" and int(dk[i]) <= 2:
			early = true
	if not early:
		var best_e := -1
		for j in _generated_neighbours(adj, 0):
			if not protect[j] and arch[j] != "stronghold" and (best_e < 0 or pos[0].distance_to(pos[j]) < pos[0].distance_to(pos[best_e])):
				best_e = j
		if best_e >= 0:
			var was: String = arch[best_e]
			arch[best_e] = "commercial"
			if was != "industrial" and was != "":
				# keep the archetype it displaced somewhere else
				for i in range(n - 1, HOME - 1, -1):
					if arch[i] == "industrial" and not protect[i] and i != best_e:
						arch[i] = was
						break
		# a commercial capital is neutral ground: never inside a faction's region
	for i in range(HOME, n):
		if arch[i] == "commercial":
			faction[i] = ""
			protect[i] = false
	# every archetype must exist, even in a tiny galaxy: convert spare industrials
	for a in ARCHETYPES:
		if not arch.has(a):
			for i in range(n - 1, HOME - 1, -1):
				if arch[i] == "industrial" and not protect[i]:
					arch[i] = a
					break
	# --- difficulty rank on the home cluster's planet scale (0..29 there)
	var home_mid := [3.5, 10.5, 16.0, 21.5, 27.0]
	var rank: Array = []
	for i in range(n):
		if i < HOME:
			rank.append(home_mid[i])
			continue
		var best := 1e9
		var d := _bfs(adj, [i])
		for h in range(HOME):
			best = minf(best, home_mid[h] + 4.5 * float(d[h]))
		best += {"stronghold": 5.0, "frontier": 3.0, "relic": 2.0, "commercial": -2.0, "chokepoint": 1.0}.get(arch[i], 0.0)
		rank.append(maxf(6.0, best))
	# --- systems and planets
	var used_names := {}
	for h in range(HOME):
		used_names[str(db.data.SYSTEMS[h].name)] = true
	var home_cur := _home_curves(db)
	var systems: Array = []
	for i in range(HOME, n):
		var srng := RandomNumberGenerator.new()
		srng.seed = seed_v * 7919 + i * 104729
		var a: String = arch[i]
		var fk: String = faction[i]
		var base := _name(srng, used_names)
		var sname := base
		if a == "stronghold":
			sname = base + " " + str(STRONG_SUFFIX.get(fk, "Hold"))
		elif SUFFIX.has(a) and srng.randf() < 0.7:
			sname = base + " " + str(SUFFIX[a])
		var neb: Array = NEBULAE[a][srng.randi() % NEBULAE[a].size()]
		if a == "stronghold":
			neb = NEBULAE.stronghold[{"vharr": 0, "rust": 1, "concord": 2}.get(fk, 0)]
		var cnt: Array = PLANET_COUNT[a]
		var np := srng.randi_range(int(cnt[0]), int(cnt[1]))
		var planets := make_planets(db, srng, a, fk, base, float(rank[i]), np, seed_v * 31 + i * 977, home_cur)
		systems.append({
			"key": "g%d" % i, "name": sname, "star": STARS[srng.randi() % STARS.size()], "nebula": neb,
			"desc": str(ARCH_INFO[a].desc), "planets": planets, "generated": true,
		})
	# --- obtainability: every raw resource outside protected home regions
	ensure_obtainable(db, systems, arch, protect, HOME)
	# --- strategic value: economy x archetype + position (betweenness)
	var value := strategic_value(db, systems, arch, bc, HOME)
	for i in range(n):
		var extra := {"pos": pos[i], "arm": arm_of[i], "lanes": adj[i].duplicate(), "archetype": arch[i], "faction": faction[i],
			"protected": protect[i], "capital": capital[i], "tier": int(hops_home[i]), "rank": rank[i], "value": value[i],
			"betweenness": bc[i]}
		if i >= HOME:
			systems[i - HOME].merge(extra)
	var home: Array = []
	for h in range(HOME):
		home.append({"pos": pos[h], "arm": 0, "lanes": adj[h].duplicate(), "archetype": "home", "home": true, "faction": "", "protected": true,
			"capital": h == 0, "tier": 0, "rank": rank[h], "value": value[h], "betweenness": bc[h]})
	return {"home": home, "systems": systems, "lanes": lanes, "seed": seed_v, "total": total}


# ------------------------------------------------- shared with galaxy/atlas.gd

## The planets of one generated system: `np` worlds of the archetype's types,
## sized and stocked on the home cluster's curves from `rank` up. seed_base
## makes each planet's own seed (rocks, surface, sites).
static func make_planets(db, srng: RandomNumberGenerator, a: String, fk: String, base: String, rank: float, np: int, seed_base: int, home_cur: Dictionary) -> Array:
	var planets: Array = []
	for k in range(np):
		var types: Array = PLANET_TYPES.get(a + "_" + fk, PLANET_TYPES.get(a, PLANET_TYPES.industrial)) if a == "stronghold" else PLANET_TYPES.get(a, PLANET_TYPES.industrial)
		var t: String = types[srng.randi() % types.size()]
		var pr: float = rank + k * 0.9
		var pl := {
			"name": base + " " + ROMAN[k],
			"type": t,
			"count": roundi(_curve(home_cur.count, pr) * float(ROCK_MULT.get(a, 1.0)) * srng.randf_range(0.9, 1.1)),
			"hard": snappedf(_curve(home_cur.hard, pr), 0.1),
			"radius": roundi(clampf(_curve(home_cur.radius, pr) * srng.randf_range(0.92, 1.08), 1150.0, 3600.0) / 10.0) * 10,
			"resources": _resources(db, srng, a, pr, home_cur.first),
			"rank": pr,
			"seed": posmod(seed_base + k * 131, 2147483647),
		}
		if a == "abandoned":
			pl["depleted"] = snappedf(srng.randf_range(0.35, 0.6), 0.01)
			pl["derelicts"] = srng.randi_range(2, 4)
		planets.append(pl)
	return planets

## Every raw resource occurs in some system outside the protected faction
## regions. `systems` are the generated systems, which start at index `first`.
static func ensure_obtainable(db, systems: Array, arch: Array, protect: Array, first: int):
	var have := {}
	for gi in range(systems.size()):
		var si := gi + first
		if protect[si]:
			continue
		for pl in systems[gi].planets:
			for r in pl.resources:
				have[int(r)] = true
	for r in raw_resources(db):
		if have.has(r):
			continue
		var prefer: Array = ["relic", "frontier"] if db.rarity(r) >= 4 else ["industrial", "abandoned", "junction", "frontier", "relic", "chokepoint", "commercial"]
		var placed := false
		for want in prefer:
			for gi in range(systems.size()):
				var si := gi + first
				if arch[si] == want and not protect[si]:
					var pl: Dictionary = systems[gi].planets[(r + gi) % systems[gi].planets.size()]
					pl.resources.append(r)
					pl.resources.append(r)
					placed = true
					break
			if placed:
				break
		if not placed:
			for gi in range(systems.size()):
				if not protect[gi + first]:
					systems[gi].planets[0].resources.append(r)
					break

## Strategic value per system: economy x archetype + position (betweenness).
## Systems before `first` are the hand-built ones in content SYSTEMS.
static func strategic_value(db, systems: Array, arch: Array, bc: Array, first: int) -> Array:
	var n := arch.size()
	var bmax := 0.0
	for v in bc:
		bmax = maxf(bmax, v)
	var econs: Array = []
	for i in range(n):
		var econ := 0.0
		var pls: Array = db.data.SYSTEMS[i].planets if i < first else systems[i - first].planets
		for pl in pls:
			var rv := 0.0
			for r in pl.resources:
				rv += sqrt(float(db.res(int(r)).value))
			econ += sqrt(float(pl.count)) * rv / maxf(1.0, pl.resources.size())
		econs.append(econ)
	var sorted_e: Array = econs.duplicate()
	sorted_e.sort()
	var med: float = maxf(1.0, sorted_e[sorted_e.size() / 2])
	var value: Array = []
	for i in range(n):
		# economy is about 10 for a typical system; position adds up to ~100
		var pos_v := pow(float(bc[i]) / maxf(1.0, bmax), 2.0) * 90.0
		if arch[i] == "chokepoint":
			pos_v *= 1.6
		elif arch[i] == "junction":
			pos_v *= 1.3
		value.append(snappedf(10.0 * float(econs[i]) / med * float(ARCH_VALUE.get(arch[i], 1.0)) + pos_v, 0.1))
	return value

# ------------------------------------------------------------------ helpers

static func _spiral(a0: float, r: float, twist: float) -> Vector2:
	return Vector2.from_angle(a0 + r * twist) * r

static func _link(adj: Array, lanes: Array, a: int, b: int):
	if a == b or adj[a].has(b):
		return
	adj[a].append(b)
	adj[b].append(a)
	lanes.append([mini(a, b), maxi(a, b)])

static func _find(parent: Array, a: int) -> int:
	while parent[a] != a:
		parent[a] = parent[parent[a]]
		a = parent[a]
	return a

static func _union(parent: Array, a: int, b: int):
	parent[_find(parent, a)] = _find(parent, b)

static func _crosses(pos: Array, lanes: Array, a: int, b: int) -> bool:
	for l in lanes:
		if l[0] == a or l[1] == a or l[0] == b or l[1] == b:
			continue
		if Geometry2D.segment_intersects_segment(pos[a], pos[b], pos[l[0]], pos[l[1]]) != null:
			return true
	return false

static func _has_generated_neighbour(adj: Array, i: int) -> bool:
	return not _generated_neighbours(adj, i).is_empty()

static func _generated_neighbours(adj: Array, i: int) -> Array:
	return adj[i].filter(func(j): return j >= HOME)

## Hop distance from any of `sources` to every node (unreachable = 1e6).
static func _bfs(adj: Array, sources: Array) -> Array:
	var d: Array = []
	d.resize(adj.size())
	d.fill(1000000)
	var q: Array = []
	for s in sources:
		d[s] = 0
		q.append(s)
	var head := 0
	while head < q.size():
		var u: int = q[head]
		head += 1
		for v in adj[u]:
			if d[v] > d[u] + 1:
				d[v] = d[u] + 1
				q.append(v)
	return d

## Brandes betweenness centrality (unweighted).
static func _betweenness(adj: Array) -> Array:
	var n := adj.size()
	var cb: Array = []
	cb.resize(n)
	cb.fill(0.0)
	for s in range(n):
		var stack: Array = []
		var preds: Array = []
		var sigma: Array = []
		var dist: Array = []
		for i in range(n):
			preds.append([])
			sigma.append(0.0)
			dist.append(-1)
		sigma[s] = 1.0
		dist[s] = 0
		var q: Array = [s]
		var head := 0
		while head < q.size():
			var v: int = q[head]
			head += 1
			stack.append(v)
			for w in adj[v]:
				if dist[w] < 0:
					dist[w] = dist[v] + 1
					q.append(w)
				if dist[w] == dist[v] + 1:
					sigma[w] += sigma[v]
					preds[w].append(v)
		var delta: Array = []
		delta.resize(n)
		delta.fill(0.0)
		while not stack.is_empty():
			var w: int = stack.pop_back()
			for v in preds[w]:
				delta[v] += sigma[v] / sigma[w] * (1.0 + delta[w])
			if w != s:
				cb[w] += delta[w]
	for i in range(n):
		cb[i] = cb[i] * 0.5
	return cb

## Articulation points (iterative Tarjan): systems whose loss splits the map.
static func _articulation(adj: Array) -> Dictionary:
	var n := adj.size()
	var disc: Array = []
	var low: Array = []
	var par: Array = []
	for i in range(n):
		disc.append(-1)
		low.append(0)
		par.append(-1)
	var out := {}
	var t := 0
	for root in range(n):
		if disc[root] >= 0:
			continue
		var children := 0
		var stack: Array = [[root, 0]]
		disc[root] = t
		low[root] = t
		t += 1
		while not stack.is_empty():
			var top: Array = stack[stack.size() - 1]
			var u: int = top[0]
			var k: int = top[1]
			if k < adj[u].size():
				top[1] = k + 1
				var v: int = adj[u][k]
				if disc[v] < 0:
					par[v] = u
					disc[v] = t
					low[v] = t
					t += 1
					if u == root:
						children += 1
					stack.append([v, 0])
				elif v != par[u]:
					low[u] = mini(low[u], disc[v])
			else:
				stack.pop_back()
				var p: int = par[u]
				if p >= 0:
					low[p] = mini(low[p], low[u])
					if p != root and low[u] >= disc[p]:
						out[p] = true
		if children > 1:
			out[root] = true
	return out

static func _take(arch: Array, cands: Array, cmp: Callable, k: int, label: String):
	cands.sort_custom(cmp)
	for i in cands:
		if k <= 0:
			return
		if arch[i] == "":
			arch[i] = label
			k -= 1

static func _shuffle(a: Array, rng: RandomNumberGenerator):
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

static func _name(rng: RandomNumberGenerator, used: Dictionary) -> String:
	for attempt in range(50):
		var s: String = SYL_A[rng.randi() % SYL_A.size()] + SYL_B[rng.randi() % SYL_B.size()] + SYL_C[rng.randi() % SYL_C.size()]
		if not used.has(s):
			used[s] = true
			return s
	var s2 := "Sector %d" % used.size()
	used[s2] = true
	return s2

## Home cluster curves: count, hardness and radius by planet rank (0..29),
## and the first rank at which each resource appears.
static func _home_curves(db) -> Dictionary:
	var count: Array = []
	var hard: Array = []
	var radius: Array = []
	var first := {}
	var k := 0
	for s in db.data.SYSTEMS:
		for p in s.planets:
			count.append(float(p.count))
			hard.append(float(p.hard))
			radius.append(float(p.radius))
			for r in p.resources:
				if not first.has(int(r)):
					first[int(r)] = k
			k += 1
	return {"count": count, "hard": hard, "radius": radius, "first": first}

## Sample a home curve at a fractional rank; past the end it keeps growing
## at the last step's rate (hardness compounds, counts flatten).
static func _curve(c: Array, r: float) -> float:
	var n := c.size()
	if r <= 0.0:
		return float(c[0])
	if r < n - 1:
		var i := int(r)
		return lerpf(float(c[i]), float(c[i + 1]), r - i)
	var last := float(c[n - 1])
	var prev := float(c[n - 2])
	var growth := clampf(last / maxf(1.0, prev), 1.0, 1.08)
	return last * pow(growth, r - (n - 1))

static func _resources(db, rng: RandomNumberGenerator, a: String, rank: float, first: Dictionary) -> Array:
	var pool: Array = []
	for r in first:
		if float(first[r]) <= rank + 3.0:
			pool.append(int(r))
	pool.sort()
	var out: Array = []
	var n := rng.randi_range(4, 6)
	var fav: Array = FAVOURS.get(a, [])
	for j in range(n):
		var pick: int
		if not fav.is_empty() and rng.randf() < 0.5:
			pick = int(fav[rng.randi() % fav.size()])
			# refined iron in abandoned works stands for scrap: only raws stay in belts
			if pick >= 32:
				pick = 1
		else:
			pick = int(pool[rng.randi() % pool.size()])
		out.append(pick)
	return out
