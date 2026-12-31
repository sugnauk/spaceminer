extends RefCounted
## Area maps (v0.55): the floor plan of wherever you are on foot, for the
## Wristlink's Map > Area page (src/ui/area_map_ui.gd) and the on-foot
## minimap (src/onfoot/foot_map.gd). Reached as g.area_map.
##
## It reads the walkable scene that is mounted (station deck, mothership, hangar
## and your ship's interior, the ship sales hall, your home base, a derelict
## or a boarded ship, a planet site such as a capital city or an outpost)
## straight from its own layout data, duck-typed, so the scenes need no map
## code of their own. Each floor becomes:
##   {id, name, sub, rect: Rect2 (room space), cell: wu per pixel, tex: the
##    plan drawn once as a small image, rooms: [{r, name, sub, col}],
##    pois: [{p, name, kind, to}]}
## "to" on a lift or door is the id of the floor it leads to, which is how a
## route on another floor finds its way (take the lift to L3, the hangar
## lift up to the concourse). A station's hangar and its decks share one
## map, so you can pick a shop while your ship is still on the pad.
##
## Routes, like a mobiGlas-style nav marker: set_dest() pins a room, a point
## of interest or a spot; guide() turns it into where to walk on the floor
## you are on and one line of directions. Derelicts and boarded ships are
## mapped as you explore them (fog over the rooms you haven't seen).

const Items := preload("res://src/stations/shop_items.gd")
const Path := preload("res://src/onfoot/area_path.gd")
const Photo := preload("res://src/ui/map_photo.gd")
const Ground := preload("res://src/onfoot/area_ground.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const CityAir := preload("res://src/planets/city_air.gd")
const T := 24.0
const WU_M := 0.06              # metres per world unit (people: 0.09 m per 1.5 wu voxel)
const MAX_PX := 360             # longest side of a floor image
const CITY_PX := 760            # the same for a whole capital city
const ARRIVE := 34.0            # this close to a route's end and you're there
const RIDE := {"tram": 350.0, "train": 900.0}       # worth waiting for when it saves this much walking
const FOG_R := 9.0              # tiles you can see round you in an unmapped site

const SHOP_W := 8.0             # exchange.gd's shops, in tiles
const SHOP_D := 5.0

## Plan colours (the neon HUD palette: deep blue glass, cyan keylines).
const C_FLOOR := Color(0.1, 0.16, 0.22)
const C_RAISED := Color(0.13, 0.2, 0.27)
const C_BLOCK := Color(0.19, 0.24, 0.3)
const C_EDGE := Color(0.25, 0.78, 0.92)
const C_PATH := Color(0.15, 0.2, 0.24)
const C_PAD := Color(0.24, 0.2, 0.12)
const C_PLAZA := Color(0.14, 0.2, 0.26)
const C_WATER := Color(0.05, 0.2, 0.34)
const C_HULL := Color(0.07, 0.1, 0.14)       # a station round its areas, and the line between them
const C_TRACK := Color(0.22, 0.5, 0.62)
const C_STAIRS := Color(0.3, 0.42, 0.5)

## Icons and colours of points of interest by kind (drawn by the views).
const POI_COL := {"lift": Color("#56d8ff"), "exit": Color("#8fe07a"), "stairs": Color("#8d99a8"), "door": Color("#f6e3a6"),
	"desk": Color("#f6e3a6"), "shop": Color("#f6e3a6"), "ship": Color("#8fe07a"), "seat": Color("#8fe07a"), "bench": Color("#dff2fa"),
	"objective": Color("#ff5468"), "box": Color("#4dffe6"), "pad": Color("#e1cf82"), "service": Color("#bc9ef9"), "kiosk": Color("#f6e3a6"),
	"game": Color("#a07cff"), "tram": Color("#ff8a7c"), "train": Color("#ff8a7c")}
## Room colours by the exchange's sectors (shop_items.gd SECTORS order).
const SECTOR_COL := [Color("#ff7ab8"), Color("#ff6a4a"), Color("#ffb04a"), Color("#56d8ff"), Color("#8fe07a"), Color("#c9a6ff"), Color("#7ce08a")]
const SECTOR_NAME := ["Looks", "Arms and armour", "Food and supplies", "Ship parts", "Fleet and base", "Services", "Decor"]
const SHOP_ICON := {"contracts": "jobs", "hidden": "backroom", "yard": "ship", "law": "law", "cafe": "food", "noodles": "food", "grill": "food", "bar": "canister",
	"food2": "power", "rations": "grenade", "barber": "people", "threads": "cloth", "helmets": "helmet", "armour": "armour", "guns": "gun", "pharmacy": "medpen",
	"outfit": "gear", "outfit2": "ore", "gear": "industry", "systems": "module", "ordnance": "combat", "fleet": "fleet", "modules": "home", "haulers": "crate",
	"bots": "chip", "decor": "leaf", "paint": "drop"}
const POI_ICON := {"lift": "lift", "exit": "ship", "ship": "ship", "seat": "play", "door": "fleet", "stairs": "exchange", "desk": "coin", "shop": "coin", "bench": "craft",
	"objective": "alert", "box": "armour", "pad": "ship", "service": "gear", "kiosk": "cell", "game": "play", "tram": "tram", "train": "tram"}
const ROOM_ICON := {"cargo": "crate", "med": "medpen", "hangar": "ship", "bay": "ship", "hold": "crate", "armoury": "gun", "workshop": "craft", "quarters": "home", "cabin": "home", "common": "people",
	"crew": "people", "hub": "overlay", "bridge": "play", "cockpit": "play", "hydro": "leaf", "trophy": "trophy", "cells": "cuffs", "engine": "power", "pad": "ship", "airlock": "ship",
	"observ": "galaxy", "refin": "ingot", "hire": "people", "market": "coin", "district": "map"}
const KIOSK_ICON := {"tower": "records", "contract": "jobs", "mission": "jobs", "med": "medpen", "ore": "ore", "fabric": "craft", "galley": "food", "food": "food", "outfit": "gear", "fuel": "canister",
	"repair": "gear", "claim": "industry", "law": "law", "security": "law", "trade": "coin", "market": "coin", "storage": "crate", "cargo": "crate", "craft": "craft"}
const DARK := Color("#050b12")        # rooms you haven't seen yet
const DISTRICT_COL := {"port": Color("#e1cf82"), "market": Color("#ff7ab8"), "show": Color("#56d8ff"), "food": Color("#ffb45a")}
const SHIP_ROOM := {"nose": "Cockpit", "bridge": "Bridge", "hab": "Quarters", "cargo": "Cargo bay", "hall": "Cabin", "cell": "Cells",
	"crew": "Crew bay", "med": "Med bay", "bay": "Shuttle bay", "engine": "Engine room", "magazine": "Magazine"}

var g
var dest := {}                  # {venue, floor, p, name}
var _cache := {}                # venue -> {floor id: floor} (static floors, built once a visit)
var _node_id := 0               # the scene the cache was built for
var _fog := {}                  # floor id -> PackedByteArray (1 = seen)
var _fog_img := {}              # floor id -> its texture (the plan with fog applied; "~": the dark over it)
var _fog_pic := {}              # floor id -> [plan with fog, dark, the plain plan] they are painted on
var _fog_at := {}               # floor id -> where you stood when it was last uncovered
var view_venue := ""            # the Area page's floor tab: which map, which floor
var view_floor := -1
var view_group := ""            # and the kind of place it is filtered to
var view_at := {}               # where its board stands: {fi, at, k}

func _init(game):
	g = game

# ------------------------------------------------------------------ scene

## The walkable scene on screen, or null when you're flying.
func scene() -> Node:
	var ex = g.get("exchange")
	if ex != null and ex.node != null and is_instance_valid(ex.node):
		return ex.node
	var sc = g.get("scenes")
	if sc != null and sc.in_mode() and sc.mode_node != null and is_instance_valid(sc.mode_node):
		return sc.mode_node
	return null

func kind_of(n: Node) -> String:
	if n == null:
		return ""
	var s: Script = n.get_script()
	var path := s.resource_path if s != null else ""
	if path.ends_with("planets/surface.gd"):
		return "surface"
	if path.ends_with("stations/derelict.gd") or path.ends_with("stations/warbase_raid.gd"):
		return "derelict"
	if path.ends_with("stations/exchange.gd") or path.ends_with("stations/station_deck.gd") or path.ends_with("stations/tube_deck.gd") or path.ends_with("stations/walk_deck.gd") or path.ends_with("stations/oruun_deck.gd"):
		return "exchange"      # shares its map with the hangar below
	if n.has_method("make_plan"):
		return "deck"          # walks on tile grids: stations/deck_room.gd
	if path.ends_with("stations/hangar.gd"):
		return "hangar"
	if path.ends_with("stations/sales_hall.gd") or path.ends_with("stations/ship_hall.gd"):
		return "sales_hall"
	if path.ends_with("stations/home_base.gd"):
		return "home"
	return ""

## True when there is a map for where you are.
func available() -> bool:
	return not current().is_empty()

## The map of where you are: {venue, title, sub, floors: [floor], fl (index
## of your floor), player: Vector2, face, fog}. {} when there is none.
func current() -> Dictionary:
	var n := scene()
	var k := kind_of(n)
	if k == "":
		return {}
	if n.get_instance_id() != _node_id:
		_node_id = n.get_instance_id()
		_fog_img.clear()
	var info := {}
	match k:
		"exchange", "hangar":
			info = _station(n, k)
		"deck":
			info = _one(n, "deck", func(): return {})
			if (info.floors[0] as Dictionary).is_empty():
				info.floors.clear()
				for f in range(n.FLOORS.size()):
					info.floors.append(_deck_floor(n, f))
			info.title = str(n.opts.get("label", "STATION")).to_upper()
			info.sub = str(n.opts.get("sub", n.rs.get("sub", "")))
		"sales_hall":
			info = _one(n, "sales_hall", func(): return _sales_hall(n))
			info.title = "SHIP SALES HALL"
			info.sub = "Every hull in the game, " + ("type by type" if n.has_method("guide_to") else "maker by maker")
		"home":
			info = _one(n, "home", func(): return _home(n))
			info.title = "HOME BASE"
			info.sub = "Your modules and the rooms you've built"
		"derelict":
			info = _one(n, "derelict", func(): return _tiles_floor(n))
			var ship: bool = n.get("ship_mode") == true
			info.title = "BOARDED SHIP" if ship else (str(n.mission.site).to_upper() if n.get("raised") == true else "DERELICT")
			info.sub = "Mapped as you explore"
			info.fog = true
		"surface":
			info = _one(n, "surface", func(): return _surface(n))
			var site: Dictionary = n.get("site") if n.get("site") is Dictionary else {}
			info.title = str(site.get("name", "Landing site")).to_upper()
			info.sub = {"city": "Capital city", "lz": "Landing zone", "outpost": "Outpost", "camp": "Camp", "crash": "Crash site", "ore": "Ore field"}.get(str(site.get("kind", "")), "Planet site")
	if info.is_empty() or (info.floors as Array).is_empty():
		return {}
	info.player = Vector2(n.player.p)
	info.face = float(n.player.get("face", 0.0))
	info.fl = _floor_of(info, n, k)
	info.kind = k
	# how much of it the minimap shows: open sites and the big hall need more
	info.span = {"surface": 1500.0, "sales_hall": 1200.0, "home": 1000.0}.get(k, 1200.0 if info.get("deck", false) else 820.0)
	if info.get("fog", false):
		_reveal(info)
	return info

func _one(n: Node, venue: String, build: Callable) -> Dictionary:
	var key := venue + ":" + str(n.get_instance_id())
	if not _cache.has(key):
		_cache.clear()
		_fog.clear()
		_cache[key] = [build.call()]
	return {"venue": key, "floors": _cache[key], "fog": false}

func _floor_of(info: Dictionary, n: Node, k: String) -> int:
	var fs: Array = info.floors
	var want := ""
	match k:
		"exchange", "deck":
			want = str(n.FLOORS[int(n.fl)].id)
		"hangar":
			want = "hangar"
	for i in range(fs.size()):
		if fs[i].id == want:
			return i
	return 0

func floor_index(info: Dictionary, id: String) -> int:
	for i in range((info.floors as Array).size()):
		if info.floors[i].id == id:
			return i
	return -1

# --------------------------------------------------------------- station

## Where you're docked: the station's deck (_station_deck) or Gallows Rock's four floors (_exchange_floors) and, once
## you've walked it this visit, the hangar your ship stands in (they share one
## map).
func _station(n: Node, k: String) -> Dictionary:
	var aboard: bool = k == "hangar" and n.get("aboard") == true
	var home: bool = bool(n.get("opts").get("home", false)) if n.get("opts") is Dictionary else false
	if aboard or home:
		var v := _one(n, "ship", func(): return _hangar(n, true))
		v.title = str(g.db.hull(int(g.S.hull_id)).name).to_upper()
		v.sub = "Your ship"
		return v
	if n.get("opts") is Dictionary and (n.opts.has("mother") or n.opts.has("lair") or (n.opts.has("fermata") and k == "hangar")):
		var m := _one(n, "berth", func(): return _hangar(n, false))
		m.title = str(n.opts.get("label", "")).to_upper()
		m.sub = "Your berth: the lift goes up to her decks"
		return m
	if n.get("opts") is Dictionary and n.opts.has("fermata"):
		var v := _one(n, "fermata", func(): return _exchange_floors(n, int(n.opts.wi), n.FLOORS)[0])
		v.title = str(n.opts.label)
		v.sub = str(n.opts.sub)
		return v
	var o: Dictionary = n.get("opts") if n.get("opts") is Dictionary else {}
	var wi := int(o.get("wi", g.S.current))
	var venue := "station:%d" % wi
	var den: bool = str(o.get("style", "")) == "den"
	var homes: Dictionary = load("res://src/stations/oruun_quarter.gd").floor_for(g, wi, bool(o.get("home", false)))
	var c: Dictionary = {}
	for key in _cache:
		if key == venue:
			c = _cache[key]
	if c.is_empty():
		_cache.clear()
		_fog.clear()
		c = {"_up": []}
		_cache[venue] = c
	if k == "hangar" and not c.has("hangar"):
		c["hangar"] = _hangar(n, false)
	# the floors once from their plans and, up there, once more from the live
	# scene (what stands about blocks the way too)
	var live: bool = k == "exchange"
	if (c._up as Array).is_empty() or live and not c.get("_live", false):
		var ups: bool = str(n.FLOORS[0].id) == "quarter" if live else false     # up the tower
		if den:
			c["_up"] = _exchange_floors(n if live else null, wi)
		else:
			c["_up"] = [_station_deck(_chart(o, wi), n if live and not ups else null)]
			if not homes.is_empty():
				var qf: Dictionary = _exchange_floors(n if ups else null, wi, [homes])[0]
				qf.pois[0].merge({"to": "deck", "tos": ["deck"], "name": "Lift to the main deck"}, true)
				c._up.append(qf)
		c["_live"] = live
	var floors: Array = []
	if c.has("hangar"):
		for poi in c.hangar.pois:
			if str(poi.get("tag", "")) == "L1":
				poi["to"] = str(c._up[0].id)
		floors.append(c.hangar)
	floors.append_array(c._up)
	var label: String = str(o.get("label", ""))
	return {"venue": venue, "floors": floors, "fog": false, "title": label if label != "" else "STATION", "deck": not den,
		"sub": "Hangar and exchange: %d floors joined by lifts" % c._up.size() if den else load("res://src/stations/tube_deck.gd").COUNT[floors[-1].areas.size()] + " areas joined by the tube" if not floors[-1].get("areas", []).is_empty() else "Shops, streets and docks, all on foot" if str(floors[-1].get("sub", "")) == "Everything on foot" else "One deck, a street to every dock"}

## The plan of the station you're docked at (station_deck.gd chart()).
func _chart(o: Dictionary, wi: int) -> Dictionary:
	var Deck = load("res://src/stations/station_deck.gd")
	var FS = load("res://src/factions/faction_style.gd")
	var si: int = g.db.system_of(wi)
	var style: String = str(o.get("region", FS.station_key(g, si)))
	var rs: Dictionary = FS.station(style)
	var closed: Array = (rs.get("closed", []) as Array).duplicate()
	if g.universe.lawful(si):
		closed.append("hidden")
	var ex = g.get("exchange")
	var cls: String = str(o.get("dock_cls", ""))
	var dock: int = Deck.dock_of(cls if cls != "" or ex == null else ex.my_class())
	var Tube = load("res://src/stations/tube_deck.gd")
	var tube: String = Tube.plan_of(g, wi)
	if tube != "":
		return Tube.tube_chart(tube, dock, closed)
	return Deck.chart(Deck.shape_of(g, style, wi), dock, closed, str(rs.get("kit", "")),
		not load("res://src/stations/oruun_quarter.gd").floor_for(g, wi, bool(o.get("home", false))).is_empty(), str(g.db.systems[si].key))

## A station's one deck: from its plan alone, or with what stands on it when
## you're up there (n).
func _station_deck(d: Dictionary, n) -> Dictionary:
	var gr = d.grid
	var rect := Rect2(Vector2.ZERO, Vector2(gr.w, gr.h) * T)
	var r := Raster.new(rect, CITY_PX)      # fine enough to walk between the stalls
	if d.has("hull"):                # areas on a tube: the hull round them and the line
		for y in range(d.hull.size()):
			var row := str(d.hull[y])
			var x0 := row.length() - row.strip_edges(true, false).length()
			r.fill(Rect2(x0 * T, y * T, (row.length() - x0) * T, T), 8)
		for q: Vector2 in d.get("line", []):
			r.fill(Rect2((q - Vector2(1.6, 1.6)) * T, Vector2(3.2, 3.2) * T), 9)
	_paint_grid(r, gr, Vector2.ZERO)
	for b: Rect2 in (n.solids if n != null else d.blocks):
		r.fill(b if n != null else Rect2(b.position * T, b.size * T), 3)
	var rooms: Array = []
	for z in range(Items.ZONES.size()):
		var zd: Dictionary = Items.ZONES[z]
		if d.shops.has(str(zd.id)) and (n == null or n.zone_open(z)):
			var s: Array = d.shops[str(zd.id)]
			rooms.append(_shop_room(zd, Rect2(Vector2(s[1], s[2]) * T, (Vector2(s[3], s[4]) if s.size() > 3 else Vector2(SHOP_W, SHOP_D)) * T)))
	for rm in d.rooms:
		rooms.append({"r": Rect2((rm.r as Rect2).position * T, (rm.r as Rect2).size * T), "name": rm.name, "sub": rm.sub, "col": Color("#e1cf82")})
	var pois: Array = []
	for poi in d.pois:
		var q: Dictionary = poi.duplicate()
		q.p = (poi.p as Vector2) * T
		if n != null and str(q.get("to", "")) == "hangar":      # the way to your ship ends at its lift, not in the cargo bay beside it
			var fronts: Array = n.lifts.filter(func(l): return int(l.to) == -1).map(func(l): return n.lift_front(l))
			fronts.sort_custom(func(u, v): return (u as Vector2).distance_to(q.p) < (v as Vector2).distance_to(q.p))
			if not fronts.is_empty():
				q.p = fronts[0]
		pois.append(q)
	var lines: Array = []
	if n != null and not d.has("line"):
		for i in range(n.trams.size()):
			var dock: String = str(n.DOCK_NAMES[int(n.trams[i].dock)]).capitalize()
			var ends: Array = n.stops.filter(func(s): return int(s.line) == i)
			ends.sort_custom(func(u, v): return int(u.end) < int(v.end))
			lines.append({"kind": "tram", "pts": n.trams[i].pts, "stops": [{"p": ends[0].p, "name": "Tower hall"}, {"p": ends[1].p, "name": dock}]})
			pois.append({"p": ends[0].p, "kind": "tram", "name": "Tram to the " + dock.to_lower(), "sub": "Leaves from the tower hall"})
			pois.append({"p": ends[1].p, "kind": "tram", "name": dock + " tram", "sub": "To the tower hall"})
	if n != null:
		pois.append_array(_play(n))
	var areas: Array = []
	for a in d.get("areas", []):
		areas.append({"r": Rect2((a.r as Rect2).position * T, (a.r as Rect2).size * T), "name": a.name, "stop": (a.stop as Vector2) * T})
	return {"id": "deck", "name": "MAIN DECK", "label": "Main deck", "short": "Deck", "sub": str(d.get("sub", "Shops · trams · docks")) if areas.is_empty() else load("res://src/stations/tube_deck.gd").COUNT[areas.size()] + " areas · take the tube", "areas": areas, "lines": lines, "stairs": _grid_stairs(gr, Vector2.ZERO), "line": _scaled(d.get("line", PackedVector2Array())),
		"rect": rect, "cell": r.cell, "tex": r.texture(), "img": r.img, "rooms": rooms, "pois": pois}

## The flights of stairs of a deck grid, two rows deep: [{r, up}].
func _grid_stairs(gr, o: Vector2) -> Array:
	var out: Array = []
	for y in range(gr.h - 1):
		var x := 0
		while x < gr.w:
			var x0 := x
			while x < gr.w and gr.at(x, y) == gr.STAIR and gr.at(x, y + 1) == gr.STAIR and (gr.at(x, y - 1) != gr.STAIR or gr.za[y * gr.w + x] < gr.zb[(y - 1) * gr.w + x] - 0.1):
				x += 1
			if x > x0:
				out.append({"r": Rect2(Vector2(x0, y) * T + o, Vector2(x - x0, 2) * T), "up": Vector2.UP})
			x += 1
	return out

## A deck's tiles (deck_grid.gd): floor, raised floor and stairs.
func _paint_grid(r: Raster, gr, o: Vector2):
	for y in range(gr.h):
		for x in range(gr.w):
			var k: int = gr.at(x, y)
			if k != gr.VOID and not gr.slant.has(Vector2i(x, y)):
				r.fill(Rect2(Vector2(x, y) * T + o, Vector2(T, T)), 4 if k == gr.STAIR else (2 if gr.height(Vector2(x + 0.5, y + 0.5)) > 0.0 else 1))

func _shop_room(zd: Dictionary, sr: Rect2) -> Dictionary:
	var dock = g.get("exchange")
	var nm: String = dock.zone_name(str(zd.id)) if dock != null and dock.has_method("zone_name") else str(zd.name).capitalize()
	return {"r": sr, "name": nm, "sub": str(zd.sub), "col": SECTOR_COL[int(zd.sector) % SECTOR_COL.size()], "id": str(zd.id),
		"icon": SHOP_ICON.get(str(zd.id), "coin"), "group": SECTOR_NAME[int(zd.sector) % SECTOR_NAME.size()],
		"entry": Vector2(sr.get_center().x, (sr.end.y - 0.8 * T) if zd.row == "n" else (sr.position.y + 0.8 * T))}

## The exchange's floors from its layout constants (exchange.gd). With the
## live scene its blockers are drawn too; without it, walls and railings.
func _exchange_floors(n, wi: int, only := []) -> Array:
	var Ex = load("res://src/stations/exchange.gd")   # load, not preload: start-up stays light
	var out: Array = []
	var FL: Array = only if not only.is_empty() else (n.FLOORS if n != null else Ex.floors_at(g, wi))
	for f in range(FL.size()):
		var fd: Dictionary = FL[f]
		var o: float = float(f) * Ex.FSPAN * T
		var w := int(fd.w)
		var rect := Rect2(0, o, w * T, Ex.H * T)
		var r := Raster.new(rect)
		r.fill(rect, 1)
		r.fill(Rect2(0, o, w * T, Ex.DECK_D * T), 2)
		var sol: Array = []
		if n != null:
			for s in n.solids:
				if (s as Rect2).intersects(rect):
					sol.append(s)
		else:
			for x in range(w):
				var stair := false
				for sx in fd.stairs:
					if x == int(sx) or x == int(sx) + 1:
						stair = true
				if not stair:
					sol.append(Rect2(x * T, o + Ex.DECK_D * T - 4.0, T, 10.0))
		for s in sol:
			r.fill(s, 3)
		for sx in fd.stairs:
			r.fill(Rect2(float(sx) * T, o + Ex.DECK_D * T, 2.0 * T, 2.0 * T), 4)
		var rooms: Array = []
		for z in range(Items.ZONES.size()):
			var zd: Dictionary = Items.ZONES[z]
			if str(zd.floor) != str(fd.id) or (n != null and n.has_method("zone_open") and not n.zone_open(z)):
				continue
			var r0: int = Ex.ROW_N if zd.row == "n" else Ex.ROW_S
			var sr := Rect2(float(zd.col) * T, o + r0 * T, Ex.SHOP_W * T, Ex.SHOP_D * T)
			rooms.append(_shop_room(zd, sr))
		if str(fd.id) == "quarter":
			var Q = load("res://src/stations/oruun_quarter.gd")
			var here: Dictionary = Q.PLACES if n == null or n.get("quarter") == null else n.quarter.places
			for k in here:
				var pl: Dictionary = here[k]
				rooms.append({"r": Rect2(float(pl.r[0]) * T, o + float(pl.r[1]) * T, float(pl.r[2]) * T, float(pl.r[3]) * T), "name": str(pl.name), "sub": str(pl.sub), "col": Q.LILAC, "id": k,
					"entry": Vector2(float(pl.entry[0]) * T, o + float(pl.entry[1]) * T)})
		var pois: Array = []
		var dests: Array = []
		if f == 0:
			dests.append(-1)
		for k in range(FL.size()):
			if k != f:
				dests.append(k)
		# one lift a floor (v0.87) that stops everywhere: "tos" lists them
		var tos: Array = []
		for to in dests:
			tos.append("hangar" if int(to) == -1 else str(FL[int(to)].id))
		var lp := Vector2(Ex.LIFT_X * T, o + Ex.LIFT_ROW * T)
		pois.append({"p": lp + Vector2(0, T), "kind": "lift", "to": tos[0], "tos": tos, "tag": "LIFT",
			"name": "Lift (hangar + all floors)" if f == 0 else "Lift (all floors)"})
		for sx in fd.stairs:
			pois.append({"p": Vector2((float(sx) + 1.0) * T, o + (Ex.DECK_D + 1.0) * T), "kind": "stairs", "name": "Stairs to the mezzanine", "minor": true})
		for bx in fd.get("bays", []):
			pois.append({"p": Vector2((float(bx) + 3.0) * T, o + (Ex.DECK_D + 1.0) * T), "kind": "service", "name": "Service bay", "minor": true})
		if n != null:
			pois.append_array(_play(n, rect))
		var fname: String = str(n.floor_name(f)) if n != null and n.has_method("floor_name") else str(fd.name)   # task 5.7: regional floor names
		out.append({"id": str(fd.id), "name": "L%d %s" % [int(fd.lv), fname], "label": "L%d %s" % [int(fd.lv), fname.capitalize()], "short": "L%d" % int(fd.lv), "sub": str(fd.sub),
			"rect": rect, "cell": r.cell, "tex": r.texture(), "img": r.img, "rooms": rooms, "pois": pois,
			"stairs": (fd.stairs as Array).map(func(sx): return {"r": Rect2(float(sx) * T, o + Ex.DECK_D * T, 2.0 * T, 2.0 * T), "up": Vector2.UP})})
	return out

## What there is to play: old machines, pool tables (arcade/spots.gd) and, on a
## station, the Broadside tables (card_corners.gd). Only once you are there.
func _play(n, within := Rect2()) -> Array:
	var out: Array = []
	if n.get("games") != null:
		out.append_array(n.games.on_map(within))
	if n.get("corners") != null:
		for q in n.corners.groups:
			out.append({"p": q.at + Vector2(0, 14), "kind": "game", "name": "Broadside table", "sub": "Play a match against either of them"})
	for poi in out:
		poi.group = "Games"
	if n.get("shelter") != null:
		out.append_array(n.shelter.on_map(within))
	return out

## One floor of a deck_room.gd scene, from its tile grid.
func _deck_floor(n, f: int) -> Dictionary:
	var fd: Dictionary = n.FLOORS[f]
	var gr = fd.grid
	var used := Rect2i()
	for y in range(gr.h):
		for x in range(gr.w):
			if gr.at(x, y) != gr.VOID:
				used = Rect2i(x, y, 1, 1) if used.size == Vector2i.ZERO else used.merge(Rect2i(x, y, 1, 1))
	used = used.grow(1)
	var o := Vector2(0, n.oy(f))
	var rect := Rect2(Vector2(used.position) * T + o, Vector2(used.size) * T)
	var r := Raster.new(rect)
	_paint_grid(r, gr, o)
	for s in n.solids:
		if (s as Rect2).intersects(rect):
			r.fill(s, 3)
	var rooms: Array = []
	for z in range(Items.ZONES.size()):
		if n.zone_open(z) and n.zone_floor(z) == f:
			var sr: Rect2 = n.shop_rect(z)
			var zd: Dictionary = Items.ZONES[z]
			var sg: Array = n.shop_sign(z)
			rooms.append({"r": sr, "name": str(sg[0]).capitalize(), "sub": str(sg[1]), "col": SECTOR_COL[int(zd.sector) % SECTOR_COL.size()], "icon": SHOP_ICON.get(str(zd.id), "coin"), "group": SECTOR_NAME[int(zd.sector) % SECTOR_NAME.size()], "id": str(zd.id),
				"entry": Vector2(sr.get_center().x, (sr.end.y - 0.8 * T) if zd.row == "n" else (sr.position.y + 0.8 * T))})
	var pois: Array = []
	for l in n.deck.lifts:
		if int(l.fl) == f:
			pois.append({"p": n.at(f, float(l.x), float(l.y)) + Vector2(0, T), "kind": "lift", "to": "" if int(l.to) < 0 else str(n.FLOORS[int(l.to)].id), "tag": "LIFT", "name": str(l.label).capitalize()})
	pois.append_array(n.map_pois(f))
	pois.append_array(_play(n, rect))
	return {"id": str(fd.id), "name": "L%d %s" % [int(fd.lv), str(fd.name)], "label": "L%d %s" % [int(fd.lv), str(fd.name).capitalize()], "short": "L%d" % int(fd.lv), "sub": str(fd.sub),
		"rect": rect, "cell": r.cell, "tex": r.texture(), "img": r.img, "rooms": rooms, "pois": pois, "stairs": _grid_stairs(gr, o)}

## A hangar deck and the walkable interior of your ship on it (or just the
## ship, walked in open space or at your base).
func _hangar(n: Node, ship_only: bool) -> Dictionary:
	var ship = n.get("ship")
	var rect := Rect2(0, 0, float(n.W) * T, float(n.H) * T)
	var r: Raster
	var rooms: Array = []
	var pois: Array = []
	var srect := Rect2()
	if ship != null:
		var deck := int(ship.deck)
		srect = Rect2(ship.o, Vector2(float(ship.cols) * T, float(deck + 2) * T))
	if ship_only and srect.size != Vector2.ZERO:
		rect = srect.grow(2.0 * T)
	var south = n.south if not ship_only else null      # past the walkway (deck_south.gd)
	r = Raster.new(rect if south == null else Rect2(0, 0, rect.size.x, n.end_y()))
	if not ship_only:
		r.fill(rect, 1)
		if south != null:
			for q in south.tiles:
				r.fill(Rect2(Vector2(q.x, n.H + q.y) * T, Vector2(T, T)), 1)
			rect = Rect2(0, 0, rect.size.x, n.end_y())
			rooms.append({"r": Rect2(0, n.H * T, rect.size.x, south.deep * T), "name": south.NAMES[south.style], "sub": "", "col": Color("#e1cf82"), "minor": true})
		for b in n.get("bays"):
			var br := Rect2(float(b.x0) * T, 0, float(b.w) * T, float(n.BAY_D) * T)
			r.fill(br.grow(-T), 5)
			var bi := (n.bays as Array).find(b)
			rooms.append({"r": br, "name": ("Your bay" if bi == int(n.bay) else "Bay %d" % (bi + 1)), "sub": str(b.get("cls", "")) + " pad",
				"col": Color("#8fe07a") if bi == int(n.bay) else Color("#e1cf82"), "minor": bi != int(n.bay)})
		for s in n.solids:
			if south == null or not south.outer.has(s):
				r.fill(s, 3)
		for l in n.lifts:
			pois.append({"p": l.front(), "kind": "lift", "to": "lobby", "name": "Lift to the concourse", "tag": "L1"})
		pois.append_array(_play(n))
	if ship != null:
		# the ship's walkable deck rows, its ramp, and its rooms by kind
		var rows: Array = ship.rows
		var run_kind := ""
		var run0 := 0
		for ri in range(rows.size() + 1):
			var kind: String = str(rows[ri][2]) if ri < rows.size() else ""
			if ri < rows.size():
				var sp: Array = rows[ri]
				r.fill(Rect2(ship.tile(float(sp[0]), float(ri)), Vector2(float(int(sp[1]) - int(sp[0]) + 1) * T, T)), 2)
			if kind != run_kind:
				if run_kind != "" and SHIP_ROOM.has(run_kind) and not (run_kind == "nose" and kind == "bridge"):
					var a: Vector2 = ship.tile(0.0, float(run0))
					var b: Vector2 = ship.tile(float(ship.cols), float(ri))
					rooms.append({"r": Rect2(a, b - a), "name": SHIP_ROOM[run_kind], "sub": "", "col": Color("#56d8ff")})
				if not (run_kind == "nose" and kind == "bridge"):
					run0 = ri
				run_kind = kind
		if not ship_only or n.get("aboard") != true:
			r.fill(Rect2(ship.tile(float(ship.ramp_c0), float(ship.deck)), Vector2(float(ship.ramp_c1 - ship.ramp_c0 + 1) * T, 2.0 * T)), 4)
			pois.append({"p": ship.ramp_foot(), "kind": "exit", "name": "Ramp"})
		for s in ship.solids:
			r.fill(s, 3)
		if ship.drawn.has("gap"):    # (open space between her prongs)
			r.fill(Rect2(ship.tile(ship.drawn.gap[0], 0.0), Vector2(float(ship.drawn.gap[2]) - float(ship.drawn.gap[0]), ship.drawn.gap[1]) * T).grow(-4.0), 0)
		pois.append({"p": ship.seat_p, "kind": "seat", "name": "Pilot seat"})
		if ship.has_bench:
			pois.append({"p": ship.bench_p, "kind": "bench", "name": "Crafting bench"})
		if ship.get("carrier") == true and ship.deck_p != Vector2.ZERO:
			pois.append({"p": ship.deck_p, "kind": "service", "name": "Flight deck console"})
	if ship_only:
		return {"id": "ship", "name": "DECK", "label": "Deck", "short": "Deck", "sub": "", "rect": rect, "cell": r.cell, "tex": r.texture(), "img": r.img,
			"rooms": rooms, "pois": pois}
	return {"id": "hangar", "name": "HANGAR", "label": "Hangar", "short": "Hangar", "sub": "Your ship, the bays and the lift up", "rect": rect, "cell": r.cell,
		"tex": r.texture(), "img": r.img, "rooms": rooms, "pois": pois}

func _sales_hall(n: Node) -> Dictionary:
	var rect := Rect2(0, 0, float(n.W) * T, float(n.H) * T)
	var r := Raster.new(rect)
	r.fill(rect, 1)
	r.fill(Rect2(0, 0, rect.size.x, float(n.DECK_D) * T), 2)
	for s in n.solids:
		r.fill(s, 3)
	for o in n.get("ovals"):
		var c: Vector2 = o[0]
		r.fill_oval(c, float(o[1]), float(o[2]), 3)
	for st in n.STAIRS:
		r.fill(Rect2(float(st[0]) * T, float(n.DECK_D) * T - T, float(st[1]) * T, 2.0 * T), 4)
	var rooms: Array = n.map_rooms()
	var pois: Array = [
		{"p": n.LIFT_P * T, "kind": "lift", "to": "", "name": "Lift to the concourse"},
		{"p": n.DESK_P * T, "kind": "desk", "name": "Sales desk"},
		{"p": n.CAP_P * T, "kind": "ship", "name": "Capital ships"}]
	for k in range(n.STAGE_LIFTS.size()):
		pois.append({"p": (n.STAGE_LIFTS[k] as Vector2) * T, "kind": "lift", "to": "", "name": "Floor lift"})
	return {"id": "hall", "name": "SALES HALL", "label": "Sales hall", "short": "Hall", "sub": "",
		"stairs": (n.STAIRS as Array).map(func(st): return {"r": Rect2(float(st[0]) * T, float(n.DECK_D) * T - T, float(st[1]) * T, 2.0 * T), "up": Vector2.UP}), "rect": rect, "cell": r.cell, "tex": r.texture(), "img": r.img,
		"rooms": rooms, "pois": pois}

func _home(n: Node) -> Dictionary:
	var tiles: Dictionary = n.tiles
	var rect := Rect2()
	var first := true
	for q in tiles:
		var rr := Rect2(Vector2(q) * T, Vector2(T, T))
		rect = rr if first else rect.merge(rr)
		first = false
	rect = rect.grow(T)
	var r := Raster.new(rect)
	for q in tiles:
		r.fill(Rect2(Vector2(q) * T, Vector2(T, T)), 1)
	for s in n.solids:
		r.fill(s, 3)
	var rooms: Array = []
	for rm in n.rooms:
		if str(rm.key) == "corridor":
			continue
		var ri: Rect2i = rm.rect
		rooms.append({"r": Rect2(Vector2(ri.position) * T, Vector2(ri.size) * T), "name": str(rm.name), "sub": "", "col": Color("#56d8ff")})
	var pois: Array = []
	for s in n.get("stations"):
		var kind := "lift" if str(s.kind) == "lift" else "service"
		pois.append({"p": s.p, "kind": kind, "name": str(s.label), "minor": kind != "lift"})
	return {"id": "base", "name": "BASE", "label": "Base", "short": "Base", "sub": "", "rect": rect, "cell": r.cell, "tex": r.texture(), "img": r.img,
		"rooms": rooms, "pois": pois}

## Derelicts and boarded ships: the generated tile map and its rooms.
func _tiles_floor(n: Node) -> Dictionary:
	var rect := Rect2(-T, -T, float(int(n.mw) + 2) * T, float(int(n.mh) + 2) * T)
	var r := Raster.new(rect)
	for q in n.tiles:
		r.fill(Rect2(Vector2(q) * T, Vector2(T, T)), 1)
	for s in n.solids:
		r.fill(s, 3)
	for s in n.get("covers"):
		r.fill(s, 3)
	var rooms: Array = []
	var ship: bool = n.get("ship_mode") == true
	for i in range((n.rooms as Array).size()):
		var ri: Rect2i = n.rooms[i]
		var nm := ""
		if n.get("raised") == true:
			nm = str(n.plan.rooms[i].kind)        # a war base: its places have names
		elif i == int(n.start_room):
			nm = "Airlock"
		elif ship and (n.get("hold_rooms") as Array).has(i):
			nm = "Hold"
		elif ship and i == int(n.goal_room):
			nm = "Bridge"
		rooms.append({"r": Rect2(Vector2(ri.position) * T, Vector2(ri.size) * T), "name": nm, "sub": "", "col": Color("#56d8ff"), "minor": nm == ""})
	var pois: Array = [{"p": n.exit_p, "kind": "exit", "name": "Way out" if n.get("raised") == true else "Airlock (leave)"}]
	var ob: Dictionary = n.get("objective") if n.get("objective") is Dictionary else {}
	if ob.has("p") and str(ob.get("kind", "none")) != "none":
		pois.append({"p": ob.p, "kind": "objective", "name": "Objective", "live": true})
	_boxes(n, pois)
	return {"id": "site", "name": "DECK", "label": "Deck", "short": "Deck", "sub": "", "rect": rect, "cell": r.cell, "tex": r.texture(), "img": r.img,
		"rooms": rooms, "pois": pois}

## The gear you died with, while it waits here.
func _boxes(n: Node, pois: Array):
	for d in n.drops:
		if str(d.kind) == "box" and not (d.items as Array).is_empty():
			pois.append({"p": d.p, "kind": "box", "name": "Your gear", "live": true})

## Planet sites (capital cities, landing zones, outposts, camps): terraces
## shaded by height, paths, pads and plazas, every shop and kiosk.
func _surface(n: Node) -> Dictionary:
	var m: Dictionary = n.map
	var W := int(m.w)
	var H := int(m.h)
	var lv: PackedByteArray = m.lv
	var surf: PackedByteArray = m.surf
	var block: PackedByteArray = m.block
	# crop to the ground you can walk (the ridge and edges are scenery)
	var lo := Vector2i(W, H)
	var hi := Vector2i(-1, -1)
	for y in range(H):
		for x in range(W):
			if block[y * W + x] == 0:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	var rect := Rect2(0, 0, W * T, H * T)
	if hi.x >= lo.x:
		rect = Rect2(Vector2(lo - Vector2i(1, 1)) * T, Vector2(hi - lo + Vector2i(3, 3)) * T).intersection(rect)
	# a whole capital: its outline, the river or sea round it, the districts
	var whole := bool(m.get("whole", false))
	if whole and m.has("rim") and not (m.rim as Array).is_empty():
		var b := Rect2i(m.rim[0], Vector2i.ONE)
		for t: Vector2i in m.rim:
			b = b.expand(t)
		for a in m.areas:
			b = b.merge(a.r)
		rect = Rect2(Vector2(b.position) * T, Vector2(b.size) * T).grow(5.0 * T).intersection(Rect2(0, 0, W * T, H * T))
	var r := Raster.new(rect, CITY_PX if whole else MAX_PX)
	if whole:
		r.water = CityAir.LIQ.get(int(m.get("liquid", 0)), C_WATER).darkened(0.35)
	var edge := 3
	for y in range(H):
		for x in range(W):
			var i := y * W + x
			var code := 1
			if whole and int(surf[i]) == CityForm.SURF_RIVER:
				code = 7 if block[i] != 0 else 6       # a bridge still reads as a way over
			elif whole and int(surf[i]) == CityForm.SURF_WILD:
				code = 0
			elif block[i] != 0:
				code = 0 if (x < edge or x >= W - edge or y >= H - edge or y < 7) else 3
			else:
				match int(surf[i]):
					1: code = 4
					2: code = 5
					3: code = 6
			r.fill_tile(x, y, code, int(lv[i]))
	for s in n.solids:
		r.fill(s, 3)
	var rooms: Array = []
	var pois: Array = []
	if whole:
		for a in m.areas:
			var ar := Rect2(a.r)
			rooms.append({"r": Rect2(ar.position * T, ar.size * T), "name": str(CityForm.city().name_of(m, a.d)).capitalize(), "sub": "District", "col": DISTRICT_COL[a.d],
				"entry": n._free_spot(ar.get_center() * T)})
	for pd in m.pads:
		var pr: Rect2i = pd.r
		var mine: bool = n.get("ship_pad") is Dictionary and not (n.ship_pad as Dictionary).is_empty() and int(n.ship_pad.get("n", -1)) == int(pd.n)
		rooms.append({"r": Rect2(Vector2(pr.position) * T, Vector2(pr.size) * T), "name": "Pad %d" % int(pd.n) + (" (yours)" if mine else ""),
			"sub": "Large pad" if pd.get("big", false) else "", "col": Color("#8fe07a") if mine else Color("#e1cf82"), "minor": not mine})
	if n.get("ramp_p") is Vector2 and n.ramp_p != Vector2.ZERO:
		pois.append({"p": n.ramp_p, "kind": "ship", "name": "Your ship"})
	if n.get("dealer") != null and n.dealer.on():
		pois.append({"p": n.dealer.p, "kind": "service", "name": n.dealer.who(), "sub": "Buys drugs, a few at a time"})
	pois.append_array(_play(n))
	var lines: Array = []
	if (m.get("stops", {}) as Dictionary).size() > 1:      # the mag-train: one line, a pin for each stop
		var halts: Array = []
		for d in m.stops:
			halts.append({"p": m.stops[d], "name": str(CityForm.city().name_of(m, d)), "d": str(d)})
			pois.append({"p": m.stops[d], "kind": "train", "name": "%s stop" % halts[-1].name, "sub": "Mag-train"})
		halts.sort_custom(func(a, b): return a.p.x < b.p.x)
		var ty := float(m.get("train_y", n.TRAIN_Y))
		lines.append({"kind": "train", "pts": PackedVector2Array([Vector2(halts[0].p.x, ty), Vector2(halts[-1].p.x, ty)]), "stops": halts})
	for k in n.get("kiosks"):
		if str(k.kind) == "sf_train" and not lines.is_empty():
			continue
		var lab := str(k.get("label", "Kiosk"))
		var parts := lab.split(" · ", true, 1)
		var poi := {"p": k.p, "kind": "shop" if str(k.kind) in ["sf_shop", "sf_showroom"] else "kiosk", "name": parts[0],
			"sub": parts[1] if parts.size() > 1 else ""}
		if k.has("zone"):              # a shop: the sign and colour it has on every map
			var zd: Dictionary = Items.ZONES[Items.zone_index(str(k.zone))]
			poi.merge({"icon": SHOP_ICON.get(str(k.zone), "coin"), "col": SECTOR_COL[int(zd.sector) % SECTOR_COL.size()], "group": SECTOR_NAME[int(zd.sector) % SECTOR_NAME.size()]})
		elif str(k.kind) == "sf_train":
			poi.merge({"icon": "exchange", "col": POI_COL.lift, "group": "Getting around"})
		elif str(k.kind) == "sf_hall":
			poi.merge({"icon": "ship", "col": SECTOR_COL[4], "group": SECTOR_NAME[4]})
		else:
			poi["icon"] = _named(KIOSK_ICON, parts[0], "cell")
		pois.append(poi)
	var ob: Dictionary = n.get("objective") if n.get("objective") is Dictionary else {}
	if ob.has("p") and str(ob.get("kind", "none")) != "none" and not ob.get("done", false):
		pois.append({"p": ob.p, "kind": "objective", "name": "Contract objective", "live": true})
	_boxes(n, pois)
	return {"id": "site", "name": "SITE", "label": "Site", "short": "Site", "sub": "", "ground": m, "solids": n.solids, "lines": lines, "stairs": Ground.stairs(m), "rect": rect, "cell": r.cell, "tex": r.texture(), "img": r.img,
		"rooms": rooms, "pois": pois}

# ------------------------------------------------------------------- fog

## Derelicts: uncover the plan round you as you walk (line of sight is
## generous: a radius, rooms you stand in are uncovered whole).
func _reveal(info: Dictionary):
	var f: Dictionary = info.floors[int(info.fl)]
	var img: Image = f.img
	var w := img.get_width()
	var h := img.get_height()
	var key := str(info.venue)
	if not _fog.has(key):
		var b := PackedByteArray()
		b.resize(w * h)
		_fog[key] = b
		_fog_at.erase(key)
		_fog_img.erase(key)
	if _fog_at.get(key) == info.player and _fog_img.has(key) and is_same(_fog_pic[key][2], img):
		# asked for several times a frame, and you have not moved
		f.tex_dark = _fog_img[key + "~"]
		f.tex_fog = _fog_img[key]
		info.seen = _fog[key]
		return
	_fog_at[key] = info.player
	var seen: PackedByteArray = _fog[key]
	var fresh := PackedInt32Array()       # what you uncover now
	var cell: float = f.cell
	var pc: Vector2 = (Vector2(info.player) - (f.rect as Rect2).position) / cell
	var rad := FOG_R * T / cell
	var x0 := maxi(0, int(pc.x - rad))
	var x1 := mini(w - 1, int(pc.x + rad))
	var y0 := maxi(0, int(pc.y - rad))
	var y1 := mini(h - 1, int(pc.y + rad))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var i := y * w + x
			if seen[i] == 0 and Vector2(x, y).distance_to(pc) <= rad:
				seen[i] = 1
				fresh.append(i)
	for rm in f.rooms:
		var rr: Rect2 = rm.r
		if rr.grow(T * 0.5).has_point(info.player):
			var a := ((rr.position - (f.rect as Rect2).position) / cell).floor()
			var e := ((rr.end - (f.rect as Rect2).position) / cell).ceil()
			for y in range(maxi(0, int(a.y) - 1), mini(h, int(e.y) + 1)):
				for x in range(maxi(0, int(a.x) - 1), mini(w, int(e.x) + 1)):
					if seen[y * w + x] == 0:
						seen[y * w + x] = 1
						fresh.append(y * w + x)
	if not _fog_img.has(key) or not is_same(_fog_pic[key][2], img):
		var out := img.duplicate() as Image
		# the dark over the picture: soft at the edge of what you have seen
		var dark := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			for x in range(w):
				var on := seen[y * w + x] != 0
				if not on:
					out.set_pixel(x, y, Color(0, 0, 0, 0))
				dark.set_pixel(x, y, Color(DARK, 0.0 if on else 1.0))
		_fog_pic[key] = [out, dark, img]
		_fog_img[key] = ImageTexture.create_from_image(out)
		_fog_img[key + "~"] = ImageTexture.create_from_image(dark)
	elif not fresh.is_empty():
		# only the new pixels are painted; the pictures are kept
		var pic: Array = _fog_pic[key]
		for i in fresh:
			var at := Vector2i(i % w, i / w)
			pic[0].set_pixelv(at, img.get_pixelv(at))
			pic[1].set_pixelv(at, Color(DARK, 0.0))
		(_fog_img[key] as ImageTexture).update(pic[0])
		(_fog_img[key + "~"] as ImageTexture).update(pic[1])
	_fog[key] = seen
	f.tex_dark = _fog_img[key + "~"]
	f.tex_fog = _fog_img[key]
	info.seen = seen

## Is a point on a fogged floor uncovered yet?
func seen_at(info: Dictionary, f: Dictionary, p: Vector2) -> bool:
	if not info.get("fog", false) or not info.has("seen"):
		return true
	var img: Image = f.img
	var q := ((p - (f.rect as Rect2).position) / float(f.cell)).floor()
	if q.x < 0 or q.y < 0 or q.x >= img.get_width() or q.y >= img.get_height():
		return false
	return (info.seen as PackedByteArray)[int(q.y) * img.get_width() + int(q.x)] != 0

# ----------------------------------------------------------------- routes

## Pin a route: to a room (its entrance), a point of interest or a spot.
func set_dest(info: Dictionary, floor_i: int, p: Vector2, name: String):
	if info.is_empty() or floor_i >= (info.floors as Array).size():      # you have left the place the list was of
		return
	dest = {"venue": str(info.venue), "floor": str(info.floors[floor_i].id), "p": p, "name": name}
	if g.get("audio") != null and not g.smoke:
		g.audio.play("tick", Vector2.ZERO, -4.0)

func clear_dest():
	dest = {}
	_way = {}
	_after = {}
	Path.forget()

## The route for this map: {p (where to walk on your floor), name, text,
## how (what to take, "" when you just walk), dist (metres on foot, or -1 when
## there is no way), stairs (flights on the way), floor (index of the end)}; {}
## when there is none or it belongs to somewhere else.
func guide(info: Dictionary) -> Dictionary:
	if dest.is_empty() or info.is_empty() or str(dest.venue) != str(info.venue):
		return {}
	var di := floor_index(info, str(dest.floor))
	if di < 0:
		return {}
	var here := int(info.fl)
	var me: Vector2 = info.player
	var on := _aboard(info)
	if not on.is_empty():
		return {"p": on.p, "name": str(dest.name), "dist": 0.0, "stairs": 0, "floor": di, "how": "Get off at " + str(on.name), "aboard": true,
			"text": "%s  ·  Get off at %s" % [str(dest.name), str(on.name)]}
	if di == here:
		var d := me.distance_to(dest.p)
		if d < ARRIVE:
			var nm := str(dest.name)
			clear_dest()
			g.notify("Arrived: " + nm, Color("#8fe07a"))
			return {}
		# another area of a station with a tube: to the platform first
		var from := _area_at(info.floors[di], me)
		var to := _area_at(info.floors[di], dest.p)
		if not from.is_empty() and not to.is_empty() and from.name != to.name:
			return _told(info, from.stop, di, "Take the tube to %s" % str(to.name))
		var r := _ride(info.floors[di], me, dest.p)
		if not r.is_empty():
			return _told(info, r.a.p, di, "Take the %s to %s" % ["mag-train" if r.line.kind == "train" else "tram", str(r.b.name)])
		return _told(info, dest.p, di, "")
	var hop := _first_hop(info, here, di)
	var fd: Dictionary = info.floors[di]
	if hop.is_empty():
		return {"p": me, "name": str(dest.name), "dist": -1.0, "floor": di, "text": "%s  ·  %s" % [str(dest.name), str(fd.label)]}
	var how := "Head for the " + str(hop.name).to_lower()
	if str(hop.kind) == "lift":
		var via: Dictionary = info.floors[floor_index(info, str(hop.to))]
		how = "Take the lift to " + str(fd.label if hop.to == fd.id else via.label)
	# a lift at the far end of a tram line
	var r := _ride(info.floors[here], me, hop.p)
	if not r.is_empty():
		how = "Take the tram to " + str(r.b.name)
	var out := _told(info, hop.p if r.is_empty() else r.a.p, di, how)
	out.hop = hop
	return out

## One leg of a route in words and numbers: to p on your floor, then what to take.
func _told(info: Dictionary, p: Vector2, di: int, how: String) -> Dictionary:
	var pts := way(info, {"p": p})
	var m := Path.length(pts) * WU_M
	if _climb.get("pts") != _way.get("pts") or info.get("fog", false):
		_climb = {"pts": _way.get("pts"), "n": 0 if info.get("fog", false) else Path.stairs(info.floors[int(info.fl)], pts).size()}
	var n := int(_climb.n)
	var walk := "%d m" % int(round(m))
	if n > 0:
		walk += ", %s" % ("one flight of stairs" if n == 1 else "%d flights of stairs" % n)
	return {"p": p, "name": str(dest.name), "dist": m, "stairs": n, "floor": di, "how": how, "walk": walk, "text": "%s  ·  %s" % [str(dest.name), how if how != "" else walk]}

var _climb := {}

## The tram or train worth taking from p to q on floor f: {line, a, b} (the
## stops to get on and off at), or {} when you may as well walk. Judged as the
## crow flies, so following either choice never changes it on the way.
func _ride(f: Dictionary, p: Vector2, q: Vector2) -> Dictionary:
	var best := {}
	var most := 0.0
	for line in f.get("lines", []):
		for a in line.stops:
			for b in line.stops:
				if is_same(a, b):
					continue
				var saves: float = p.distance_to(q) - p.distance_to(a.p) - q.distance_to(b.p) - RIDE[line.kind]
				if saves > most:
					most = saves
					best = {"line": line, "a": a, "b": b}
	return best

## The stop you are on your way to, while you ride: {p, name}, or {}.
func _aboard(info: Dictionary) -> Dictionary:
	var n := scene()
	var lines: Array = info.floors[int(info.fl)].get("lines", [])
	if lines.is_empty():
		return {}
	if str(info.kind) == "surface":
		if not (n.ride as Dictionary).is_empty():
			for s in lines[0].stops:
				if str(s.d) == str(n.ride.d):
					return s
	elif int(n.riding) >= 0:
		return lines[int(n.riding)].stops[int(n.ride_end)]
	return {}

func _scaled(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in line:
		out.append(q * T)
	return out

func _area_at(f: Dictionary, p: Vector2) -> Dictionary:
	for a in f.get("areas", []):
		if (a.r as Rect2).has_point(p):
			return a
	return {}

## The walk of a route on your floor: world points to where guide() sends
## you, round what stands in the way. Kept until you or the goal have moved.
func way(info: Dictionary, gd: Dictionary) -> PackedVector2Array:
	if gd.is_empty():
		return PackedVector2Array()
	var me: Vector2 = info.player
	if info.get("fog", false) or gd.get("aboard", false):
		return PackedVector2Array([me, gd.p])        # no path through rooms you haven't seen
	var f: Dictionary = info.floors[int(info.fl)]
	if _way.get("to") != gd.p or _way.get("f") != f.id or (_way.at as Vector2).distance_to(me) > T * 0.75:
		_way = {"to": gd.p, "f": f.id, "at": me, "pts": Path.way(f, me, gd.p)}
	var pts: PackedVector2Array = _way.pts.duplicate()
	pts[0] = me
	return pts

var _way := {}

## The rest of a route by tube: [the ride, the walk from that platform].
func ride_on(info: Dictionary) -> Array:
	var f: Dictionary = info.floors[int(info.fl)]
	if dest.is_empty():
		return []
	if not (f.get("lines", []) as Array).is_empty():
		return _ride_on(info, f)
	if str(dest.floor) != str(f.id):
		return []
	var a := _area_at(f, info.player)
	var b := _area_at(f, dest.p)
	var line: PackedVector2Array = f.get("line", PackedVector2Array())
	if a.is_empty() or b.is_empty() or a.name == b.name or line.size() < 3:
		return []
	var i := _nearest(line, a.stop)
	var j := _nearest(line, b.stop)
	var nn := line.size() - 1          # its last point is its first again
	var ahead := posmod(j - i, nn)
	var step := 1 if ahead <= nn / 2 else -1
	var ride := PackedVector2Array()
	var q := i
	while q != j:
		ride.append(line[q])
		q = posmod(q + step, nn)
	ride.append(line[j])
	if _after.get("to") != dest.p:
		_after = {"to": dest.p, "pts": Path.way(f, b.stop, dest.p)}
	return [ride, _after.pts]

## The same by tram or mag-train.
func _ride_on(info: Dictionary, f: Dictionary) -> Array:
	var end: Vector2 = dest.p
	if str(dest.floor) != str(f.id):
		var hop := _first_hop(info, int(info.fl), floor_index(info, str(dest.floor)))
		if hop.is_empty():
			return []
		end = hop.p
	var b := _aboard(info)
	var ride := PackedVector2Array([info.player])
	if b.is_empty():
		var r := _ride(f, info.player, end)
		if r.is_empty():
			return []
		b = r.b
		ride = PackedVector2Array([r.a.p])
		for q: Vector2 in [r.a.p, r.b.p]:      # out to the track, along it, and in again
			ride.append(Geometry2D.get_closest_point_to_segment(q, r.line.pts[0], r.line.pts[-1]))
	ride.append(b.p)
	if _after.get("to") != end or _after.get("from") != b.p:
		_after = {"to": end, "from": b.p, "pts": Path.way(f, b.p, end)}
	return [ride, _after.pts]

var _after := {}

func _nearest(line: PackedVector2Array, p: Vector2) -> int:
	var best := 0
	for i in range(line.size() - 1):
		if line[i].distance_squared_to(p) < line[best].distance_squared_to(p):
			best = i
	return best

# --------------------------------------------------------------- the picture

var photos := {}                # floor id -> MapPhoto of the scene you are in

## The picture of floor fi of the map (src/ui/map_photo.gd), or null when it is
## a floor you aren't on or nothing can be photographed (tests, no renderer).
func photo(info: Dictionary, fi: int):
	var n := scene()
	var k := kind_of(n)
	for id in photos.keys():
		if not photos[id].alive() or photos[id].n != n:
			photos[id].close()
			photos.erase(id)
	if fi != int(info.fl) or not Photo.can(g, n, k):
		return null
	var f: Dictionary = info.floors[fi]
	if not photos.has(f.id):
		photos[f.id] = Photo.new(g, n, k, int(n.get("fl")) if k in ["exchange", "deck"] else 0, f.rect)
	return photos[f.id]

## The lift or door on floor a that starts the way to floor b (breadth
## first over the floors' connections).
func _first_hop(info: Dictionary, a: int, b: int) -> Dictionary:
	var fs: Array = info.floors
	var target: String = fs[b].id
	var best := {}
	var best_d := 99
	var near := INF
	for poi in fs[a].pois:
		for to in _tos(poi):
			if floor_index(info, to) < 0:
				continue
			var d := _hops(info, to, target)
			var far: float = (info.player as Vector2).distance_to(poi.p) if a == int(info.fl) else 0.0
			if d >= 0 and (d < best_d or d == best_d and far < near):      # of two lifts, the nearer
				best_d = d
				near = far
				best = poi.duplicate()
				best["to"] = to
	return best

## The floors a lift or door leads to ("tos" on a lift that stops everywhere).
func _tos(poi: Dictionary) -> Array:
	var out: Array = []
	for to in poi.get("tos", [poi.get("to", "")]):
		if str(to) != "":
			out.append(str(to))
	return out

func _hops(info: Dictionary, from: String, target: String) -> int:
	var seen := {from: 0}
	var q: Array = [from]
	while not q.is_empty():
		var id: String = q.pop_front()
		if id == target:
			return int(seen[id])
		var fi := floor_index(info, id)
		if fi < 0:
			continue
		for poi in info.floors[fi].pois:
			for to in _tos(poi):
				if not seen.has(to):
					seen[to] = int(seen[id]) + 1
					q.append(to)
	return -1

## The icon whose key is in a place's name.
static func _named(table: Dictionary, name_: String, other: String) -> String:
	for key in table:
		if name_.to_lower().contains(key):
			return table[key]
	return other

## Everything a route can be pinned to on a floor, for lists: rooms (shops,
## bays, rooms) then points of interest, nearest first when asked.
func places(info: Dictionary, fi: int) -> Array:
	var f: Dictionary = info.floors[fi]
	var out: Array = []
	for rm in f.rooms:
		if str(rm.name) == "" or rm.get("minor", false) and not str(rm.name).begins_with("Your"):
			continue
		if not seen_at(info, f, (rm.r as Rect2).get_center()):
			continue
		out.append({"name": str(rm.name), "sub": str(rm.sub), "p": rm.get("entry", (rm.r as Rect2).get_center()), "col": rm.col, "kind": "room", "icon": str(rm.get("icon", _named(ROOM_ICON, str(rm.name), "map"))), "group": str(rm.get("group", "Places")), "id": str(rm.get("id", ""))})
	for poi in f.pois:
		if poi.get("minor", false) or not seen_at(info, f, poi.p):
			continue
		out.append({"name": str(poi.name), "sub": str(poi.get("sub", "")), "p": poi.p, "col": poi.get("col", POI_COL.get(str(poi.kind), Color.WHITE)), "kind": str(poi.kind),
			"icon": str(poi.get("icon", POI_ICON.get(str(poi.kind), "map"))), "group": str(poi.get("group", "Getting around" if str(poi.kind) in ["lift", "exit", "door", "stairs", "ship", "tram", "train"] else "Places")), "id": str(poi.get("tag", ""))})
	# one list a group, in the order the groups first come
	var order: Array = []
	for p in out:
		if not order.has(p.group):
			order.append(p.group)
	var sorted: Array = []
	for gn in order:
		sorted.append_array(out.filter(func(p): return p.group == gn))
	return sorted

# ---------------------------------------------------------------- raster

## Paints one floor's plan into a small image: a code per pixel, then
## keylines where walkable floor meets void or blockers.
class Raster:
	var rect: Rect2
	var cell := 6.0
	var w := 1
	var h := 1
	var codes := PackedByteArray()
	var lvl := PackedByteArray()
	var img: Image

	func _init(r: Rect2, px := MAX_PX):
		rect = r
		cell = maxf(6.0, maxf(r.size.x, r.size.y) / float(px))
		w = maxi(1, int(ceil(r.size.x / cell)))
		h = maxi(1, int(ceil(r.size.y / cell)))
		codes.resize(w * h)
		lvl.resize(w * h)

	func fill(r: Rect2, code: int):
		var a := ((r.position - rect.position) / cell)
		var e := ((r.end - rect.position) / cell)
		var x0 := maxi(0, int(floor(a.x + 0.25)))
		var y0 := maxi(0, int(floor(a.y + 0.25)))
		var x1 := mini(w, int(ceil(e.x - 0.25)))
		var y1 := mini(h, int(ceil(e.y - 0.25)))
		if code == 3:
			# thin blockers (railings) still show
			x1 = maxi(x1, mini(w, x0 + 1))
			y1 = maxi(y1, mini(h, y0 + 1))
		for y in range(y0, y1):
			for x in range(x0, x1):
				var i := y * w + x
				if code == 3 and codes[i] == 0:
					continue      # blockers outside the floor stay void
				codes[i] = code

	func fill_oval(c: Vector2, rx: float, ry: float, code: int):
		var a := ((c - Vector2(rx, ry) - rect.position) / cell).floor()
		var e := ((c + Vector2(rx, ry) - rect.position) / cell).ceil()
		for y in range(maxi(0, int(a.y)), mini(h, int(e.y))):
			for x in range(maxi(0, int(a.x)), mini(w, int(e.x))):
				var p := rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell - c
				if (p.x * p.x) / (rx * rx) + (p.y * p.y) / (ry * ry) <= 1.0 and codes[y * w + x] != 0:
					codes[y * w + x] = code

	## One map tile (24 wu) of a planet site, with its terrace level.
	func fill_tile(tx: int, ty: int, code: int, level: int):
		var a := ((Vector2(tx, ty) * T - rect.position) / cell).floor()
		var e := ((Vector2(tx + 1, ty + 1) * T - rect.position) / cell).floor()
		for y in range(maxi(0, int(a.y)), mini(h, maxi(int(e.y), int(a.y) + 1))):
			for x in range(maxi(0, int(a.x)), mini(w, maxi(int(e.x), int(a.x) + 1))):
				codes[y * w + x] = code
				lvl[y * w + x] = level

	func _walk(i: int) -> bool:
		var c := codes[i]
		return c != 0 and c != 3 and c < 7

	var water := C_WATER           # what fills the river, moat or sea

	func texture() -> ImageTexture:
		var data := PackedByteArray()
		data.resize(w * h * 4)
		for y in range(h):
			for x in range(w):
				var i := y * w + x
				var c := codes[i]
				var col := Color(0, 0, 0, 0)
				match c:
					1: col = C_FLOOR
					2: col = C_RAISED
					3: col = C_BLOCK
					4: col = C_PATH
					5: col = C_PAD
					6: col = C_PLAZA
					7: col = water
					8: col = C_HULL
					9: col = C_TRACK
				if c != 0 and c != 3 and c != 7:
					col = col.lightened(float(lvl[i]) * 0.06)
					var edge := false
					var step := false
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var nx: int = x + d.x
						var ny: int = y + d.y
						if nx < 0 or ny < 0 or nx >= w or ny >= h or codes[ny * w + nx] == 0:
							edge = true
						elif lvl[ny * w + nx] != lvl[i] and d.y != 0:
							step = true
					if edge:
						col = C_EDGE
					elif step:
						col = col.lightened(0.25)
				elif c == 3:
					# blockers get a soft rim where they meet the floor
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var nx2: int = x + d.x
						var ny2: int = y + d.y
						if nx2 >= 0 and ny2 >= 0 and nx2 < w and ny2 < h and _walk(ny2 * w + nx2):
							col = C_BLOCK.lightened(0.18)
							break
				data[i * 4] = int(col.r * 255.0)
				data[i * 4 + 1] = int(col.g * 255.0)
				data[i * 4 + 2] = int(col.b * 255.0)
				data[i * 4 + 3] = int(col.a * 255.0)
		img = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
		img.set_meta("codes", codes)       # what can be walked on (area_path.gd)
		return ImageTexture.create_from_image(img)
