extends RefCounted
## Where the wonders of a capital city stand (art/wonders.gd): its own great
## piece and the small things round it. Static, the last thing built into the
## map before wear and mess (city_wear.gd), which keeps clear of it. Fills
## m.wonders; surface.gd draws them. Saves nothing.

const Wonders := preload("res://src/art/wonders.gd")
const Wear := preload("res://src/planets/city_wear.gd")
const T := 24.0
## City -> [kind, district, where in it (tiles)]. A piece on the ground takes
## the free paving nearest to that; one in the river stands just there.
const OF_CITY := {
	"city_gibbet": [["moon", "market", Vector2(90, 106.4)], ["boats", "market", Vector2(77.6, 111.2), Vector2(102.0, 111.2)]],     # in the pool of the Sink (city_lowtown.gd)
	"city_boreal": [["rink", "show", Vector2(64, 34)], ["snowbots", "show", Vector2(50, 40)]],
	"city_sovereign": [["wheel", "market", Vector2(104, 166)]],
	"city_steadfast": [["lift", "port", Vector2(64, 60)], ["canary", "market", Vector2(40, 60)]],
	"city_lumen": [["harp", "show", Vector2(64, 40)]],
	"city_terminus": [["beacon", "show", Vector2(64, 40)]],
	"city_mercato": [["scales", "port", Vector2(64, 60)]],
	"city_warhall": [["hearth", "show", Vector2(64, 40)]],
	"city_smeltmoor": [["glass", "show", Vector2(64, 60)]],
	"city_slagfall": [["stacks", "port", Vector2(64, 60)]],
	"city_grindstone": [["gears", "show", Vector2(64, 60)]],
	"city_keelhaven": [["yacht", "show", Vector2(64, 40)]],
	"city_terra": [["bells", "show", Vector2(64, 60)]],
	"city_prime": [["hover", "show", Vector2(64, 60)], ["leviathan", "show", Vector2(94, 118)]],
	"city_tollgate": [["tune", "show", Vector2(64, 60)]],
	"city_lastshift": [["plot", "show", Vector2(64, 60)]],
	"city_hollowlight": [["dig", "port", Vector2(64, 60)]],
	"city_vigil": [["dish", "show", Vector2(64, 40)]],
	"city_crownmother": [["choir", "show", Vector2(64, 60)]],
	"city_resinhold": [["mire", "show", Vector2(64, 60)]],
	"city_glasswake": [["maze", "show", Vector2(64, 60)]],
	"city_nestmoon": [["bath", "show", Vector2(64, 60)]],
	"city_maw": [["pact", "show", Vector2(64, 60)]],
	"city_waymark": [["chute", "show", Vector2(64, 78)]],
	"city_forgeheart": [["quench", "show", Vector2(64, 36)], ["mouse_forge", "show", Vector2(78, 30)]],
}
const WET := ["moon", "boats", "wheel"]

static func city(m: Dictionary, ar: Array, W: int, site: Dictionary):
	m.wonders = []
	m.steam = m.get("steam", [])         # a hot spring in the plan itself (city_plan.gd)
	var rows: Array = OF_CITY.get(str(site.get("key", "")), [])
	if rows.is_empty():
		return
	var full: PackedByteArray = Wear._taken(m, W)
	for d: Rect2i in m.get("daises", []):       # not half on a terrace, nor against a ship on show
		Wear._take(full, W, m.h, Rect2(Vector2(d.position) * T, Vector2(d.size) * T).grow(T))
	for d in m.get("displays", []):
		var n := 190.0 if bool(d.get("hero", false)) else 110.0
		Wear._take(full, W, m.h, Rect2(d.p - Vector2(n, n), Vector2(n, n) * 2.0))
	for row in rows:
		var r := Rect2i()
		for a in ar:
			if str(a.d) == str(row[1]):
				r = a.r
		var at: Vector2 = Vector2(r.position) + row[2]
		var a := {"kind": row[0], "p": at * T}
		if WET.has(row[0]):
			if row.size() > 3:
				a.to = (Vector2(r.position) + row[3]) * T
			else:                            # no giant advert near it: two big things side by side spoil both
				m.giants = (m.get("giants", []) as Array).filter(func(q): return (q.p as Vector2).distance_to(a.p) > 40.0 * T)
		else:
			var size: Vector2i = Vector2i(((Wonders.KINDS[row[0]].room as Vector2) / T).ceil())
			var q := _spot(m, full, W, Vector2i(at), size, r)
			if q.x < 0:
				continue
			a.p = (Vector2(q) + Vector2(size) * 0.5) * T
			Wear._take(full, W, m.h, Rect2(Vector2(q) * T, Vector2(size) * T))
			for body: Rect2 in Wonders.solids(a):
				m.solids.append(body)
				for i in range(m.npcs.size()):      # nobody starts out standing in it
					if body.grow(10.0).has_point(m.npcs[i]):
						m.npcs[i] = Vector2(m.npcs[i].x, body.end.y + 16.0)
		m.lamps.append(a.p + Vector2(0, 60))
		m.wonders.append(a)
		for s in Wonders.KINDS[a.kind].get("steam", []):
			m.steam.append([a.p + s, 10.0, 1.1, Color(0.86, 0.93, 1.0)])

## The north-west tile of the free, level paving nearest to `at`, or (-1, -1).
static func _spot(m: Dictionary, full: PackedByteArray, W: int, at: Vector2i, size: Vector2i, within: Rect2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := INF
	for y in range(within.position.y, within.end.y - size.y):
		for x in range(within.position.x, within.end.x - size.x):
			var d := (Vector2(x, y) + Vector2(size) * 0.5).distance_to(at)
			if d < bd and Wear._free(m, full, W, Rect2i(Vector2i(x, y), size)):
				bd = d
				best = Vector2i(x, y)
	return best
