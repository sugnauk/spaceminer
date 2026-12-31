extends RefCounted
## Search in the Wristlink (g.ui.finder): one box for pages, places, people,
## items and what you have read in the Codex. The box itself is in the hub's
## header (win_hub.gd), the page "search" shows what it found, and on touch or
## a pad the letters are keys beside the results, because a phone's browser
## gives the game no keyboard.
##
## An entry is a Dictionary:
##   group   a row of GROUPS           name, sub   what its card says
##   words   more words that find it   page        the Wristlink page it is on
##   go      opens it (Callable)       mark        the name to light up there
##   look    gives its picture, for page_kit.card() (Callable)
## Nothing you have not found yet is ever listed: systems you have charted,
## people you know of, ores you have mined, Codex entries you have.
##
## Something new to find: add its entries in one of the _pages() ... _codex()
## functions with add(). Tests: test_finder in tests_ui.gd.

const Style := preload("res://src/ui/ui_style.gd")
const Routes := preload("res://src/ui/routes.gd")
const Page := preload("res://src/ui/page_kit.gd")
const Models := preload("res://src/ui/page_model.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const SlotGrid := preload("res://src/ui/slot_grid.gd")

const GROUPS := ["Pages", "Places", "People", "Items", "Codex"]
const FEW := 6                   # results a group shows before "Show all"
const MANY := 48
const FRESH_MS := 4000           # how long the list of everything is kept
const NEAR := 0.5                # how alike a name must be to be offered when nothing matches
const KEYS := ["qwertyuiop", "asdfghjkl", "zxcvbnm"]

## Words people use for a page that aren't in the route table.
const ALSO := {"c_all": "quests work", "market": "sell price", "guide": "buy shop advice", "shipyard": "garage ships", "inventory": "guns armour bag backpack items loot",
	"upgrades": "equipment weapons engine", "career": "stats", "goals": "progress", "galaxy": "travel route course", "area": "station map deck",
	"collection": "ships", "achievements": "trophies", "crew": "hire people", "people": "contacts captains stories", "trade": "goods cargo"}
const SETTINGS := {"audio": "sound music volume", "display": "graphics screen size", "access": "accessibility text motion", "controls": "keys buttons gamepad touch", "game": "save language"}

var ui
var g
var query := ""
var pick := 0                    # the result Enter opens
var open_groups := {}            # group -> true once "Show all" was pressed
var recent: Array = []           # [group, name] opened from here, newest first
var shown: Array = []            # the entries on the page, in order
var cache: Array = []
var cache_ms := -1000000
var lights := 0

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

# -------------------------------------------------------------------- typing

func set_query(q: String):
	q = q.left(32)
	if q == query and ui.tab == "search":
		return
	query = q
	pick = 0
	open_groups.clear()
	_show()

func type(ch: String):
	set_query(query + ch)

func back():
	set_query(query.left(-1))

func _show():
	ui.hub.show_query()
	if ui.tab == "search" and ui.win.visible:
		ui.scroll.scroll_vertical = 0
		ui.refresh()
	else:
		ui.open("search")

## The next or last result, for the arrow keys.
func step(n: int):
	if not shown.is_empty():
		pick = posmod(pick + n, shown.size())
		ui.refresh()

## Enter: the marked result.
func enter():
	if pick < shown.size():
		choose(shown[pick])

func choose(e: Dictionary):
	if lock_of(e) != "":
		return
	var id := [str(e.group), str(e.name)]
	recent.erase(id)
	recent.push_front(id)
	recent.resize(mini(recent.size(), 6))
	(e.go as Callable).call()
	if str(e.get("mark", "")) != "":
		point_at(str(e.mark))

# ------------------------------------------------------------------ matching

static func plain(s: String) -> String:
	return s.to_lower().replace("'", "").replace("-", " ").strip_edges()

## How well a name fits what was typed: 0 is the name itself, -1 not at all.
## Every word typed must be in it.
static func score(name: String, words: String, q: String) -> int:
	var n := plain(name)
	if n == q:
		return 0
	if n.begins_with(q) or n.begins_with("the " + q):
		return 1
	if (" " + n).contains(" " + q):
		return 2
	var parts := q.split(" ", false)
	var at := " " + n
	var all := at + " " + plain(words)
	var worst := 3
	for p in parts:
		if at.contains(" " + p):
			continue
		if all.contains(" " + p):
			worst = maxi(worst, 4)
		elif p.length() >= 3 and at.contains(p):
			worst = maxi(worst, 5)
		else:
			return -1
	return worst

## What fits: [[group, [entries, best first]], ...], the group with the best fit first.
func results(q := query) -> Array:
	q = plain(q)
	if q == "":
		return []
	var by := {}
	for e in everything():
		var s := score(str(e.name), str(e.words), q)
		if s >= 0:
			by.get_or_add(str(e.group), []).append([s, str(e.name), e])
	var out: Array = []
	for k in GROUPS:
		if by.has(k):
			by[k].sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and str(a[1]).naturalnocasecmp_to(b[1]) < 0))
			out.append([k, by[k].map(func(r): return r[2]), int(by[k][0][0])])
	out.sort_custom(func(a, b): return a[2] < b[2] or (a[2] == b[2] and GROUPS.find(a[0]) < GROUPS.find(b[0])))
	return out

## A word mistyped: the few names most like it.
func nearest(q := query) -> Array:
	q = plain(q)
	if q.length() < 3:
		return []
	var l: Array = []
	for e in everything():
		var best := 0.0
		var n := plain(str(e.name))
		for w in [n] + Array(n.split(" ", false)):
			best = maxf(best, q.similarity(w))
		if best >= NEAR:
			l.append([best, e])
	l.sort_custom(func(a, b): return a[0] > b[0])
	return l.slice(0, 4).map(func(r): return r[1])

# ---------------------------------------------------------------- everything

func everything() -> Array:
	var now := Time.get_ticks_msec()
	if now - cache_ms > FRESH_MS:
		cache = []
		_pages()
		_places()
		_people()
		_items()
		_codex()
		cache_ms = now
	return cache

func forget():
	cache_ms = -1000000

func add(group: String, name: String, sub: String, page: String, go: Callable, more := {}):
	cache.append({"group": group, "name": name, "sub": sub, "page": page, "go": go, "words": "", "mark": "", "look": Callable()}.merged(more, true))

func lock_of(e: Dictionary) -> String:
	return g.opening.page_lock(str(e.page))

func _open(page: String) -> Callable:
	return func(): ui.open(page)

func _pages():
	var words := {}
	for f in Routes.FEATURES:
		var p: String = Routes.FEATURES[f]
		words[p] = str(words.get(p, "")) + " " + str(f).replace("_", " ")
	for a in Routes.APPS:
		var id: String = a[0]
		var im: String = a[2]
		var first: String = g.opening.first_page(id)
		add("Pages", str(a[1]), ", ".join(a[3].map(func(s): return str(s[1]))), first if first != "" else str(a[3][0][0]), func(): ui.hub.open_app(id), {"look": func(): return {"icon": im}})
		for s in a[3]:
			var page: String = s[0]
			var icon: String = a[2]
			add("Pages", str(s[1]) if page != "c_all" else "All contracts", str(a[1]), page, _open(page),
				{"words": "%s %s %s" % [str(words.get(page, "")), str(ALSO.get(page, "")), str(a[1])], "look": func(): return {"icon": icon}})
	for s in ui.SETTINGS_PAGES:
		var sp: String = s[0]
		if SETTINGS.has(sp):
			add("Pages", str(s[1]), "Settings", "settings", func():
				ui.settings_page = sp
				ui.open("settings"), {"words": "settings options " + str(SETTINGS[sp]), "look": func(): return {"icon": "gear"}})

func _places():
	var cap = g.sites.capitals
	for si in range(g.db.systems.size()):
		var kn: int = g.intel.level(si)
		if kn < 1:
			continue
		var s: Dictionary = g.db.systems[si]
		var here: bool = si == g.db.system_of(int(g.S.current))
		var to_sys := func(): _system(si)
		var note := str(g.mapnotes.mark_of(si).get("note", ""))
		add("Places", str(s.name), ("You are here. " if here else "") + ui.w_galaxy.place_line(si) + ("\n\"%s\"" % note if note != "" else ""), "galaxy", to_sys,
			{"words": "system star " + note, "look": func(): return {"icon": "galaxy"}})
		for d in g.dens.known_in(si):
			add("Places", str(g.dens.DENS[str(d.id)].name), "Criminal base in %s" % str(s.name), "galaxy", to_sys, {"words": "base den", "look": func(): return {"icon": "backroom"}})
		if kn < 2:
			continue
		var sw: int = g.universe.station_planet(si)
		var key := str(s.get("key", ""))
		add("Places", g.universe.station_name(si), "Station at %s, %s" % [str(g.db.planets[sw].name), str(s.name)], "galaxy", func(): _planet(sw),
			{"words": "station", "look": func(): return Models.pic("vx_station")})
		var cw: int = cap.capital_planet(si)
		add("Places", cap.city_name(si), "City on %s, %s" % [str(g.db.planets[cw].name), str(s.name)], "galaxy", func(): _planet(cw),
			{"words": "city capital " + key, "look": func(): return {"icon": "corp"}})
		for wi in g.galaxy.planets_of(si):
			var p: Dictionary = g.db.planets[wi]
			add("Places", str(p.name), "%s planet in %s" % [str(g.db.data.ENV.get(str(p.type), {}).get("label", str(p.type).capitalize())), str(s.name)], "galaxy", func(): _planet(wi),
				{"words": "planet world", "look": func(): return {"icon": "map"}})
	for b in g.landing.bodies(int(g.S.current)):
		for s in g.landing.sites_on(str(b.key)):
			if str(s.kind) != "city" and not (s.has("home") and not g.haunts.known(s)):
				add("Places", str(s.name), "Landing site on %s" % str(b.name), "landing", _open("landing"),
					{"words": "landing site " + str(s.kind), "mark": str(s.name), "look": func(): return {"icon": "map"}})

## The galaxy map on a system, or in it on a planet.
func _system(si: int):
	_map(si, g.universe.station_planet(si), 0.0)
	ui.galaxy_ctrl.go_to(si)

func _planet(wi: int):
	_map(g.db.system_of(wi), wi, 1.0)

func _map(si: int, wi: int, level: float):
	if ui.gmap.is_empty():
		ui.Galaxy.new(g).free()       # fills the map's view state
	ui.gmap.merge({"sys": si, "planet": wi, "level": level}, true)
	ui.open("galaxy")

func _people():
	var pp = g.people
	for grp in pp.directory():
		for x in grp[1]:
			var k := str(x)
			var home: int = pp.home_si(k)
			var where := " In %s." % str(g.db.systems[home].name) if home >= 0 and g.intel.level(home) >= 1 else ""
			add("People", pp.name_of(k), pp.title_of(k) + "." + where, "people", _open("people"), {"words": "%s %s" % [str(pp.ROLE_NAMES.get(grp[0], "")), pp.role(k)],
				"mark": pp.name_of(k), "look": func(): return ui.apps._person(k)})
	for x in g.captains.known():
		var i := int(x)
		var c: Dictionary = g.captains.who(i)
		add("People", str(c.name), "The %s. %s." % [str(c.ship), g.captains.whereabouts(i)], "people", _open("people"), {"words": "captain " + str(c.ship), "mark": str(c.name),
			"look": func(): return Models.pic(g.captains.model(i))})
	for x in g.crew.list():
		var c: Dictionary = x
		add("People", str(c.name), "%s in your crew" % str(load("res://src/onfoot/crew_gen.gd").JOBS[c.job].name), "crew", _open("crew"), {"words": "crew", "mark": str(c.name),
			"look": func(): return {"icon": "onfoot"}})

func _codex():
	var cx = g.codex
	for e in cx.entries():
		var key := str(e.key)
		if str(e.cat) == "ships" or not cx.is_unlocked(key):
			continue                     # a ship is under Items
		add("Codex", str(e.title), cx.cat_name(str(e.cat)), "codex", func():
			cx.ui_cat = str(e.cat)
			cx.ui_entry = key
			ui.open("codex"), {"words": "codex", "look": func():
				var m: Dictionary = preload("res://src/ui/codex_model.gd").of(g, key)
				return {"icon": "records"} if m.is_empty() or m.has("world") else {"model": m.model, "spec": m.spec}})

# --------------------------------------------------------------------- items

## Everything you have, by name: {name: {k, at: {place: n}, sel}}. sel is the
## slot of the Inventory page to pick: [grid, tile].
func have() -> Dictionary:
	var out := {}
	var put := func(name: String, k: String, n: int, at: String, sel := []):
		var r: Dictionary = out.get_or_add(name, {"k": k, "at": {}, "sel": sel})
		r.at[at] = int(r.at.get(at, 0)) + n
	var lo = g.loadout
	for it in g.losses.carried():
		if not str(it.k).begins_with("mag:"):
			put.call(lo.item_name(str(it.k)), str(it.k), int(it.n), "on you")
	var rk: Array = g.gear.rack()
	for i in range(rk.size()):
		put.call(g.personal.gun_name(rk[i]), GunMods.item_key(rk[i]), 1, "on your ship's weapon wall", ["wall", "w%d" % i])
	for gd in g.home.guns():
		put.call(g.personal.gun_name(gd), GunMods.item_key(gd), 1, "in your base's armoury")
	for e in g.gear.stored_pieces():
		var k := "suit:%s:%s" % e
		put.call(lo.item_name(k), k, 1, "aboard your ship" if g.losses.aboard(e[0], e[1]) else "in your base's armoury", ["stands", "a%s:%s" % e])
	var n := 0
	for t in SlotGrid.item_tiles(lo, _list(lo.locker()), "lk:"):
		put.call(str(t.name), str(t.k), int(t.n), "in your ship's locker", ["locker", str(t.key)])
	for k in g.losses.safe():
		put.call(lo.item_name(str(k)), str(k), int(g.losses.safe()[k]), "in your base's safe")
	for k in g.gear.st().fridge:
		n = int(g.gear.st().fridge[k])
		if n > 0:
			put.call(lo.item_name("food:" + str(k)), "food:" + str(k), n, "in your ship's fridge", ["fridge", "fr%s0" % str(k)])
	if int(g.gear.st().medcab) > 0:
		put.call(lo.item_name("medpen"), "medpen", int(g.gear.st().medcab), "in your ship's med station", ["medcab", "mc0"])
	var crates: Array = g.hold.layout().crates
	for l in g.hold.lots():
		var id := str(l.id)
		if not id.begins_with("job:"):
			put.call(str(g.hold.item_info(id).name), "cargo:" + id, int(l.units), "in your hold", ["hold", "c%d" % crates.find_custom(func(c): return str(c.id) == id)])
	for p in g.cbay.places():
		var at: String = "in your base's cargo bay" if str(p) == "base" else ("at " + g.cbay.place_name(str(p)) if not str(p).begins_with("den:") else g.cbay.place_name(str(p)).to_lower())
		for l in g.cbay.lots(str(p)):
			put.call(str(g.hold.item_info(str(l.id)).name), "cargo:" + str(l.id), int(l.units), at)
	for i in range(g.db.res_count):
		if int(g.S.stock[i]) > 0:
			put.call(str(g.db.res(i).name), "cargo:ore:%d" % i, int(g.S.stock[i]), "in your corp's stock")
	return out

static func _list(d: Dictionary) -> Array:
	return d.keys().map(func(k): return {"k": str(k), "n": int(d[k])}).filter(func(it): return it.n > 0)

## "2 on you, 40 in your hold".
static func where_text(at: Dictionary) -> String:
	var parts: Array = []
	for p in at:
		parts.append("%d %s" % [int(at[p]), p])
	var s := ", ".join(parts)
	return s.trim_prefix("1 ").left(1).to_upper() + s.trim_prefix("1 ").substr(1) if parts.size() == 1 else s

func _inventory(sel: Array) -> Callable:
	return func():
		if sel.size() == 2:
			ui.w_inventory.sel[sel[0]] = sel[1]
		ui.open("inventory")

func _items():
	var mine := have()
	# ores and goods first: their pages have the price, and say where yours are
	for i in range(g.db.res_count):
		var nm := str(g.db.res(i).name)
		if not bool(g.S.discovered.get(str(i), false)) and not mine.has(nm):
			continue
		var at: String = where_text(mine[nm].at) if mine.has(nm) else ""
		mine.erase(nm)
		var known: bool = g.S.discovered.get(str(i), false)
		add("Items", nm, at if at != "" else "Ore, none in store" if str(g.db.res(i).get("source", "")) == "rock" else "Material, none in store", "market" if known else "inventory",
			_open("market" if known else "inventory"), {"words": "ore material resource", "mark": nm, "look": func(): return Models.res(g, i)})
	for c in g.db.data.COMMODITIES:
		var nm := str(c.name)
		var at: String = where_text(mine[nm].at) if mine.has(nm) else ""
		mine.erase(nm)
		var ck := str(c.key)
		add("Items", nm, at if at != "" else "Trade good", "trade", _open("trade"), {"words": "goods cargo commodity", "mark": nm, "look": func(): return Models.of("goods", ck)})
	for nm in mine:
		var r: Dictionary = mine[nm]
		var k: String = r.k
		add("Items", str(nm), where_text(r.at), "inventory", _inventory(r.sel), {"words": {"gun": "gun weapon", "suit": "armour clothes", "food": "food"}.get(k.get_slice(":", 0), "item"), "mark": str(nm),
			"look": func(): return thing(k)})
	for slot in g.S.owned:
		if not g.S.equipment.has(slot):
			continue
		for x in g.S.owned[slot]:
			var i := int(x)
			var eq: Dictionary = g.db.eq(str(slot), i)
			if str(eq.name) in ["None", "Empty bay"]:
				continue
			add("Items", str(eq.name), "Fitted to your ship" if i == int(g.S.equipment[slot]) else "Ship part you own, not fitted", "upgrades", func():
				ui.sel_slot = str(slot)
				ui.open("upgrades"), {"words": "ship part equipment " + str(slot), "mark": str(eq.name), "look": func(): return {"icon": "module"}})
	for i in range(g.db.data.HULLS.size()):
		var own: bool = g.S.hull_owned.has(i)
		if not own and not g.purchases.listed(i):
			continue
		var h: Dictionary = g.db.hull(i)
		var sub := "The ship you fly" if i == int(g.S.hull_id) else "A ship you own" if own else str(h.get("earned", "")) if g.laurels.earned_only(i) else "Ship, ₢%s" % g.fmt(g.purchases.hull_cost(i))
		add("Items", str(h.name), sub, "shipyard" if own else "ships", func():
			if own:
				ui.sel_hull = i
			ui.open("shipyard" if own else "ships"), {"words": "ship hull %s %s" % [str(h.get("brand", "")), str(h.get("role", ""))], "mark": "" if own else str(h.name),
			"look": func(): return PageStage.hull(g, i)})
	var seen := {}
	for b in g.crafting.listed():
		var nm := str(b.name).get_slice(" Mk ", 0)
		if seen.has(nm):
			continue
		seen[nm] = true
		add("Items", nm, "Blueprint you own" if g.crafting.has(str(b.key)) else "Blueprint to find", "craft", _open("craft"), {"words": "blueprint craft recipe", "mark": nm,
			"look": func(): return Models.blueprint(g, b)})

## The picture of something you carry or keep.
func thing(k: String) -> Dictionary:
	var p := k.split(":")
	match p[0]:
		"suit":
			return {"model": "%s:%s" % [p[1], p[2]], "spec": Models.Ware.WORN.duplicate()} if p[1] in Models.Ware.PIECES else {"icon": "cloth"}
		"cargo":
			return Models.res(g, int(p[2])) if p[1] == "ore" else Models.of("goods", p[2]) if p[1] == "goods" else {"icon": "crate"}
		"gun":
			var tex: Texture2D = Style.gun_view(g, GunMods.from_item(k))
			if tex != null:
				var r := TextureRect.new()
				r.texture = tex
				r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				r.custom_minimum_size = Vector2(72, 54)
				r.mouse_filter = Control.MOUSE_FILTER_IGNORE
				return {"pic": r}
	return {"icon": SlotGrid.icon_for(k)}

# ---------------------------------------------------------------------- page

func build(body: VBoxContainer):
	body = PageStage.page(ui, body)
	shown = []
	if plain(query) == "":
		_blank(body)
		return
	var found := results()
	if found.is_empty():
		var near := nearest()
		body.add_child(ui.wrap_lbl("Nothing you know of is called \"%s\"." % query.strip_edges() + (" Did you mean one of these?" if not near.is_empty() else ""), 8, Style.TEXT, 420))
		if not near.is_empty():
			_cards(body, near)
		return
	for r in found:
		var l: Array = r[1]
		var all: bool = open_groups.get(r[0], false)
		var most := MANY if all else FEW
		body.add_child(ui.header("%s  %d" % [r[0], l.size()]))
		_cards(body, l.slice(0, most))
		if l.size() > most:
			if all:
				body.add_child(ui.lbl("%d more: type another letter or two." % (l.size() - most), 8, Style.DIM))
			else:
				var b: Button = ui.btn("Show all %d" % l.size(), func(): open_groups[r[0]] = true, false, "", 8)
				b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				body.add_child(b)

func _blank(body: VBoxContainer):
	body.add_child(ui.wrap_lbl("Find any page, place, person or item you know of. Your own things say where they are.", 8, Style.DIM, 420))
	if recent.is_empty():
		return
	var l: Array = []
	for id in recent:
		for e in everything():
			if e.group == id[0] and e.name == id[1]:
				l.append(e)
				break
	body.add_child(ui.header("Lately"))
	_cards(body, l)

func _cards(body: VBoxContainer, l: Array):
	var gr := Page.grid(ui, 300.0, 3)
	body.add_child(gr)
	for e in l:
		gr.add_child(_card(e, Page.cell_w(gr), shown.size()))
		shown.append(e)

func _card(e: Dictionary, w: float, i: int) -> Control:
	var lock := lock_of(e)
	var d: Dictionary = (e.look as Callable).call() if (e.look as Callable).is_valid() else {}
	d.merge({"px": Vector2(78, 60), "col": Style.NEON, "title": str(e.name), "sub": lock if lock != "" else str(e.sub), "dim": lock != ""}, true)
	var c: PanelContainer = Page.card(ui, w, d)
	c.size_flags_vertical = Control.SIZE_FILL
	if i == pick and not ui.hub.lettered():
		c.add_theme_stylebox_override("panel", lit())
	# the whole card is the button. Not ui.btn: that builds the page again, and
	# the map would lose its glide
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = lock != ""
	b.set_meta("found", str(e.name))
	b.pressed.connect(func():
		g.audio.play("tick", Vector2.ZERO)
		choose(e))
	c.add_child(b)
	return c

static func lit() -> StyleBoxFlat:
	var s: StyleBoxFlat = Page.box(Style.ACCENT)
	s.bg_color = Color(Style.NEON, 0.34)
	s.border_color = Style.ACCENT
	s.set_border_width_all(2)
	s.set_content_margin_all(9)
	return s

# ----------------------------------------------------------- finding it there

## On the page that opened: scroll to the card with this name and light it up.
## Long pages come in over a few frames, so it looks until they are done.
func point_at(name: String):
	lights += 1
	var mine := lights
	var page: String = ui.tab
	for _i in range(120):
		await ui.get_tree().process_frame
		if mine != lights or ui.tab != page or not ui.win.visible:
			return
		if _i >= 2 and (ui.late as Array).is_empty():
			break
	var at := named(ui.body, name.to_lower())
	if at == null:
		return
	var card: Control = at
	while card != ui.body and not card is PanelContainer and not card is Button:
		card = card.get_parent()
	if card == ui.body:
		card = at
	var y := 0.0
	var c: Control = card
	while c != ui.body:
		y += c.position.y
		c = c.get_parent()
	ui.scroll.scroll_vertical = int(maxf(0.0, y - (ui.scroll.size.y - card.size.y) * 0.35))
	if card is PanelContainer:
		card.add_theme_stylebox_override("panel", lit())
	elif card is Button:
		card.add_theme_stylebox_override("normal", lit())

## The label or button that says exactly this (prices mark some names with a star).
static func named(n: Node, name: String) -> Control:
	for c in n.get_children():
		if c is Control and not (c as Control).visible:
			continue
		if (c is Label or c is Button) and str(c.text).to_lower().trim_suffix(" *") == name:
			return c
		var x := named(c, name)
		if x != null:
			return x
	return null
