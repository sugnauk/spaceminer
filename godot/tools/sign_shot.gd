extends SceneTree
## Dev tool: shops with their signs (stations/shop_signs.gd), anywhere.
##   xvfb-run -a godot --path godot -s res://tools/sign_shot.gd -- out_dir PLACE stop [stop ...]
## PLACE: a station's system key, den (Gallows Rock), quarter (the Oruun),
## ship:concord or base:vharr (a mothership or war base), lair:kitchens (a
## criminal base), or a site key such
## as city_terra or outpost_<planet>, or city_at_<system>. stop: a shop's zone id (guns, cafe),
## "all" for every shop there, ad_FRAME_N for the Nth advert in that frame
## (ad_news_0, ad_tag_3: art/adverts.gd), is_NAME for the nearest thing whose
## model or banner is called that (is_mural_ivy, is_shrine), wo_KIND a wonder
## (wo_orrery: art/wonders.gd; wo_ its first; PLACE,PLACE goes through several), sf_KIND a small find (art/small_finds.gd; BACK=5 in
## the environment is your fifth visit), ad0 or ad1 for a hung keepsake banner, or
## record the record that lies there (core/discs.gd), jb, jbplay or jbmenu the bar's jukebox
## at rest, playing or with its songs open (stations/jukebox.gd),
## ar_KIND an old machine or pool table (ar_swarm, ar_pool: arcade/spots.gd), x:y in tiles; add @0.5 to look from
## further away (or 1.6 from nearer), and ^ or v before it to stand north or south of the shop.
## At an outpost do_ACT_N is the Nth of those busy with that (dig, hammer, tend, reach, type,
## goods, drop, rest, door, guard: planets/town_day.gd), and #20 at the very end of a stop sets the clock to 20:00.
## pt_KIND_N is the Nth cat, dog, terrier, ox or hen there (onfoot/pets.gd), PET=1 with your hand on it.
## shelter is the animal shelter (stations/pet_shelter.gd), OPEN=cat or dog with its panel open.
## tank is the station's fish tank (stations/fish_tank.gd).
## fn_KIND_N is the Nth of what people do for pleasure (music, cards, paint, photo, ease, fix: onfoot/pastimes.gd) or
## of the children (ball, tag, hop, hand: planets/street_play.gd), PLAY=6 so many seconds into it.
## In the environment: DEEDS=song_home,boss:ivy,giant:stilt story flags, beaten
## bosses and giants, to see what they put on the walls (art/aftermath.gd); DRESS=ronin
## the armour you wear.
## us_vend_N, us_stall_N, us_sit_N: you at the Nth vending machine, food stall or seat (onfoot/everyday.gd),
## with what you bought there at your mouth; SIPS=0 for between two sips, HOLD=can what you have in a seat.
## NOHUD=1 hides the screen furniture, UP=3 looks three tiles further up on a deck and BENCH=1 prints how long a
## frame takes at each stop.

const Items := preload("res://src/stations/shop_items.gd")

var game: Node
var frame := 0
var bench := 0
var out := "/tmp"
var place := ""
var stops: Array = []
var places: PackedStringArray
var at := -1
var since := 0
var zoom0 := 0.0
var last_seat := {}
var hold_t := 0.0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	places = args[1].split(",")
	place = places[0]
	stops = Array(args.slice(2))
	root.size = Vector2i(320, 180)
	RenderingServer.render_loop_enabled = false       # nothing to see until the first stop
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func surface() -> bool:
	return place.begins_with("city_") or place.begins_with("outpost_")

func start():
	var g = game
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.ui.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	for d in OS.get_environment("DEEDS").split(",", false):
		if d.begins_with("boss:"):
			g.bosses.st().wins[d.trim_prefix("boss:")] = 1
		elif d.begins_with("giant:"):
			g.giants.st().kills[d.trim_prefix("giant:")] = 1
		else:
			g.story.st().flags[d] = true
	if OS.has_environment("BACK"):
		g.S.play_time = 1e6
		for p in load("res://src/art/small_finds.gd").OF:
			g.sites.st().back[p] = [int(OS.get_environment("BACK")) - 1, 0.0]
	for slot in ["helmet", "torso", "legs"] if OS.has_environment("DRESS") else []:
		g.personal.look()[slot] = OS.get_environment("DRESS")
	if place.begins_with("city_at_"):         # city_at_SYSTEM: that system's capital
		place = str(g.sites.capitals.city_site(g.db.system_by_key(place.trim_prefix("city_at_"))).key)
	if surface():
		var st: Dictionary = g.landing.st()
		st.site = place
		st.pad = g.landing.assign_pad(place)
		st.body = str(g.landing.site(place).body)
		if int(g.landing.site(place).get("si", -1)) >= 0:      # what it sells and sprays goes by where you are
			g.S.current = g.db.capital_planet(int(g.landing.site(place).si))
		g.landing.resumed = true
		g.sites.enter(place, int(st.pad), {"district": "port"})
		return
	if place.begins_with("lair:"):
		var o3: Dictionary = g.dens.dock_opts(place.get_slice(":", 1))
		g.S.current = int(o3.get("wi", g.S.current))
		g.exchange._swap(g.exchange.LAIR, o3)
		return
	if ":" in place:
		var m: Dictionary = g.mothers.by_id(place)
		g.S.current = int(m.wi)
		var o: Dictionary = g.mothers.dock_opts(place)
		o["wi"] = int(m.wi)
		g.exchange._swap(g.exchange.MOTHER, o)
		return
	if place == "den":
		g.S.current = g.db.capital_planet(g.db.system_by_key("outlaw_port"))
	elif place != "quarter":
		g.S.current = g.db.capital_planet(g.db.system_by_key(place))
	var wi: int = g.S.current
	var o2 := {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
	if place == "den":
		o2["style"] = "den"
	g.exchange._swap(g.exchange.DEN if place == "den" else g.exchange.QUARTER if place == "quarter" else g.exchange.hall_scene(o2), o2)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	Engine.time_scale = 10.0 if g.scenes.mode == "landing" else 1.0      # nobody wants to watch the way down here
	if g.scenes.mode == "landing" and is_instance_valid(g.scenes.mode_node):
		g.scenes.mode_node.visible = false
	if frame == 3:
		g.visible = false
	if frame == 20:
		start()
	var busy: bool = g.scenes.busy() if surface() else g.exchange.busy()
	if frame < 40 or busy:
		return false
	var room = g.scenes.mode_node if surface() else g.exchange.node
	if room == null or (surface() and room.get("view_rect") == null):      # still coming down
		return false
	if g.entrances.on():
		g.entrances.stop()             # a city's first sight would hold the camera
	if at < 0:
		RenderingServer.render_loop_enabled = true
		root.size = Vector2i(1600, 900) if OS.get_environment("TOUR_SMALL") in ["", "0"] else Vector2i(800, 520)
		zoom0 = float(room.zoom if surface() else room.ZOOM)
		if stops.has("all"):
			stops = []
			for z in Items.ZONES:
				if not spot(room, str(z.id)).is_empty():
					stops.append(str(z.id))
	else:
		since += 1
		if str(stops[at]).begins_with("us_"):
			room.everyday.have_t = hold_t
		if surface() and not room.terrain.ready_for(room.view_rect, room.vox.view_tan):
			since = 0
		if since < 8:
			return false
		if since < 28 and OS.has_environment("BENCH"):
			bench = Time.get_ticks_usec() if since == 8 else bench
			return false
		if OS.has_environment("BENCH"):
			print("%s: %.0f ms a frame, %d models" % [stops[at], (Time.get_ticks_usec() - bench) / 20000.0, room.vox.drawn])
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, place.replace(":", "_"), str(stops[at]).replace(":", "_")])
	at += 1
	since = 0
	if at >= stops.size() and places.size() > 1:
		places.remove_at(0)
		place = places[0]
		at = -1
		if g.exchange.node != null:
			g.exchange._unmount()
		start()
		return false
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var s := str(stops[at])
	if "#" in s and room.get("day") != null:
		game.S.play_time = fposmod(float(s.get_slice("#", 1)) - game.routines.FIRST, 24.0) * game.routines.HOUR
		room.day.settle()
		if room.get("pets") != null:
			room.pets.step(0.05)           # with their owners, wherever those are now
	if "#" in s and room.get("fun") != null:
		if room.get("day") == null:
			game.S.play_time = fposmod(float(s.get_slice("#", 1)) - game.routines.FIRST, 24.0) * game.routines.HOUR
		room.fun.settle()
	s = s.get_slice("#", 0)
	var k := float(s.get_slice("@", 1)) if "@" in s else 1.0
	s = s.get_slice("@", 0)
	var side := s.left(1) if s.left(1) in ["^", "v"] else ""
	s = s.trim_prefix(side)
	if side == "" and s.begins_with("wo_"):
		side = "v"
	var q: Array = spot(room, s)
	if q.is_empty():
		print("no such place: ", s)
		return false
	var r: Rect2 = q[1]
	var p := Vector2(r.get_center().x, r.position.y - 26.0 if side == "^" else r.end.y + 30.0 if side == "v" else r.position.y + r.size.y * 0.6)
	if not surface() and int(q[0]) != room.fl:
		room.enter_floor(int(q[0]))
	room.player.p = room._free_spot(p) if surface() else p
	if s.begins_with("pt_") and OS.has_environment("PET"):
		var a: Dictionary = room.pets.list.filter(func(q): return q.kind == s.get_slice("_", 1))[int(s.get_slice("_", 2))]
		room.player.p = a.p + Vector2(17, 5)
		room.player.moving = false
		room.pets.pet(a)
		room.pets.hand.t = 99.0
		a.petted = 99.0
	room.cam = room.player.p
	if s.begins_with("jb"):
		room.player.p = room.jukebox.p + Vector2(0 if s.begins_with("jbmenu") else -24, 17)
		room.player.face = -PI * 0.3
		game.S.credits = 1e6
		room.jukebox.stop()
		if s.begins_with("jbplay") or s.begins_with("jbmenu"):
			room.jukebox.play(room.jukebox.songs[0])
		if s.begins_with("jbmenu"):
			room.update_near()
			room.interact()
	if s.begins_with("us_"):
		var e = room.everyday
		e.rise()
		e.have = ""
		if s.begins_with("us_sit"):
			e.sit({"p": r.position, "face": PI * 0.5 if last_seat.is_empty() else last_seat.face, "up": 0.0 if last_seat.is_empty() else last_seat.get("up", 0.0)})
			e.have = "vx_act_" + OS.get_environment("HOLD") if OS.has_environment("HOLD") else ""
		else:
			game.S.credits = 1e6
			room.player.p = r.position
			var th: Dictionary = e.near()
			print("%s: %s, %s" % [s, e.title(th), e.what(th)])
			e.use(th)
		hold_t = e.BEAT * 2.0 - (2.4 if OS.get_environment("SIPS") == "0" else 0.6)
		room.cam = room.player.p
	if s.begins_with("fn_"):
		room.view_rect = Rect2(room.cam - Vector2(300, 200), Vector2(600, 400))
		for i in range(int(float(OS.get_environment("PLAY")) * 30.0) if OS.has_environment("PLAY") else 90):
			room.t += 1.0 / 30.0
			room.fun.step(1.0 / 30.0)
	if surface():
		room.zoom = zoom0 * k
		room.hud.visible = not OS.has_environment("NOHUD")
		game.foot_map.visible = room.hud.visible
		room._process(0.0)
	else:
		room.ZOOM = zoom0 * k
		if OS.has_environment("NOHUD"):
			room.panel.visible = false
			game.ui.visible = false
			game.foot_map.visible = false
		if OS.has_environment("UP"):
			room.cam_rate = 0.0
			room.cam.y -= float(OS.get_environment("UP")) * room.T
	return false

## [floor, the shop's floor] for a stop, or [] if there is none here.
func spot(room, s: String) -> Array:
	if s.begins_with("ar_"):          # an old machine or a pool table (arcade/spots.gd)
		for a in room.games.list if room.games != null else []:
			if a.kind == s.trim_prefix("ar_"):
				return [0, Rect2(a.p + (Vector2(-18, 34) if a.kind == "pool" else Vector2(34, 0) if a.kind == "haul" else Vector2(26, 14)), Vector2.ZERO)]
		return []
	if s.begins_with("jb"):
		return [0, Rect2(room.jukebox.p + (Vector2(0, 17) if s.begins_with("jbmenu") else Vector2(-40, -30)), Vector2.ZERO)] if room.jukebox != null else []
	if s.begins_with("us_"):
		if room.everyday.things.is_empty() and room.everyday.benches.is_empty():
			room.everyday._look()
		var l: Array = room.everyday.things.filter(func(a): return a.what == s.get_slice("_", 1))
		if s.begins_with("us_sit"):
			l = room.everyday.benches if surface() else room.spots[0].filter(func(a): return a.kind == "sit" and a.taken == null)
		print("%s: %d" % [s, l.size()])
		if l.is_empty():
			return []
		var a: Dictionary = l[int(s.get_slice("_", 2)) % l.size()]
		last_seat = a
		return [0, Rect2(a.get("at", a.p), Vector2.ZERO)]
	if s.begins_with("do_"):
		var l: Array = room.npcs.filter(func(n): return n.has("rt") and str(n.rt.act) == s.get_slice("_", 1) and str(n.rt.at) != "home")
		print("%s: %d people, %s" % [s, l.size(), room.npcs.filter(func(n): return n.has("rt")).map(func(n): return n.rt.act)])
		return [0, Rect2(l[int(s.get_slice("_", 2)) % l.size()].p + Vector2(20, 30), Vector2.ZERO)] if not l.is_empty() else []
	if s.begins_with("fn_"):
		var kind := s.get_slice("_", 1)
		var l: Array = []
		if room.get("fun") != null:
			l = room.fun.list.filter(func(e): return e.kind == kind)
			if room.fun.get("games") != null:
				l += room.fun.games.filter(func(e): return e.game == kind) + (room.fun.hands.map(func(h): return h.kid) if kind == "hand" else [])
		print("%s: %d at %s" % [s, l.size(), l.map(func(e): return (e.p / room.T).round())])
		if l.is_empty():
			return []
		var e: Dictionary = l[int(s.get_slice("_", 2)) % l.size()]
		return [int(e.get("fl", 0)), Rect2(e.p + Vector2(0, 58), Vector2.ZERO)]
	if s.begins_with("pt_"):
		var l: Array = room.pets.list.filter(func(a): return a.kind == s.get_slice("_", 1) or a.kind + "@" + a.pose == s.get_slice("_", 1)) if room.pets != null else []
		print("%s: %s" % [s, l.map(func(a): return [a.nm, a.pose, a.get("fl", 0), (a.p / room.T).round()])])
		if l.is_empty():
			return []
		var a: Dictionary = l[int(s.get_slice("_", 2)) % l.size()]
		return [int(a.get("fl", 0)), Rect2(a.p + Vector2(34, 22), Vector2.ZERO)]
	if s == "shelter":                # the animal shelter (stations/pet_shelter.gd)
		if room.get("shelter") == null:
			return []
		if OS.has_environment("OPEN"):
			room.shelter.open()
			room.modal.pick_tab(OS.get_environment("OPEN"))
		print("shelter at tile %s" % (room.shelter.p / room.T))
		return [0, Rect2(room.shelter.front() + Vector2(0, 8), Vector2.ZERO)]
	if s == "tank":                   # the fish tank (stations/fish_tank.gd), once its fish have spread out
		if room.get("tank") == null:
			return []
		for i in range(410):
			room.tank.step(1.0 / 20.0)
		print("tank at tile %s" % (room.tank.p / room.T))
		return [0, Rect2(room.tank.front() + Vector2(0, 8), Vector2.ZERO)]
	if s.begins_with("wo_"):
		for a in room.map.get("wonders", []) if surface() else room.wonders.list:
			if str(a.kind) == s.trim_prefix("wo_") or s == "wo_":
				var out_ := 0.0
				for r in load("res://src/art/wonders.gd").solids(a):
					out_ = maxf(out_, (r as Rect2).end.y - a.p.y)
				print("%s at tile %s" % [a.kind, (a.p as Vector2) / room.T])
				return [0, Rect2(a.p - Vector2(30, out_), Vector2(0, out_ * 2.0))]
		return []
	if s == "record":                 # the one lying here (core/discs.gd)
		return [0, Rect2(room.record.p + Vector2(-26, 14), Vector2.ZERO)] if not room.record.is_empty() else []
	if s.begins_with("sf_"):
		for a in room.small if surface() else room.wonders.small:
			if str(a.kind) == s.trim_prefix("sf_"):
				return [0, Rect2(a.p + Vector2(-40, 0), Vector2.ZERO)]
		return []
	if s.begins_with("is_"):
		var best: Array = []
		for f in range(1 if surface() else room.FLOORS.size()):
			for pr in room.props if surface() else room.props[f]:
				if str(pr[0]).contains(s.trim_prefix("is_")) and (best.is_empty() or (pr[1] as Vector2).distance_to(room.player.p) < (best[1] as Rect2).position.distance_to(room.player.p)):
					best = [f, Rect2(pr[1] + Vector2(0, 44), Vector2.ZERO)]
		return best
	if s.begins_with("ad_"):
		var want := int(s.get_slice("_", 2))
		for f in range(1 if surface() else room.FLOORS.size()):
			for pr in room.props if surface() else room.props[f]:
				if str(pr[0]).contains("#" + s.get_slice("_", 1)) or str(pr[0]) == "vx_" + s.rsplit("_", true, 1)[0]:
					if want == 0:
						return [f, Rect2(pr[1] + Vector2(0, 40), Vector2.ZERO)]
					want -= 1
		return []
	if ":" in s:
		var t := s.split(":")
		var c: Vector2 = Vector2(float(t[0]), float(t[1])) * room.T
		return [room.fl if not surface() else 0, Rect2(c, Vector2.ZERO)]
	if s.begins_with("ad") and s.substr(2).is_valid_int():      # ad0, ad1: a banner (station_ads.gd)
		var i := int(s.substr(2))
		return [int(room.ads.hung[i].fl), Rect2(room.ads.hung[i].p + Vector2(0, 40), Vector2.ZERO)] if i < room.ads.hung.size() else []
	var z := Items.zone_index(s)
	if surface():
		for k in room.kiosks:
			if (str(k.get("zone", "")) == s or str(k.kind) == s) and k.has("room"):
				return [0, k.room]
		return []
	if z < 0 or not room.zone_open(z) or room.zone_floor(z) < 0:
		return []
	return [room.zone_floor(z), room.shop_rect(z)]
