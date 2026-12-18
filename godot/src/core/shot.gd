extends Node
## Developer screenshot capture for the visual review loop:
##   -- --shot out.png [--shot-delay 3.0] [--shot-zooms 0.5,1,2]
## Waits, saves one PNG per zoom (suffix _z<zoom>) and quits.

var g
var path := ""
var delay := 3.0
var zooms: Array = []

func _init(game, p: String):
	g = game
	path = p
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--shot-delay":
			delay = float(args[i + 1])
		if args[i] == "--shot-zooms":
			for z in args[i + 1].split(","):
				zooms.append(float(z))

func _ready():
	if "--nohud" in OS.get_cmdline_user_args():
		g.ui.visible = false
		g.rewards.visible = false
	var args := OS.get_cmdline_user_args()
	if "--shot-planet" in args:
		# dev: park the camera over the planet's centre (planet beauty shots)
		var c: Vector2 = g.rocks.ring(int(g.S.current)).c
		var off := Vector2.ZERO
		for i in range(args.size() - 1):
			if args[i] == "--shot-offset":
				var xy: PackedStringArray = args[i + 1].split(",")
				off = Vector2(float(xy[0]), float(xy[1]))
		g.S.player = c + off
		g.S.velocity = Vector2.ZERO
		if g.camera != null:
			g.camera.position = c + off
	if "--shot-scrape" in args:
		# dev: a derelict hulk with a third of its hull scraped off, and a
		# scanner ping going out (v0.81)
		_scrape_scene()
	for i in range(args.size() - 1):
		if args[i] == "--shot-credits":
			g.S.credits = float(args[i + 1])
	await get_tree().create_timer(delay).timeout
	for i in range(args.size() - 1):
		if args[i] == "--shot-near":
			# dev: stand at display N inside the exchange (or "door")
			for room in _rooms(g):
				if args[i + 1] == "door":
					room.player.p = room.door + Vector2(0, 12)
				else:
					var d: Dictionary = room.displays[int(args[i + 1]) % room.displays.size()]
					room.player.p = d.p + Vector2(0, 14)
			await get_tree().create_timer(1.0).timeout
	for i in range(args.size() - 1):
		if args[i] == "--shot-stand":
			# dev: stand at a street display stand N (surface.gd, v0.85)
			var sc2 = g.scenes.mode_node if g.get("scenes") != null else null
			if sc2 != null and sc2.get("stands") != null and not sc2.stands.is_empty():
				sc2.player.p = sc2.stands[int(args[i + 1]) % sc2.stands.size()].p + Vector2(0, 16)
			await get_tree().create_timer(1.0).timeout
		if args[i] == "--shot-lift":
			# dev: open the exchange lift's floor picker (v0.87)
			var ex = g.get("exchange")
			var rm = ex.get("node") if ex != null else null
			if rm != null and rm.has_method("open_lift"):
				rm.open_lift()
			await get_tree().create_timer(1.0).timeout
		if args[i] == "--shot-shop":
			# dev: open a shop counter (city_shop.gd) on the surface you're on
			var sc = g.scenes.mode_node if g.get("scenes") != null else null
			if sc != null and sc.has_method("open_shop"):
				sc.open_shop(args[i + 1])
			await get_tree().create_timer(1.0).timeout
	for i in range(args.size() - 1):
		if args[i] == "--shot-photo" and g.photo != null:
			# dev: photo mode with a camera preset (-- --shot-photo eclipse
			# [--shot-cam pitch,roll] [--shot-sun angle,height] [--shot-panel])
			g.ui.visible = true
			g.rewards.visible = true
			while g.ui.blocking() and g.ui.modal != null and g.ui.modal.visible:
				g.ui.modal.hide()
			if g.photo.enter():
				for k in range(g.photo.PRESETS.size()):
					if str(g.photo.PRESETS[k][0]) == args[i + 1]:
						g.photo.apply_preset(k)
				for j in range(args.size() - 1):
					var xy: PackedStringArray = args[j + 1].split(",")
					if args[j] == "--shot-cam" and xy.size() == 2:
						g.photo.turn_camera(float(xy[0]) - g.photo.pitch, float(xy[1]) - g.photo.roll)
					if args[j] == "--shot-sun" and xy.size() == 2:
						g.photo.set_sun(float(xy[0]), float(xy[1]))
				if not "--shot-panel" in args:
					g.photo.panel_on = false
					g.photo._show_panel()
					g.photo.hint.visible = false
			await get_tree().create_timer(1.0).timeout
	for i in range(args.size() - 1):
		if args[i] == "--shot-route" and g.get("area_map") != null:
			# dev: a route to a named place on the area map (v0.55), e.g.
			# -- --concourse --shot-route Ironhide [--shot-open area]
			var info: Dictionary = g.area_map.current()
			for fi in range((info.get("floors", []) as Array).size()):
				for p in g.area_map.places(info, fi):
					if str(p.name).to_lower().begins_with(args[i + 1].to_lower()) and g.area_map.dest.is_empty():
						g.area_map.set_dest(info, fi, p.p, str(p.name))
			if g.area_map.dest.is_empty():
				print("shot-route: no place called ", args[i + 1])
			await get_tree().create_timer(0.5).timeout
		if args[i] == "--shot-open":
			# dev: open a Wristlink page once the scene is up (--open fires too early)
			for j in range(args.size() - 1):
				if args[j] == "--shot-floor" and g.get("area_map") != null:
					g.area_map.view_venue = str(g.area_map.current().get("venue", ""))
					g.area_map.view_floor = int(args[j + 1])
			g.ui.open(args[i + 1])
			await get_tree().create_timer(1.0).timeout
	if zooms.is_empty():
		await _grab(path)
	else:
		for z in zooms:
			g.zoom = z
			g.zoom_target = z
			# the camera only eases while the sim runs; a blocking window
			# (the away report) would leave it at the old zoom
			if g.camera != null:
				for k in range(40):
					g.update_camera(0.1, Vector2.ZERO)
			await get_tree().create_timer(1.2).timeout
			await _grab(path.get_basename() + "_z" + str(z) + ".png")
	get_tree().quit()

func _grab(p: String):
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(p)
	if "--shot-breakdown" in OS.get_cmdline_user_args():
		await _breakdown()
	print("shot: ", p, " draw calls: ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" objects: ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		" voxel quads: ", g.vworld.layer.drawn if g.vworld else 0, " texture switches: ", g.vworld.layer.switches if g.vworld else 0, " unique: ", g.vworld.layer.unique if g.vworld else 0)

## Dev (--shot-breakdown): draw calls saved by hiding each canvas node in turn.
func _breakdown():
	var base := _calls()
	var nodes: Array = []
	for c in get_tree().root.get_children():
		nodes.append(c)
		for cc in c.get_children():
			nodes.append(cc)
			for ccc in cc.get_children():
				nodes.append(ccc)
	for n in nodes:
		if not (n is CanvasItem or n is CanvasLayer) or not n.visible:
			continue
		n.visible = false
		var c := await _calls_after()
		n.visible = true
		await _calls_after()
		if base - c > 5:
			print("  hide ", n.get_path(), " (", n.get_class(), " ", n.get_script().resource_path if n.get_script() else "", "): -", base - c, " draw calls")

func _calls() -> float:
	return Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)

func _calls_after() -> float:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return _calls()

func _rooms(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if "displays" in c and "player" in c:
			out.append(c)
		out.append_array(_rooms(c))
	return out

func _scrape_scene():
	var sv = g.salvage
	for wi in range(g.db.home_planets):
		for st in g.universe.sites(wi):
			if str(st.kind) != "derelict":
				continue
			g.travel(wi)
			var h: Dictionary = sv.hulk(str(st.id))
			var b: Dictionary = sv.blocks(str(h.model))
			var me: Vector2 = h.p + Vector2(float(b.w) * 0.75 + 40.0, -30.0)
			var n := int(b.list.size() * 0.35)
			for k in range(n):
				sv.scrape(h, sv.nearest_block(h, me))
			g.S.player = me
			g.S.velocity = Vector2.ZERO
			if g.camera != null:
				g.camera.position = h.p
			g.explore.ping_cd = 0.0
			g.explore.ping()
			return
