extends RefCounted
## Mission markers (v0.55): where every contract you've taken wants you,
## for the maps. Reached as g.marks.
##
## One list of targets, read from every board the Contracts app reads
## (space missions, on-foot and surface contracts, cargo hauls, mining plots,
## merc jobs, rescues), each {key, title, label, col, si, wi, p, place}:
##   key    the Contracts app's entry key ("job:12", "ground:g4", ...)
##   si/wi  star system and planet of the next stop (wi -1: anywhere in si)
##   p      world position at that planet (Vector2), or null
##   place  "space", "station" (the objective is at the station's hub) or
##          "surface" (land at a site)
##
## One target is tracked at a time, like a quantum marker: the job you took
## last, or the one you chose with TRACK in the Contracts app. The galaxy
## map draws the route to its system and rings the system and planet, the
## system view marks its planet, and the minimap and world view point at it
## once you're on its planet. Untracked jobs get smaller marks on the same
## maps. The tracked key lives in the Contracts app's store
## (S.contracts_ui.track), so old saves need nothing.
##
## For the on-foot station maps: station_marks(si) lists the jobs whose next
## stop is the station in system si (cargo to deliver, survivors to drop off,
## ore orders to hand in).

const MISSION := Color("#ff6bd6")      # the tracked mission's marker and route
const CACHE_MS := 500

var g
var _list: Array = []
var _ms := -100000

func _init(game):
	g = game

func ui_store() -> Dictionary:
	return g.contracts_app.st() if g.get("contracts_app") != null else {}

# ------------------------------------------------------------- the list

## Every active job's next stop. Cached for half a second: the minimap asks
## ten times a second.
func targets(fresh := false) -> Array:
	var now := Time.get_ticks_msec()
	if fresh or now - _ms >= CACHE_MS:
		_ms = now
		_list = _collect()
		_auto_track()
	return _list

func invalidate():
	_ms = -100000

func _t(key: String, title: String, col: Color, wi: int, p, label: String, place := "space", site := "") -> Dictionary:
	var si: int = g.db.system_of(wi) if wi >= 0 and wi < g.db.planets.size() else -1
	return {"key": key, "title": title, "label": label, "col": col, "si": si, "wi": wi, "p": p, "place": place, "site": site}

func _cat_col(cat: String) -> Color:
	var C: Dictionary = g.contracts_app.CATS if g.get("contracts_app") != null else {}
	return C[cat][1] if C.has(cat) else Color("#f6e3a6")

func _collect() -> Array:
	var out: Array = []
	if g.S.is_empty() or not g.S.has("worlds"):
		return out
	_space(out)
	_ground(out)
	_cargo(out)
	_plots(out)
	_merc(out)
	for mod in ["outlaws", "gevents", "crew", "epod", "captains"]:
		if g.get(mod) != null:
			for k in g.get(mod).marks():
				out.append(_t(str(k[0]), str(k[1]), k[2], int(k[3]), k[4], str(k[5])))
	_rescue(out)
	return out.filter(func(t): return int(t.si) >= 0)

func _space(out: Array):
	if g.get("jobs") == null or not g.S.has("contracts"):
		return
	for o in g.S.contracts.active:
		var key := "job:%d" % int(o.id)
		var col: Color = _cat_col(g.contracts_app._space_cat(o)) if g.get("contracts_app") != null else Color("#f6e3a6")
		var title := str(o.get("text", "Job"))
		if g.jobs.is_field(o):
			var tg: Dictionary = g.jobs.target(o)
			if tg.is_empty():
				continue
			var at_home: bool = (str(o.kind) == "talk" and not o.has("mother")) or (str(o.kind) == "extract" and (tg.p as Vector2) == Vector2.ZERO)
			if str(o.kind) == "land":
				out.append(_t(key, title, col, int(tg.planet), tg.p, str(tg.label), "surface", str(o.site_key)))
				continue
			out.append(_t(key, title, col, int(tg.planet), tg.p, str(tg.label), "station" if at_home else "space"))
			continue
		# ore orders, clearances and expansions: a sector on a planet, or the station
		var wi := int(o.get("planet", -1))
		var sec := int(o.get("sector", -1))
		var kn: String = str(g.jobs.KIND_NAMES.get(str(o.kind), "Job")).to_upper()
		if wi >= 0 and sec >= 0 and g.get("claims") != null:
			out.append(_t(key, title, col, wi, g.claims.centre(wi, sec), kn))
		elif wi >= 0:
			# an expansion is built anywhere in that planet's space: no spot
			out.append(_t(key, title, col, wi, null, kn))
		else:
			# goods for your home stock: delivered at your base
			var bw: int = g.base.base_wi() if g.get("base") != null else 0
			out.append(_t(key, title, col, bw, Vector2.ZERO, kn, "station"))

func _ground(out: Array):
	var gr = g.get("ground")
	if gr == null:
		return
	var m: Dictionary = gr.active()
	if m.is_empty() or m.has("story_job"):
		return
	var col := _cat_col("backroom" if bool(m.get("illegal", false)) else "onfoot")
	var wi := int(m.get("wi", -1))
	if wi < 0:
		return
	if m.has("site_key") and g.get("sites") != null and g.get("landing") != null:
		var s: Dictionary = g.sites.site(str(m.site_key))
		var p = g.landing.site_pos(str(m.site_key), wi) if not s.is_empty() else null
		out.append(_t("ground:" + str(m.id), str(m.name), col, wi, p, "LAND: " + str(m.get("site", "")).to_upper(), "surface", str(m.site_key)))
		return
	out.append(_t("ground:" + str(m.id), str(m.name), col, wi, gr.site_pos(m), str(m.get("site", "CONTRACT")).to_upper()))

func _cargo(out: Array):
	var m = g.get("merchant")
	if m == null:
		return
	for j in m.st().jobs:
		var to := int(j.get("to", -1))
		if to < 0 or to >= g.db.systems.size():
			continue
		var wi: int = g.universe.station_planet(to)
		var key := "cargo:%s" % str(j.get("id", j.get("res", "")))
		if j.has("drop"):
			out.append(_t(key, "Hand over %d %s in empty space" % [int(j.n), m.load_name(j)], _cat_col("backroom"), int(j.drop.wi), j.drop.p if str(j.drop.st) in ["go", "fight"] else null, "DROP-OFF"))
			continue
		out.append(_t(key, "Haul %d %s to %s" % [int(j.n), m.load_name(j), g.universe.station_name(to)], _cat_col("cargo"), wi, Vector2.ZERO,
			"DELIVER: " + str(g.universe.station_name(to)).to_upper(), "station"))

func _plots(out: Array):
	var pp = g.get("plots")
	if pp == null:
		return
	for j in pp.st().jobs:
		var wi := int(j.wi)
		var p = g.claims.centre(wi, int(j.k)) if g.get("claims") != null else null
		out.append(_t("plot:%d" % int(j.id), "Mine %d units in plot %d" % [int(j.n), int(j.k) + 1], _cat_col("mining"), wi, p, "PLOT %d" % (int(j.k) + 1)))

func _merc(out: Array):
	var mc = g.get("merc")
	if mc == null:
		return
	for j in mc.st().jobs:
		var wi := int(j.get("wi", -1))
		if wi < 0:
			continue
		var kind := str(j.get("kind", ""))
		var col := _cat_col("backroom" if kind in ["heist", "prize"] else "combat")
		var key := "merc:%d" % int(j.id)
		var title: String = g.contracts_app.title_case(mc.describe(j))
		var p = null
		var label := kind.to_upper()
		match kind:
			"bounty":
				var s: Dictionary = mc.bounty_ship(j) if wi == int(g.S.current) else {}
				p = s.p if not s.is_empty() else j.get("p", null)
				label = "WANTED: " + str(j.get("name", "")).to_upper()
			"escort":
				var f: Dictionary = g.combat.find(g.S.worlds[wi], int(j.get("ship", -1))) if wi == int(g.S.current) else {}
				p = f.p if not f.is_empty() else j.get("to", null)
				label = "ESCORT: " + str(j.get("to_name", "")).to_upper()
			"prize":
				label = "PRIZE: %s FREIGHT" % str(g.factions.def(str(j.get("fac", ""))).get("short", "")).to_upper()
				var pr: Array = g.piracy.prey(j) if g.get("piracy") != null else []
				if not pr.is_empty():
					p = pr[0]
				elif int(j.get("got", 0)) >= int(j.get("need", 1)):
					wi = int(g.universe.outlaw_wi())
					p = g.universe.outlaw_pos(wi)
					label = "COLLECT YOUR PRIZE"
				else:
					p = Vector2.ZERO
			"runner", "heist":
				label = ("RAID " if kind == "runner" else "HEIST ") + str(j.get("call", "")).to_upper()
				var o: Dictionary = mc.raid_ship(j) if wi == int(g.S.current) else {}
				if not o.is_empty():
					p = o.p
				elif wi == int(g.S.current) and g.get("traffic") != null:
					var a: Dictionary = g.traffic.agent(int(j.get("target", -1)))
					if not a.is_empty():
						var w: Array = g.traffic.where(a)
						p = w[0]
				if p == null:
					p = Vector2.ZERO      # docked at the station it works out of
		out.append(_t(key, title, col, wi, p, label))

func _rescue(out: Array):
	var rl = g.get("roles")
	if rl == null:
		return
	for r in rl.rescues():
		var key := "rescue:%d" % int(r.id)
		if bool(r.get("aboard", false)):
			# aboard: any station takes them, so point at this system's
			var cur := int(g.S.current)
			var si: int = g.db.system_of(cur)
			out.append(_t(key, g.contracts_app.title_case(rl.describe(r)), _cat_col("salvage"), g.universe.station_planet(si), Vector2.ZERO, "DROP OFF SURVIVORS", "station"))
		else:
			out.append(_t(key, g.contracts_app.title_case(rl.describe(r)), _cat_col("salvage"), int(r.wi), r.p, "RESCUE"))

# ------------------------------------------------------------- tracking

## A job that wasn't there last time was just taken: it becomes the tracked
## one. A tracked job that has gone (finished, failed) hands over to the
## first one left.
func _auto_track():
	var s := ui_store()
	if s.is_empty():
		return
	var seen: Array = s.get("seen", [])
	var keys: Array = []
	for t in _list:
		keys.append(str(t.key))
	for k in keys:
		if not seen.has(k):
			s.track = k
	s.seen = keys
	if not keys.has(str(s.get("track", ""))):
		s.track = keys[0] if not keys.is_empty() else ""

func tracked_key() -> String:
	targets()
	return str(ui_store().get("track", ""))

func is_tracked(key: String) -> bool:
	return key != "" and tracked_key() == key

func track(key: String):
	var s := ui_store()
	if s.is_empty():
		return
	s.track = key
	invalidate()

## The tracked job's target, or {}.
func tracked() -> Dictionary:
	var k := tracked_key()
	for t in _list:
		if str(t.key) == k:
			return t
	return {}

func by_key(key: String) -> Dictionary:
	for t in targets():
		if str(t.key) == key:
			return t
	return {}

func in_system(si: int) -> Array:
	return targets().filter(func(t): return int(t.si) == si)

func on_planet(wi: int) -> Array:
	return targets().filter(func(t): return int(t.wi) == wi)

## Systems from here to the tracked job's system ([] when it is here or
## there is no known route).
func route() -> Array:
	var t := tracked()
	if t.is_empty() or g.get("galaxy") == null:
		return []
	var here: int = g.db.system_of(int(g.S.current))
	if int(t.si) == here:
		return []
	var r = g.galaxy.route(here, int(t.si), false)
	return r if typeof(r) == TYPE_ARRAY else []

## Jobs whose next stop is the station in system si, for the on-foot
## station maps: [{key, title, label, col, tracked, zone}]. zone is the
## shop_items zone id of the room to mark; "dock" for jobs that finish as
## you dock (cargo, survivors, ore orders), which is all of them for now.
func station_marks(si: int) -> Array:
	var out: Array = []
	var k := tracked_key()
	for t in targets():
		if int(t.si) == si and str(t.place) == "station":
			out.append({"key": t.key, "title": t.title, "label": t.label, "col": t.col, "tracked": str(t.key) == k, "zone": str(t.get("zone", "dock"))})
	return out

## Short text for where the tracked job is from here.
func where_text(t: Dictionary) -> String:
	if t.is_empty():
		return ""
	var cur := int(g.S.current)
	var wi := int(t.wi)
	if wi != cur:
		var pn := str(g.db.planets[wi].name)
		if int(t.si) != g.db.system_of(cur):
			var hops: int = route().size() - 1 if is_tracked(str(t.key)) else -1
			return "%s, %s system%s" % [pn, str(g.db.systems[int(t.si)].name), (" (%d jump%s)" % [hops, "" if hops == 1 else "s"]) if hops > 0 else ""]
		return pn
	if t.p == null:
		return "here"
	var d: float = (g.S.player as Vector2).distance_to(t.p)
	return ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else "%d m" % int(d)

# ------------------------------------------------------------- drawing

## A diamond outline (filled when solid) at p.
static func diamond(ci: CanvasItem, p: Vector2, r: float, col: Color, solid := false, w := 1.5):
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	if solid:
		ci.draw_colored_polygon(pts, col)
	pts.append(p + Vector2(0, -r))
	ci.draw_polyline(pts, col if not solid else col.lightened(0.35), w)

## World view (draw.gd), after the space missions' own markers: marks for
## the other jobs on this planet, and a nav arrow round your ship pointing
## at the tracked one.
func draw_world(d, wi: int):
	var ci = d.ci
	var k := 1.0 / maxf(0.3, g.zoom)
	var tk := tracked_key()
	for t in on_planet(wi):
		if t.p == null:
			continue
		var p: Vector2 = t.p
		var own: bool = str(t.key).begins_with("job:") and str(t.place) == "space"
		var is_t: bool = str(t.key) == tk
		if not own and str(t.site) == "" and d.visible(p, 120):
			var col: Color = MISSION if is_t else t.col
			var r := (13.0 + (2.5 * sin(g.time * 3.0) if is_t else 0.0)) * k
			# over an escape pod, not on it (art/finds_fx.gd)
			var at := p - Vector2(0, 62.0 if (str(t.key).begins_with("rescue:") or str(t.key).begins_with("pod:")) and g.ffx.near() else 0.0)
			diamond(ci, at, r, col, false, 2.0 * k)
			diamond(ci, at, r * 0.35, col, true, 1.0 * k)
			d.label(at + Vector2(0, -r - 9.0 * k), str(t.label), col, 12)
		if is_t:
			_nav_arrow(ci, g.landing.beacons.shown(p), k)

func _nav_arrow(ci: CanvasItem, target: Vector2, k: float):
	var me: Vector2 = g.S.player
	var dist := me.distance_to(target)
	if dist < 260.0:
		return
	var dir := (target - me) / dist
	var r := 120.0 * k
	var tip := me + dir * (r + 16.0 * k)
	var side := dir.orthogonal() * 9.0 * k
	var base := me + dir * r
	var a := 0.55 + 0.35 * sin(g.time * 4.0)
	var col := Color(MISSION, a)
	# (a polygon fails its triangulation this far out, at lightspeed)
	ci.draw_primitive(PackedVector2Array([tip, base + side, base - side]), PackedColorArray([col, col, col]), PackedVector2Array())
	ci.draw_polyline(PackedVector2Array([tip, base + side, base - side, tip]), Color(1, 1, 1, a * 0.8), 1.0 * k)
	ci.draw_line(me + dir * (r + 16.0 * k), me + dir * minf(dist - 30.0, r + 260.0 * k), Color(MISSION, 0.18), 1.5 * k)

# ------------------------------------------------------------- dev

## Dev flag --marks-demo [here|away]: takes a salvage job on this planet and
## a cargo haul to the nearest open system, and tracks one of them, for
## renders of the maps.
func dev_demo(which := "here"):
	g.S.credits = maxf(float(g.S.credits), 100000.0)
	var here: int = g.db.system_of(int(g.S.current))
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 2)
	var fac := "concord"
	var o := {"id": 9990, "faction": fac, "kind": "salvage", "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": 0}
	var r := {"credits": 0.0, "items": {}, "rep": 10.0}
	if g.jobs.make(o, r, 0):
		o.reward = r
		o.planet = int(g.S.current)
		o.site = (g.S.player as Vector2) + Vector2(900, -700)
		o.text = "Salvage a wrecked ore barge"
		g.S.contracts.offers.append(o)
		g.economy.accept(9990)
	var best := -1
	var bh := 99
	for si in range(g.db.systems.size()):
		if si == here or not g.progress.system_open(si):
			continue
		var rt = g.galaxy.route(here, si, false)
		if typeof(rt) == TYPE_ARRAY and rt.size() >= 3 and rt.size() < bh:
			bh = rt.size()
			best = si
	if best < 0:
		for si in range(g.db.systems.size()):
			var rt2 = g.galaxy.route(here, si, false)
			if si != here and typeof(rt2) == TYPE_ARRAY and rt2.size() >= 3:
				best = si
				break
	if best >= 0 and g.get("merchant") != null:
		var j: Dictionary = g.merchant.make_offer(here, best)
		j.twist = ""
		j.t0 = float(g.S.play_time)
		j.dmg = 0.0
		j.hull0 = g.combat.flag_hp()
		g.merchant.st().jobs.append(j)
	targets(true)
	if which == "here":
		track("job:9990")
	elif which == "sys" and best >= 0:
		# the map opens on the tracked job's system, as Show tracked mission does
		g.ui.gmap = {"overlay": "territory", "gz": 1.0, "pan": Vector2.ZERO, "sys": best,
			"planet": g.universe.station_planet(best), "level": 1.0}
