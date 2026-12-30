extends SceneTree
## Dev tool: what the game shows you of a train or tram: the card at the stop,
## the stop picker and the strip over the ride. Run under xvfb-run.
##   godot --path godot --fixed-fps 60 -s res://tools/transit_shot.gd -- out_dir concord_prime|clan_hold|city_terra... [phone]
## concord_prime, free_port and kepler have a tube, other stations trams, city_* a mag-train.

var out := ""
var key := ""
var phone := false
var g
var frame := 0
var since := 0
var step := 0
var room = null
var city := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	key = args[1]
	phone = args.has("phone")
	city = key.begins_with("city_")
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _save(nm: String):
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, key, nm])
	print("saved ", key, " ", nm)

func _enter():
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	if city:
		var st: Dictionary = g.landing.st()
		st.site = key
		st.pad = g.landing.assign_pad(key)
		st.body = str(g.landing.site(key).body)
		g.landing.resumed = true
		g.sites.enter(key, int(st.pad), {"district": "port"})
	else:
		var wi: int = g.db.capital_planet(g.db.system_by_key(key))
		g.S.current = wi
		g.exchange._swap(g.exchange.hall_scene({"wi": wi}), {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))})

## A real click, or tap, on the train.
func _press():
	var c = room._train("port") if city else room.trams[0].car
	var p: Vector2 = c.p - c.along() * 45.0          # clear of the card
	var e: InputEvent = InputEventScreenTouch.new() if phone else InputEventMouseButton.new()
	if not phone:
		e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = room.get_viewport().get_final_transform() * (room.world.position + (p - Vector2(0, (c.z + 20.0) * room.vox.view_tan)) * room.world.scale)
	root.push_input(e)

func _riding() -> bool:
	return not room.ride.is_empty() if city else room.riding >= 0

func _far(k := 0.45) -> bool:
	if city:
		return room._train(room.ride.at).riding() and float(room.ride.t) > float(room.ride.dur) * k
	if room.has_method("ride_tube"):
		return not room.trip.is_empty() and float(room.trip.t) > float(room.trip.T) * k
	return room.trams[room.riding].car.riding() and room.ride_t > k

func _process(_dt: float) -> bool:
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame == 20:
		_enter()
	if city and g.entrances.on():
		g.entrances.skip()
	if frame < 34 or (g.scenes.busy() if city else g.exchange.busy()):
		return false
	room = g.sites.scene() if city else g.exchange.node
	if room == null:
		return false
	g.entrances.stop()
	since += 1
	# only draw what is pictured and the frames before it (needs --fixed-fps)
	RenderingServer.render_loop_enabled = step < 3 and since > 25 or step == 3 and _riding() and _far(0.38)
	match step:
		0:
			if since < 3:
				return false
			if phone:
				g.set_touch(true)
			root.size = Vector2i(1688, 780) if phone else Vector2i(1600, 900)
			if city:
				room.player.p = room._train("port").front(0.0) + Vector2(40, 16)
			else:
				for c in room.bank.cars:
					c.rest()
				room.player.p = room.stops[0].p + Vector2(10, 10)
				if room.has_method("ride_tube"):
					room.trams[0].at = room.stop_at(0)
					room.mode = "stand"
				else:
					room.trams[0].at = room.trams[0].lo
				room.trams[0].wait = 9.0
				room._place_tram(room.trams[0])
			room.cam = room.player.p
			_next()
		1:
			if since > 45:
				_save("stop")
				_press()
				if room.modal == null and not _riding():
					print("the press did nothing")
					room.interact()
				_next()
		2:
			if room.modal == null:               # no picker here: you are on your way
				_next()
			elif since > 45:
				_save("pick")
				room.modal.ride(room.modal.rows.size() - 1 if not (room.modal.rows[-1].here or room.modal.rows[-1].get("shut", "")) else 1)
				_next()
		3:
			if not _riding() or since > 4000:
				print("no ride")
				OS.kill(OS.get_process_id())
				return true
			if _far():
				_save("ride")
				OS.kill(OS.get_process_id())
				return true
	return false

func _next():
	step += 1
	since = 0
