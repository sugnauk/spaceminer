extends SceneTree
## Dev tool: the Fermata (galaxy/home_ship.gd), her decks and the two stories
## that end aboard her (tools/content_kin.py), stills.
##   godot --path godot --fixed-fps 20 -s res://tools/fermata_shot.gd -- out_dir view...
## views, each `name[:how alive she is[:more]]`, the state one of dark, lit,
## pink, gold, bloom (lit and pink), all (lit and gold):
##   space[:state[:zoom]]     from the lane, the whole of her
##   deck[:state[:x,y]]       inside, standing at tile x,y
##   attune, vigil            the two missions flown round her
##   job:<chain>:<step>       a story step on foot (Cold Frame, the First Garden, ...)
##   visit:<chain>:<step>     the Fermata's deck while a story brings you there
##   desk:<oruun|thessil>[:kin]   the envoy's desk while the story runs, or as Kin
## Views on foot one per run, or last. Run under xvfb-run. God mode is on.

const FLAGS := {"dark": [], "lit": ["song_welcome"], "pink": ["bloom_pink"], "gold": ["bloom_gold"], "bloom": ["song_welcome", "bloom_pink"], "all": ["song_welcome", "bloom_gold"]}
const CHAINS := {"oruun": "open_song", "thessil": "first_bloom"}

var g: Node
var out := "/tmp/fermata"
var views: Array = []
var view: PackedStringArray
var frame := 0
var at := -1
var o := {}

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	views = Array(a.slice(1))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = at >= 0 and at > _last() - 14
	if frame < 40:
		return false
	if at < 0:
		if views.is_empty():
			return true
		view = str(views.pop_front()).split(":")
		_open()
		at = 0
	at += 1
	_hold()
	if at < _last():
		return false
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, "_".join(view).replace(",", "-")])
	at = -1
	return false

func _last() -> int:
	if view.is_empty():
		return 0
	return 240 if view[0] == "job" else 110 if view[0] in ["attune", "vigil"] else 60

func part(i: int, other: String) -> String:
	return str(view[i]) if view.size() > i else other

## A pilot both races call Partner.
func _partner():
	for r in g.kith.RACES:
		g.kith.did(r, str(g.kith.RACES[r].first))
		g.orgs.change(r, 500.0)
		g.kith.partner(r)
		for k in g.kith.waiting(r):
			g.kith.give(r, k)
	g.story.sync()

func _story(k: String, i: int):
	g.story.rec(k).step = i
	for list in [g.S.contracts.offers, g.S.contracts.active]:
		list.clear()
	g.story.sync()
	for x in g.S.contracts.offers.duplicate():
		if str(x.get("story", "")) == k:
			o = x
	print(k, " ", i, " ", o.get("cname", "?"), " ", g.economy.accept(int(o.get("id", -1))))

func _open():
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	g.guided.st().step = "done"
	g.S.unlocked = g.db.planets.size()
	for h in [3, 6]:
		g.S.hull_owned.append(h)
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	_partner()
	if view[0] in ["space", "deck"]:
		for f in FLAGS[part(1, "dark")]:
			g.story.st().flags[f] = true
	var wi: int = g.fermata.wi()
	g.rocks.ensure(wi)
	g.S.current = wi
	match view[0]:
		"space":
			g.S.player = g.fermata.pos() + Vector2(1500, 330)
		"deck", "visit":
			if view[0] == "visit":
				_story(part(1, "first_bloom"), int(part(2, "0")))
			g.exchange._swap(g.exchange.FERMATA, g.fermata.dock_opts().merged({"wi": wi}))
			var r = g.exchange.node
			var q := part(2 if view[0] == "deck" else 3, "28,24.6").split(",")
			r.player.p = r.at(r.fl, float(q[0]), float(q[1]))
			r.cam = r.player.p
		"attune", "vigil":
			_story("open_song", 0 if view[0] == "attune" else 3)
			g.S.player = g.fermata.pos() + Vector2(0, 900)
		"job":
			_story(part(1, "first_bloom"), int(part(2, "2")))
			g.S.current = int(o.planet)
			g.rebuild_all()
			var m: Dictionary = g.ground.active()
			if m.has("site_key"):
				g.sites.enter(str(m.site_key), 0, {})
			else:
				g.ground.board()
		"desk":
			var race := part(1, "oruun")
			if part(2, "") == "kin":
				g.story.rec(CHAINS[race]).opened = true
				g.story.rec(CHAINS[race]).closed = true
			g.exchange._swap(g.exchange.QUARTER, {"wi": wi})
			var r = g.exchange.node
			r.player.p = r.at(r.fl, 23.5 if race == "thessil" else 16.1, 4.6)
			r.cam = r.player.p
			var d = load("res://src/stations/kith_desk.gd").new(g, r, race)
			if part(2, "") == "kin":
				d.pick_tab("you")
			r.open_modal(d)
	if view[0] in ["space", "attune", "vigil"]:
		g.rebuild_all()

func _hold():
	match view[0]:
		"space":
			var z := float(part(2, "0.42"))
			g.zoom = z
			g.zoom_target = z
			g.S.velocity = Vector2.ZERO
			g.S.player = g.fermata.pos() + Vector2(1050, 560) * (0.42 / z if z > 0.42 else 1.0)
		"deck", "visit":
			var r = g.exchange.node
			var q := part(2 if view[0] == "deck" else 3, "28,24.6").split(",")
			r.player.p = r.at(r.fl, float(q[0]), float(q[1]))
		"attune":
			g.zoom = 1.0
			g.zoom_target = 1.0
			if o.has("spots"):
				g.S.velocity = Vector2.ZERO
				g.S.player = g.kjobs.next(o).p + Vector2(0, 40)
		"job":
			var sc = g.sites.scene() if g.ground.active().has("site_key") else null
			if at > 120 and sc != null and sc.get("map") != null:      # beside what you came for
				sc.player.p = sc.clear_spot(sc.objective.p + Vector2(0, 90)) if part(3, "") == "" else sc.map.focus + Vector2(float(part(3, "0,0").split(",")[0]), float(part(3, "0,0").split(",")[1]))
		"vigil":
			g.zoom = 0.9
			g.zoom_target = 0.9
			if o.has("site"):
				g.S.player = (o.site as Vector2) + Vector2(60, 160)
