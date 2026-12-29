extends SceneTree
## Dev tool: stills of the places bosses live (careers/haunts.gd). Under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/home_shot.gd -- out_dir <what,what...> [px wide]
## what: key[:after][@x:y][/hour], for a home on the ground x:y a point of its
## field (0..1, where you stand), for one in space units from its middle.
## stilt:wake@0.4:0.7 shoots it awake first. ivy:in, ivy:after:in: inside an
## outlaw's place, x:y in tiles from the middle of their room (malo: of his camp).
## A picture each, numbered. A + after the key hides the screen's texts.

var g
var out := ""
var todo: Array = []
var frame := 0
var n := 0
var cur := ""
var sc
var from := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	todo = Array(a[1].split(","))
	var px := int(a[2]) if a.size() > 2 else 1600
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(px, px * 9 / 16)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _where(def: Vector2) -> Vector2:
	if not cur.contains("@"):
		return def
	var q := cur.get_slice("@", 1).get_slice("/", 0)
	return Vector2(float(q.get_slice(":", 0)), float(q.get_slice(":", 1)))

func _begin():
	if g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "sparrow":
			g.S.hull_id = i
	g.S.unlocked = g.db.planets.size()            # nobody is at home on a planet you can't reach yet
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.rebuild_all()
	g.ship.compute()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	g.settings["ui_v192_card"] = true
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	var hour := float(cur.get_slice("/", 1)) if cur.contains("/") else 11.0
	g.S.play_time = fposmod(hour - g.routines.FIRST, 24.0) * g.routines.HOUR
	g.ui.visible = true
	g.comms.visible = true
	g.settings["foot_map"] = not cur.contains("+")
	var key := cur.get_slice("@", 0).get_slice("/", 0).get_slice(":", 0).trim_suffix("+")
	g.S.current = g.haunts.planet(key)
	if cur.contains(":after"):
		g.haunts.beat(key)
	if g.haunts.on_ground(key):
		g.sites.enter(str(g.haunts.HOMES[key].site), 0, {})
	else:
		g.haunts.find(key)
		g.S.player = g.haunts.spot(key) + _where(Vector2(0, 260))
		g.S.velocity = Vector2.ZERO
		g.camera.position = g.S.player
		if cur.contains(":in"):
			g.holds.go_in(key)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 40:
		return false
	if cur == "":
		if todo.is_empty():
			return true
		cur = todo.pop_front()
		sc = null
		_begin()
		from = frame
		return false
	var k := frame - from
	if g.entrances.on():                          # no film of the war base in the way
		g.entrances.stop()
	var last := 520 if cur.contains(":wake") else 460
	# only the frames before each picture are drawn: it needs --fixed-fps 60
	RenderingServer.render_loop_enabled = k > last - 8
	if g.scenes.in_mode() and sc == null and k > 5 and g.scenes.mode_node.get("home_folk") != null or sc == null and cur.contains(":in") and k > 60 and g.scenes.in_mode():
		sc = g.scenes.mode_node
		var mid: Vector2 = sc.duel.box.get_center() if cur.contains(":in") else (Vector2(sc.map.camp.position) + Vector2(sc.map.camp.size) * 0.5) * 24.0
		if sc.get("pfly") != null:
			sc.pfly = null
			sc._dev_storm = 0.0
		sc.player.p = sc.clear_spot(mid + _where(Vector2(0, 2)) * 24.0)
		sc.cam = sc.player.p
	if g.scenes.in_mode() and sc == null and g.sites.scene() != null and g.sites.scene().giant != null and k > 5:
		sc = g.sites.scene()
		sc.pfly = null
		sc._dev_storm = 0.0
		sc.player.p = sc.clear_spot(sc.giant.field.position + sc.giant.field.size * _where(Vector2(0.4, 0.86)))
		sc.cam = sc.player.p
		if cur.contains(":wake"):
			sc.giant.shot({"p": sc.giant.beast.p + Vector2(0, 100), "life": 1.0, "dmg": 10.0}, sc.giant.beast.p)
	if k == last - 12 and g.ui.get("notes") != null:
		g.ui.notes.visible = false
	if k == last - 12 and cur.contains("+"):       # ivy+: nothing over the picture
		g.ui.visible = false
		g.comms.visible = false
		if g.scenes.in_mode() and g.scenes.mode_node.get("hud") != null:
			g.scenes.mode_node.hud.visible = false
	if k > last:
		root.get_texture().get_image().save_png("%s/%d.png" % [out, n])
		n += 1
		print("home still ", cur, " ", Time.get_ticks_msec())
		cur = ""
		RenderingServer.render_loop_enabled = false
		if g.scenes.in_mode():
			g.scenes._unmount()
	return false
