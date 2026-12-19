extends RefCounted
## Galactic Atlas (galaxy redesign 1.3): the fixed 25-system map from
## content.json ATLAS (tools/content_atlas.py). Pure data: no game state, no
## drawing. The plan is docs/galaxy/.
##
## build(db) returns the same shape as galaxy_gen.gd generate():
##   {"home": [extra fields for systems 0-4], "systems": [new systems], "lanes"}
## so everything downstream (galaxy.gd, galaxy_sim.gd, the map) reads one
## format. Positions, lanes, territory, faction, security and difficulty come
## from data; only the planets of the 20 new systems are generated, each from
## its own system's seed, so editing one system never reshuffles another.
##
## Lanes are the established, non-hidden routes. Hidden passages are kept in
## db.routes for the map and for Phase 4 (jump drive, discovery); until then
## the Eastern Gulf has no lane to settled space, by design.

const Gen = preload("res://src/galaxy/galaxy_gen.gd")

## Atlas position (percent of a 16:10 frame) to galaxy units: x in -1..1,
## y in -0.625..0.625, centred, the same scale the seeded spiral used.
static func to_galaxy(x: float, y: float, aspect: float) -> Vector2:
	return Vector2((x - 50.0) / 50.0, (y - 50.0) / 50.0 / aspect)

static func build(db) -> Dictionary:
	var at: Dictionary = db.data.ATLAS
	var rows: Array = at.systems
	var n := rows.size()
	var home_n: int = db.data.SYSTEMS.size()
	var aspect := float(at.get("aspect", 1.6))
	var idx := {}
	for i in range(n):
		idx[str(rows[i].key)] = i
	var adj: Array = []
	for i in range(n):
		adj.append([])
	var lanes: Array = []
	var routes: Array = []
	for r in at.routes:
		var a: int = idx[str(r.a)]
		var b: int = idx[str(r.b)]
		var rec: Dictionary = r.duplicate()
		rec["ia"] = a
		rec["ib"] = b
		routes.append(rec)
		if not bool(r.hidden):
			Gen._link(adj, lanes, a, b)
	var homes: Array = []
	for i in range(n):
		if bool(rows[i].home):
			homes.append(i)
	var hops := Gen._bfs(adj, homes)
	var far := 0
	for i in range(n):
		if int(hops[i]) < 1000:
			far = maxi(far, int(hops[i]))
	var bc := Gen._betweenness(adj)
	var arch: Array = []
	var protect: Array = []
	for r in rows:
		arch.append(str(r.archetype))
		protect.append(bool(r.protected))
	var home_cur := Gen._home_curves(db)
	var systems: Array = []
	for i in range(home_n, n):
		var r: Dictionary = rows[i]
		var srng := RandomNumberGenerator.new()
		srng.seed = int(r.seed)
		var base := str(r.name).trim_prefix("The ")
		var planets := Gen.make_planets(db, srng, arch[i], str(r.faction), base, float(r.rank), int(r.planets), int(r.seed) * 31, home_cur)
		# a showcased system (5.2-5.6) names its worlds and sets their types,
		# its first world is the capital; rocks and ores stay seeded
		var named: Array = r.get("showcase", {}).get("planets", [])
		for k in range(mini(named.size(), planets.size())):
			planets[k].name = str(named[k][0])
			planets[k].type = str(named[k][1])
			if k == 0:
				planets[k]["capital"] = true
		# every system's station and capital city need a world that isn't a gas giant
		if planets.all(func(p): return str(p.type) == "gas"):
			planets[0].type = "temperate"
		systems.append({"key": str(r.key), "name": str(r.name), "star": str(r.star), "nebula": r.nebula, "desc": str(r.desc), "planets": planets})
	Gen.ensure_obtainable(db, systems, arch, protect, home_n)
	var value := Gen.strategic_value(db, systems, arch, bc, home_n)
	var home: Array = []
	for i in range(n):
		var r: Dictionary = rows[i]
		var extra := {
			"pos": to_galaxy(float(r.x), float(r.y), aspect), "atlas": Vector2(float(r.x), float(r.y)), "arm": -1,
			"lanes": adj[i].duplicate(), "archetype": arch[i], "home": bool(r.home), "start": bool(r.start),
			"faction": str(r.faction), "protected": protect[i], "capital": bool(r.capital) or bool(r.start),
			"territory": str(r.territory), "region": str(r.region), "security": str(r.security),
			"tier": int(hops[i]) if int(hops[i]) < 1000 else far + 2, "rank": float(r.rank),
			"value": value[i], "betweenness": bc[i], "atlas_seed": int(r.seed),
			"identity": r.get("identity", {}), "showcase": r.get("showcase", {}),
		}
		extra.merge(r.get("tags", {}), true)
		if i < home_n:
			home.append(extra)
		else:
			systems[i - home_n].merge(extra)
	return {"home": home, "systems": systems, "lanes": lanes, "routes": routes, "atlas": true}
