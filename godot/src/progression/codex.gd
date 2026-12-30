extends Node
## Codex (v0.27, issue #109): a log of lore, factions, makers, ships, places
## and creatures that fills in as you discover them, plus the clock that
## checks the expanded achievements (feats.gd).
##
## Entries are data (content.json CODEX, written from tools/content_codex.py):
## {key, cat, title, text, hint}. The key's prefix says how it unlocks:
##  * fac_<faction>     meeting a faction: flying in a system it holds, its
##                      work or standing changing, docking at its station,
##                      fighting its ships (fac_police: scans, fines, crimes)
##  * maker_<maker>     owning or inspecting (Sales Hall) one of its hulls
##  * ship_<hull key>   owning, renting or inspecting the hull
##  * sys_<system>      flying in a named system; sys_deep
##                      anywhere past them
##  * world_<type>      flying at a planet of that type
##  * site_<kind>       arriving at an orbital site of that kind
##  * place_<name>      docking, the Sales Hall, Gravelock, your home base,
##                      on-foot contracts in derelicts
##  * thr_<threat>      destroying an enemy type, meeting a hazard, fighting
##                      a foe on foot, hunting a named warlord
##  * thr_vh_<kind>     killing that kind of Vharr soldier (onfoot/brood.gd)
##  * lore_<topic>      relics, signals, spawnglass, the Vharr and their story; lore_box_<n> is the n-th
##                      black box you recover
##  * guide_<topic>     the first time you use a system
## Discovery arrives two ways: bus events (location_entered, ship_destroyed,
## contract, scanned) and a once-a-second scan of what the careers already
## record, which also catches older saves up. A new entry shows a "Codex entry
## added" notice (queued while the space HUD is hidden on foot) and stays
## marked NEW until you read it.
##
## The window: the command bar's RECORDS hub (Codex and Achievements tabs),
## the "win_codex" action (unbound by default since v0.58, rebindable), the Commands menu and
## the Wristlink on foot (src/ui/win_codex.gd).
##
## State: S.codex (store): {seen: {key: play time}, unread: {key: true},
## kills, warlords: {name: true}, primed}. The first scan of a new or loaded
## game is silent (no notices), so an older save catches up quietly.

const Feats := preload("res://src/progression/feats.gd")
const SCAN_EVERY := 1.0
const REV := 2                    # raise when entries are added that old saves have earned
const NOTE_COL := Color("#9fd8ff")

var g
var store_key := "codex"
var feats
var auto := true                 # scan on the clock (off in the smoke tests)
var tick := 0.0
var pending: Array = []          # notices waiting for the HUD to come back
var by_key := {}                 # key -> entry
var ui_cat := "factions"         # window state: chosen category and entry
var ui_entry := ""
var ui_ach_cat := ""             # achievements filter ("" = all)

func _init(game):
	g = game
	name = "Codex"
	feats = Feats.new(game)
	auto = not g.smoke
	for e in entries():
		by_key[str(e.key)] = e

func connect_bus():
	g.bus.location_entered.connect(_on_enter)
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.contract.connect(_on_contract)
	g.bus.scanned.connect(_on_scanned)
	g.bus.den_found.connect(func(d): discover("den_" + str(d.id)))

## The rebindable hotkey (called once controls exist).
func register_controls():
	if g.get("controls") != null:
		g.controls.register("win_codex", "Records: codex and achievements", "Menus and windows", "global", [], [], {"kb": "wristlink", "pad": "wristlink"})

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"seen": {}, "unread": {}, "kills": 0, "warlords": {}, "primed": false, "nests": {}}

func store_migrate(s: Dictionary, _from_version: int):
	var c: Dictionary = s[store_key]
	for k in ["seen", "unread", "warlords", "nests"]:
		if not c.get(k) is Dictionary:
			c[k] = {}
	if not s.get("achievements") is Dictionary:
		s["achievements"] = {}

func st() -> Dictionary:
	return g.stores.section(self)

# ---------------------------------------------------------------- entries

func entries() -> Array:
	return g.db.data.get("CODEX", [])

func cats() -> Array:
	return g.db.data.get("CODEX_CATS", [])

func cat_name(key: String) -> String:
	for c in cats():
		if str(c.key) == key:
			return str(c.name)
	return key

func entry(key: String) -> Dictionary:
	return by_key.get(key, {})

func in_cat(cat: String) -> Array:
	return entries().filter(func(e): return str(e.cat) == cat)

func total() -> int:
	return entries().size()

func is_unlocked(key: String) -> bool:
	return st().seen.has(key)

func count(cat := "") -> int:
	var n := 0
	for k in st().seen:
		if by_key.has(k) and (cat == "" or str(by_key[k].cat) == cat):
			n += 1
	return n

func unread(cat := "") -> int:
	var n := 0
	for k in st().unread:
		if by_key.has(k) and (cat == "" or str(by_key[k].cat) == cat):
			n += 1
	return n

func is_new(key: String) -> bool:
	return st().unread.has(key)

func mark_read(key: String):
	st().unread.erase(key)

## Unlock an entry. Returns true when it is new. silent: no notice.
func discover(key: String, silent := false) -> bool:
	if g.S.is_empty() or not by_key.has(key) or is_unlocked(key):
		return false
	st().seen[key] = float(g.S.get("play_time", 0.0))
	if silent or not bool(st().get("primed", false)):
		return true
	st().unread[key] = true
	_notice(str(by_key[key].title))
	return true

func _notice(title: String):
	pending.append(title)
	_flush()

## Notices go to the space HUD's event log; on foot (HUD hidden) they wait.
func _flush():
	if pending.is_empty() or g.get("ui") == null:
		return
	if not g.smoke and not g.ui.visible:
		return
	if pending.size() > 3:
		g.notify("%d codex entries added: %s and more" % [pending.size(), ", ".join(pending.slice(0, 2))], NOTE_COL)
	else:
		for t in pending:
			g.notify("Codex entry added: " + str(t), NOTE_COL)
	if g.audio and not g.smoke:
		g.audio.play("discover", Vector2.ZERO, -6.0)
	pending.clear()

# ------------------------------------------------------------- bus events

func _on_enter(info: Dictionary):
	var wi := int(info.get("wi", -1))
	if wi >= 0:
		visit_planet(wi)
	var site := str(info.get("site", ""))
	if site != "" and g.get("universe") != null:
		var s: Dictionary = g.universe.site(site)
		if not s.is_empty():
			visit_site(str(s.kind))

func visit_planet(wi: int):
	if wi < 0 or wi >= g.db.planets.size():
		return
	discover("world_" + str(g.db.planets[wi].get("type", "")))
	var si: int = g.db.system_of(wi)
	discover("sys_" + str(g.db.systems[si].get("key", "")))      # the named systems have an entry each
	if si >= g.db.home_systems:
		discover("sys_deep")

## You walked into an Oruun quarter (oruun_quarter.gd).
func meet_oruun():
	discover("fac_oruun")

func visit_site(kind: String):
	discover("site_" + kind)
	match kind:
		"hideout":
			discover("fac_rust")
		"nest":
			discover("fac_vharr")
		"research":
			discover("fac_concord")
		"checkpoint", "relay":
			discover("fac_police")

const RUST_CLS := {"fighter": "thr_rust_fighter", "interceptor": "thr_rust_fighter", "gunship": "thr_rust_gunship",
	"corvette": "thr_rust_corvette", "frigate": "thr_rust_frigate", "destroyer": "thr_rust_destroyer"}
const HEAVY := ["frigate", "destroyer", "cruiser", "battleship", "carrier", "dreadnought"]

func _on_destroyed(info: Dictionary):
	if str(info.get("by", "")) != "you":
		return
	var who := str(info.get("who", ""))
	var cls := str(info.get("cls", ""))
	if who == "player" or who == "you" or who == "":
		return
	if cls != "pdturret":
		st().kills = int(st().get("kills", 0)) + 1
	if info.get("hunter", false):
		discover("thr_hunters")
	match who:
		"rust", "bandits":
			if not g.combat.independent(info):
				discover("fac_rust")
			if RUST_CLS.has(cls):
				discover(RUST_CLS[cls])
		"vharr":
			discover("fac_vharr")
			discover("thr_vharr_heavy" if cls in HEAVY else "thr_vharr_drone")
		"police":
			discover("fac_police")
			discover("thr_police")
		"concord":
			discover("fac_concord")
	if cls == "destroyer":
		discover("thr_rust_destroyer")

func _on_contract(info: Dictionary):
	if str(info.get("state", "")) != "done":
		return
	if str(info.get("kind", "")) == "ground":
		discover("place_derelict_inside")
		var foe := str(info.get("foe", ""))
		if foe != "":
			discover("thr_foe_" + foe)

func _on_scanned(info: Dictionary):
	var by := str(info.get("by", ""))
	if by != "you" and by != "":
		discover("fac_police")

## The Sales Hall's deal panel: you looked a hull over.
func see_ship(i: int):
	if i < 0 or i >= g.db.data.HULLS.size():
		return
	var h: Dictionary = g.db.hull(i)
	discover("ship_" + str(h.key))
	for m in Feats.makers_of(str(h.brand)):
		discover("maker_" + m)

## The combat ladder finished a contract (ladder.on_complete): warlords are
## remembered by name.
func on_ladder(o: Dictionary):
	var r := int(o.get("rung", -1))
	if r != g.ladder.RUNGS.size() - 1:
		return
	var who := str(o.get("target", ""))
	var idx: int = g.ladder.WARLORDS.find(who)
	if idx >= 0:
		st().warlords[who] = true
		discover("thr_warlord_%d" % idx)
	discover("thr_rust_destroyer")

## A derelict hazard went off (travel_events.gd).
func on_hazard(kind: String):
	discover("thr_reactor" if kind == "reactor" else "thr_turret")

# ------------------------------------------------------------------- scan

func _s(key: String) -> Dictionary:
	var s = g.S.get(key)
	return s if s is Dictionary else {}

func _s2(d: Dictionary, k: String) -> Dictionary:
	var s = d.get(k)
	return s if s is Dictionary else {}

func _n(d: Dictionary, k: String) -> int:
	var v = d.get(k, 0)
	if v is Dictionary or v is Array:
		return v.size()
	return int(v) if (v is int or v is float) else 0

## What the player is standing in on foot: "exchange", "sales_hall", "home",
## "derelict" or "".
func where_on_foot() -> String:
	var sc = g.get("scenes")
	if sc != null and str(sc.mode) != "":
		match str(sc.mode):
			"sales_hall": return "sales_hall"
			"derelict": return "derelict"
			"station_interior": return "exchange"
	var ex = g.get("exchange")
	if ex != null and ex.node != null and is_instance_valid(ex.node) and ex.node.get_script() != null:
		var f: String = str(ex.node.get_script().resource_path).get_file()
		match f:
			"sales_hall.gd", "ship_hall.gd": return "sales_hall"
			"home_base.gd": return "home"
			"casino_deck.gd": return "casino"
			"derelict.gd": return "derelict"
			_: return "exchange"
	return ""

## Look over everything the careers record and unlock what it has found.
## Returns the keys unlocked this time.
func scan() -> Array:
	if g.S.is_empty():
		return []
	var before: Dictionary = st().seen.duplicate()
	# a save from before these entries catches up on them quietly too
	var silent := not bool(st().get("primed", false)) or int(st().get("rev", 1)) < REV
	if silent:
		st().primed = false
	st().rev = REV
	_scan_world()
	_scan_people()
	_scan_ships()
	_scan_threats()
	_scan_lore()
	_scan_guides()
	_scan_newer()
	feats.check(silent)
	st().primed = true
	var got: Array = []
	for k in st().seen:
		if not before.has(k):
			got.append(k)
	return got

func _scan_world():
	discover("guide_records")
	discover("lore_charter")
	visit_planet(int(g.S.get("current", 0)))
	if g.get("universe") != null:
		for id in _s("universe").get("sites", {}):
			var ss = _s("universe").sites[id]
			if ss is Dictionary and ss.get("visited", false):
				var s: Dictionary = g.universe.site(str(id))
				if not s.is_empty():
					visit_site(str(s.kind))
	match where_on_foot():
		"exchange": discover("place_exchange")
		"sales_hall":
			discover("place_sales_hall")
			discover("place_exchange")
		"home": discover("place_home")
		"casino": discover("place_casino")
		"derelict": discover("place_derelict_inside")
	if g.get("fuel") != null and g.fuel.at_station():
		discover("place_exchange")
	var law := _s("law")
	var been: Dictionary = law.get("been", {})
	if been.has("clans"):
		discover("place_deadweight")
	if been.has("swarm"):
		discover("place_larder")
	if been.has("concord") or been.is_empty() and (_n(law, "served") > 0 or _n(law, "escapes") > 0):      # an old save only knew the one
		discover("place_gravelock")

func _scan_people():
	var rep: Dictionary = _s("orgs").get("rep", {})
	var ld = _s("ladder").get("done", [])
	var ladder_n := 0
	if ld is Array:
		for v in ld:
			ladder_n += int(v)
	# the Concord bodies keep their old codex keys (fac_gov ...)
	if ladder_n > 0 or float(rep.get("kma", 0.0)) != 0.0 or bool(_s("ladder").get("first", false)):
		discover("fac_gov")
	for k in [["halvorsen", "corp"], ["meridian", "sci"], ["haulers", "guild"]]:
		if float(rep.get(k[0], 0.0)) != 0.0:
			discover("fac_" + k[1])
	for e in _s("reputation").get("log", []):
		if e is Dictionary:
			discover("fac_" + str(e.get("key", "")))
	# the AI factions hold sectors in the home systems
	var si: int = g.db.system_of(int(g.S.get("current", 0)))
	if g.get("factions") != null and si >= 0 and si < g.factions.HOLDINGS.size():
		for h in g.factions.HOLDINGS[si]:
			discover("fac_" + str(h[0]))
	var stand := _s("standing")
	if g.get("factions") != null:
		for d in g.factions.DEFS:
			if stand.has(d.key) and float(stand[d.key]) != float(d.start):
				discover("fac_" + str(d.key))
	if g.get("reputation") != null and g.get("fuel") != null and g.fuel.at_station():
		var sf: String = g.reputation.station_faction(si)
		if sf != "":
			discover("fac_" + sf)
	var law := _s("law")
	if _n(law, "record") > 0 or _n(law, "wanted") > 0 or _n(law, "fines") > 0:
		discover("fac_police")
		discover("guide_law")

func _scan_ships():
	for i in feats._owned():
		see_ship(i)

func _scan_threats():
	var ld = _s("ladder").get("done", [])
	if ld is Array:
		var keys := ["thr_rust_fighter", "thr_rust_fighter", "thr_rust_gunship", "thr_rust_corvette", "thr_rust_destroyer"]
		for r in range(mini(ld.size(), keys.size())):
			if int(ld[r]) > 0:
				discover(keys[r])
	if _n(_s("law"), "hunters_killed") > 0:
		discover("thr_hunters")
	if _n(_s("travel_events"), "storms") > 0:
		discover("thr_storm")
	for w in st().warlords:
		var idx: int = g.ladder.WARLORDS.find(str(w)) if g.get("ladder") != null else -1
		if idx >= 0:
			discover("thr_warlord_%d" % idx)

func _scan_lore():
	if is_unlocked("sys_concord_prime"):
		discover("lore_people")
	var boxes := _n(_s("salvage"), "boxes")
	for i in range(1, mini(boxes, 10) + 1):
		discover("lore_box_%d" % i)
	if _n(_s("explore"), "found") >= 3:
		discover("lore_probes")
	var relics := _n(_s("stats"), "relics")
	for r in _s("endgame").get("relics", {}).values():
		if r is Dictionary and r.get("done", false):
			relics += 1
	if relics > 0:
		discover("lore_relics")
	if relics >= 3:
		discover("lore_lights")
	_scan_vharr()
	var cb := _s("contraband")
	for k in ["hold", "hidden", "sold"]:
		var d = cb.get(k, {})
		if d is Dictionary and d.has("spawnglass"):
			discover("lore_spawnglass")

## What you learn of the Vharr: from their traders, their dead and the main story.
func _scan_vharr():
	var chains: Dictionary = _s("story").get("chains", {})
	var hunted := bool(_s2(chains, "the_hunt").get("closed", false))
	if bool(_s2(chains, "dead_air").get("closed", false)):
		discover("lore_sixth")
	if hunted:
		discover("lore_first_hands")
		discover("thr_vh_sketh")
	if is_unlocked("fac_vharr") and is_unlocked("fac_oruun") and is_unlocked("fac_thessil"):
		discover("lore_taken")
	var nests := 0
	for k in st().nests:
		nests += int(st().nests[k])
	if nests > 0:
		discover("lore_scent")
	if hunted or nests >= 3 or bool(_s2(_s("people").get("p", {}), "ilith").get("met", false)):
		discover("lore_makers")
	if st().seen.keys().filter(func(k): return str(k).begins_with("thr_vh_")).size() >= 3:
		discover("lore_vats")
	if hunted and is_unlocked("lore_spawnglass"):
		discover("lore_glass_memory")

## You did what you came for in a Vharr nest: how many times you had done that
## kind of job before, which picks what you hear there (vharr_nest.gd TOLD).
func nest_done(job: String) -> int:
	var n := int(st().nests.get(job, 0))
	st().nests[job] = n + 1
	return n

func _scan_guides():
	var war := _s("warside")
	if str(war.get("foe", "")) != "" or _n(war, "ended") > 0:
		discover("guide_war")
	var stats := _s("stats")
	if _n(stats, "rocks") > 0:
		discover("guide_mining")
	if _n(_s("universe"), "trips") > 0:
		discover("guide_drive")
	var ld = _s("ladder").get("done", [])
	if ld is Array and ld.reduce(func(a, b): return int(a) + int(b), 0) > 0:
		discover("guide_ladder")
	if _n(_s("reputation"), "log") > 0:
		discover("guide_reputation")
	if _n(stats, "sold") > 0 or _n(_s("merchant"), "delivered") > 0 or float(_s("merchant").get("profit", 0.0)) != 0.0:
		discover("guide_trade")
	var cb := _s("contraband")
	if _n(cb, "hold") > 0 or _n(cb, "hidden") > 0 or float(cb.get("earned", 0.0)) > 0.0:
		discover("guide_smuggling")
	if _n(stats, "salvaged") > 0 or _n(_s("salvage"), "stripped") > 0:
		discover("guide_salvage")
	if _n(_s("explore"), "pings") > 0:
		discover("guide_explore")
	var cr := _s("crafting")
	if _n(cr, "made") > 0:
		discover("guide_crafting")
	if _n(cr, "cooked") > 0:
		discover("guide_cooking")
	if bool(_s("base").get("chosen", false)) or is_unlocked("place_home"):
		discover("guide_base")
	var dc := _s("decor")
	if _n(dc, "inv") > 0 or _n(dc, "placed") > 0:
		discover("guide_decor")
	if _n(_s("companions"), "list") > 0:
		discover("guide_companions")
	var tev := _s("travel_events")
	for k in ["fired", "rescues", "won", "escaped", "traps", "storms", "derelicts"]:
		if _n(tev, k) > 0:
			discover("guide_travel")
	if _n(_s("pilot"), "deaths") > 0:
		discover("guide_insurance")

## The newer places, fights and pastimes (v0.375).
func _scan_newer():
	for id in ["works", "trade", "gate"]:
		if g.get("line") != null and g.line.open(id):
			discover("place_line_" + id)
	if not (_s("arcade").get("tried", []) as Array).is_empty() or _n(_s("arcade"), "pool") > 0 and _s("arcade").pool.max() > 0:
		discover("place_arcade")
	var fests := _s2(_s("festivals"), "best")
	for k in ["song", "bloom"]:
		if int(fests.get(k, 0)) > 0:
			discover("place_" + k)
	var cup := _s2(_s("broadside"), "cup")
	if not _s2(cup, "won").is_empty() or bool(_s2(cup, "cur").get("in", false)):
		discover("place_cups")
	if not _s2(_s("broadside"), "tally").is_empty():
		discover("guide_broadside")
	if not _s2(_s("casino"), "tally").is_empty() or _n(_s("casino_heist"), "done") > 0:
		discover("place_casino")
	if is_unlocked("place_casino"):
		discover("guide_casino")
	for k in _s2(_s("giants"), "kills"):
		var kind := {"stone": "ray", "spotted": "ray"}.get(str(k), str(k)) as String
		discover("thr_giant_" + kind)
	for k in _s2(_s("dhunts"), "kills"):
		discover("thr_deep_" + str(k))
	for k in _s2(_s("bosses"), "wins"):
		discover("thr_boss_" + str(k))
	for r in _s2(_s("captains"), "met").values():
		if r is Dictionary and int(r.get("met", 0)) > 0:
			discover("lore_captains")
			break
	if not (_s("crew").get("list", []) as Array).is_empty() or not _s2(_s("crew"), "hired").is_empty():
		discover("guide_crew")
	var me := _s("personal")
	if minf(float(me.get("hunger", 100.0)), float(me.get("thirst", 100.0))) < 90.0:
		discover("guide_needs")
	if is_unlocked("place_derelict_inside") or _n(_s("ground"), "done") > 0:
		discover("guide_roll")
	var cb := _s("contraband")
	if not _s2(_s("btrade"), "dealt").is_empty() or not _s2(_s("btrade"), "fed").is_empty() or float(cb.get("earned", 0.0)) > 0.0:
		discover("guide_street")

# -------------------------------------------------------------------- clock

func _process(dt: float):
	if g == null or g.S.is_empty():
		return
	if not pending.is_empty():
		_flush()
	if not auto:
		return
	if g.get("ui") != null and g.ui.front != null and g.ui.front.title_active():
		return
	tick += dt
	if tick >= SCAN_EVERY:
		tick = 0.0
		scan()

# ----------------------------------------------------------------------- ui

## Open the Records app on a page ("codex" or "achievements"): the
## Wristlink hub, in space and on foot alike (v0.28).
func open_ui(page := "codex"):
	if g.get("ui") == null or g.S.is_empty():
		return
	g.ui.open(page)

func toggle_ui(page := "codex"):
	if g.get("ui") == null:
		return
	g.ui.toggle(page)
