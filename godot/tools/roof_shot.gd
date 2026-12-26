extends SceneTree
## Dev tool: the rooftops and the after-hours floor (planets/rooftops.gd,
## after_hours.gd), staged and saved as screenshots. Run under xvfb-run:
##   godot --path godot --fixed-fps 20 -s res://tools/roof_shot.gd -- out_dir CITY sv weather seed[:map] spot [spot ...] [bench]
## CITY is a capital's shape (city_form.gd); sv a variation (gang, bounty,
## jammers, home, works, records, tally); weather clear, rain or fog. Spots:
##   all       the whole map, small
##   0 .. 10   on that roof (or in that room)
##   plank     by a plank, one foe on it        kick     as it falls
##   car       half way over in the cable car   tower    in a searchlight
##   leader    the last roof                    run      the ship warming up
##   prize     at the safe or the table         police   the lift doors opening
## "bench" prints what a frame costs the game.
const FORM := preload("res://src/planets/city_form.gd")
const HOLD := 34
var game: Node
var out := "/tmp"
var a: PackedStringArray
var spots: Array = []
var bench := false
var clean := false              # no menus or readouts over the picture
var frame := 0
var at := -1
var since := 0
var sc = null
var us := 0.0
var n := 0

func _initialize():
	a = OS.get_cmdline_user_args()
	out = a[0]
	for x in a.slice(5):
		if x == "clean":
			clean = true
		elif x == "bench":
			bench = true
		else:
			spots.append(x)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame < 10 or g.scenes.busy():
		return false
	if sc == null:
		if g.scenes.in_mode() and g.scenes.mode in ["roofs", "afterhours"]:
			sc = g.scenes.mode_node
			at = 0
		elif g.scenes.in_mode():
			g.scenes.exit({})
		else:
			_enter()
		return false
	sc.hud.visible = not clean
	if clean:
		for l in root.find_children("*", "CanvasLayer", true, false):
			if l.get_script() != null and str(l.get_script().resource_path).begins_with("res://src/ui/"):
				l.offset.x = 9000.0
	RenderingServer.viewport_set_active(root.get_viewport_rid(), since >= HOLD - 4)
	since += 1
	if since == 1:
		_set_up(spots[at])
	sc.player.hp = 9999.0
	if bench and since > 12:
		us += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n += 1
	if since < HOLD:
		return false
	if bench:
		print("%s: %.1f ms of game code a frame, %d quads, %d enemies" % [spots[at], us / n, sc.vox.drawn, sc.enemies.size()])
	root.get_texture().get_image().save_png("%s/%s_%s_%s%s.png" % [out, a[1], a[2], spots[at], "_map2" if sc.second() else ""])
	at += 1
	since = 0
	us = 0.0
	n = 0
	if at >= spots.size():
		OS.kill(OS.get_process_id())
		return true
	return false

func _enter():
	var g = game
	g.ui.menu = false
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.current = 0
	var si: Dictionary = {}
	for x in g.sites.all():
		if str(x.kind) == "city" and FORM.form_of(x) == a[1]:
			si = x
			break
	var ty := "afterhours" if a[2] in ["home", "works", "records", "tally"] else "rooftop"
	var m: Dictionary = g.ground.street_offer(0, 1, ty)
	m.merge({"site_key": si.key, "site": si.name, "wi": g.sites.planet_of(si), "tier": 2, "seed": int(a[4].get_slice(":", 0)), "map": int(a[4].get_slice(":", 1)) if ":" in a[4] else 0, "sv": a[2], "weather": a[3]}, true)
	m.erase("dil")
	g.S.current = int(m.wi)
	g.ground.st().active = m
	g.ground.ensure_mode()
	g.scenes.enter("afterhours" if ty == "afterhours" else "roofs", {"mission": m, "site_key": si.key, "way": "roof"})

func _go(p: Vector2, look := Vector2.INF):
	sc.player.p = sc.clear_spot(p)
	sc.cam = sc.player.p
	if look != Vector2.INF:
		sc.aim = (look - sc.player.p).normalized()

func _set_up(spot: String):
	sc.overview = 0.0
	match spot:
		"all":
			sc.overview = 0.14 if sc.second() else 0.17
		"plank":
			var pl = sc.planks[1]
			_go(pl.ends[0] + Vector2(-40, 10), pl.ends[1])
			sc.enemies[0].p = (pl.ends[0] + pl.ends[1]) * 0.5
		"kick":
			var pl = sc.planks[1]
			_go(pl.ends[0] + Vector2(-30, 0), pl.ends[1])
			sc.enemies[1].p = (pl.ends[0] + pl.ends[1]) * 0.5
			sc.kick(pl)
			since = HOLD - 8
		"car":
			sc.car.on = true
			sc.car.to = 1.0
			sc.car.k = 0.35
			sc.cam = sc.car_at()
		"tower":
			var tw = sc.towers[0]
			_go(sc.pool_at(tw))
		"leader":
			_go(sc.leader.p + Vector2(10, 90), sc.leader.p)
		"run":
			_go(sc.leader.p + Vector2(10, 90), sc.leader.p)
			sc.leader.hp = 10.0
		"police":
			_go(sc.way_out[2].p + Vector2(-60, -60), sc.way_out[2].p)
			sc.raise_alarm()
			sc.police_t = 1.0
		"prize":
			_go(sc.objective.p + Vector2(0, 40), sc.objective.p)
		_:
			var i := int(spot)
			_go(sc.room_centre(i) + Vector2(0, 50))
