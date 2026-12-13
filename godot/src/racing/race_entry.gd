extends RefCounted
## Way in and out of drone racing. Racing is a separate mode scene
## (race_view.gd) shown through the scene and transition layer
## (g.scenes, scenes.gd from stage 6): it loads behind the drone uplink
## sequence below and is freed on exit, while the simulation keeps the
## economy, fleets and factions running.

const RaceSim = preload("res://src/racing/race_sim.gd")
const SCENE := "res://src/racing/race_view.gd"
const SCENE_3D := "res://src/racing/race_view3d.gd"

## The transition layer: the stage 6 one if present, else the stand-in.
static func hub(g):
	var h = g.scenes
	if not h.modes.has("race"):
		h.register_sequence("uplink", Uplink.new())
		h.register_mode("race", {"scene": SCENE, "sequence": "uplink", "exit_sequence": "uplink", "keep_sim": true})
	return h

## Launch your drone into a race. Returns "" or why it can't start.
static func start(g) -> String:
	var lock: String = RaceSim.entry_lock(g.S)
	if lock != "":
		return lock
	# a station event: you sign up at a station's race office
	if g.get("fuel") != null and not g.fuel.at_station():
		return "Races start from a station: dock first"
	var h = hub(g)
	if h.busy() or h.in_mode():
		return "A transition is already running"
	# racing is a 3D station event (the classic 2D view was retired in v0.22)
	h.modes.race.scene = SCENE_3D
	load(SCENE_3D).prefetch()
	if not h.enter("race", {"label": RaceSim.COURSE_NAME.to_upper(), "sub": "Drone uplink"}):
		return "Couldn't open the race"
	RaceSim.pay_fee(g.S)
	return ""

static func leave(g, crashed := false) -> bool:
	var h = hub(g)
	var opts := {"crashed": crashed, "exit_label": "SIGNAL LOST" if crashed else "UPLINK RELEASED",
		"exit_sub": "Drone destroyed. Nobody aboard." if crashed else "Back at the helm"}
	if h.has_method("exit"):
		return h.exit(opts)
	return false

static func racing(g) -> bool:
	var h = g.scenes
	return h != null and h.in_mode() and str(h.mode) == "race"

# ------------------------------------------------------------- uplink sequence

## Drone uplink handshake: the view tears into signal static while the link
## to the racing drone is negotiated, then the drone's camera feed resolves.
## A/D (or the stick) tune the carrier: keep the needle on the peak and the
## static clears faster and the handshake log reads LOCKED. If the race is
## still loading at the midpoint the static simply keeps playing. On the way
## out the feed degrades (or tears apart after a crash) and the belt returns.
class Uplink extends RefCounted:
	var duration := 2.2
	var needle := 0.0
	var drift := 0.0

	func input(tr: Dictionary, dir: Vector2, dt: float):
		drift += dt
		var target := sin(drift * 1.7) * 0.6 + sin(drift * 3.1) * 0.25
		needle = clampf(needle + dir.x * 1.6 * dt, -1.0, 1.0)
		tr.carrier = target
		tr.needle = needle

	func draw(ci: Control, k: float, tr: Dictionary):
		var size := ci.size
		var opts: Dictionary = tr.get("opts", {})
		var exiting: bool = opts.get("exiting", false) or tr.get("exiting", false)
		var crashed: bool = opts.get("crashed", false)
		var t := float(tr.t) + float(tr.get("hold", 0.0))
		var lock := 1.0 - clampf(absf(float(tr.get("needle", 0.0)) - float(tr.get("carrier", 0.0))) * 2.0, 0.0, 1.0)
		# static density: rises to a full veil at the swap, then clears
		var veil := clampf(1.0 - absf(k - 0.5) / 0.32, 0.0, 1.0)
		var dens := veil * (1.0 - 0.25 * lock * float(not exiting))
		if crashed and exiting and k < 0.5:
			dens = maxf(dens, 0.6 + 0.4 * sin(t * 30.0) * 0.5)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(t * 24.0) * 7919 + 13
		# dark base so the scene behind fades out under the noise
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.03, clampf(dens * 1.3, 0.0, 1.0)))
		# block noise
		var cell := 6.0
		var cols := int(size.x / cell) + 1
		var rows := int(size.y / cell) + 1
		var n := int(cols * rows * 0.45 * dens)
		for i in range(n):
			var x := float(rng.randi_range(0, cols)) * cell
			var y := float(rng.randi_range(0, rows)) * cell
			var v := rng.randf()
			var c := Color(v, v, v * 1.05, 0.55 * dens)
			if crashed and exiting and rng.randf() < 0.2:
				c = Color(1.0, 0.25 * v, 0.15 * v, 0.6 * dens)
			ci.draw_rect(Rect2(x, y, cell * rng.randf_range(1.0, 4.0), cell), c)
		# horizontal tear bands and a rolling bar
		for i in range(int(6 * dens) + 1):
			var y := rng.randf() * size.y
			ci.draw_rect(Rect2(0, y, size.x, rng.randf_range(1.0, 10.0)), Color(0.6, 0.8, 1.0, 0.12 * dens))
		var roll := fposmod(t * 0.6, 1.0) * size.y
		ci.draw_rect(Rect2(0, roll, size.x, 40), Color(0.5, 0.7, 1.0, 0.06 * veil))
		# scanlines over the whole feed while the link is unsettled
		var scan := clampf(veil * 1.5, 0.0, 1.0) * 0.35
		if scan > 0.01:
			var y2 := 0.0
			while y2 < size.y:
				ci.draw_rect(Rect2(0, y2, size.x, 1), Color(0, 0, 0, scan))
				y2 += 3.0
		var g = ci.hub.g
		var f: Font = g.ui.ui_bold
		var fs: int = g.ui.fs(8)
		var cyan := Color(0.56, 0.86, 1.0)
		var red := Color(1.0, 0.42, 0.32)
		var tc := red if crashed and exiting else cyan
		var ta := clampf(veil * 2.0, 0.0, 1.0)
		if ta <= 0.01:
			return
		# camera-feed corner brackets
		var m := 24.0
		var bl := 26.0
		for corner in [Vector2(m, m), Vector2(size.x - m, m), Vector2(m, size.y - m), Vector2(size.x - m, size.y - m)]:
			var sx := 1.0 if corner.x < size.x * 0.5 else -1.0
			var sy := 1.0 if corner.y < size.y * 0.5 else -1.0
			ci.draw_line(corner, corner + Vector2(bl * sx, 0), Color(tc, ta), 2.0)
			ci.draw_line(corner, corner + Vector2(0, bl * sy), Color(tc, ta), 2.0)
		# headline
		var head: String
		if exiting:
			head = str(tr.label) if str(tr.label) != "" else "UPLINK RELEASED"
		else:
			head = "DRONE UPLINK  //  " + str(tr.label)
		ci.draw_string(f, Vector2(0, size.y * 0.4), head, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(16), Color(tc, ta))
		var sub := str(tr.sub)
		if sub != "":
			ci.draw_string(f, Vector2(0, size.y * 0.4 + 22), sub.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(tc, ta * 0.7))
		# handshake log, one line every few frames
		var log: Array
		if exiting:
			log = ["FEED TERMINATED", "TELEMETRY: HULL 0%", "WRECK BEACON LOGGED", "CONTROL RETURNED"] if crashed else \
				["RELEASING DRONE", "AUTOPILOT: RETURN TO PADDOCK", "LINK CLOSED", "CONTROL RETURNED"]
		else:
			log = ["CARRIER SEARCH  %.2f GHz" % (14.2 + float(tr.get("carrier", 0.0)) * 0.4),
				"HANDSHAKE 0x%04X ... %s" % [int(t * 977) % 65535, "LOCKED" if lock > 0.6 else "OK"],
				"LATENCY %d ms" % (38 + int((1.0 - lock) * 40) + int(t * 13) % 7),
				"CAMERA FEED ACQUIRED"]
			if float(tr.get("hold", 0.0)) > 0.0:
				log.append("BUFFERING TELEMETRY")
		var shown := mini(log.size(), int(k * 2.0 * log.size()) + 1)
		for i in range(shown):
			ci.draw_string(f, Vector2(m + 12, m + 30 + i * 14), "> " + str(log[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(tc, ta * 0.85))
		# signal bars and the tuning needle
		var bx := size.x - m - 120.0
		var by := m + 22.0
		var bars := int(clampf(k * 2.0, 0.0, 1.0) * 5.0 * (0.4 + 0.6 * lock)) if not exiting else int((1.0 - k) * 5.0)
		for i in range(5):
			var h := 6.0 + i * 5.0
			ci.draw_rect(Rect2(bx + i * 12.0, by + 30.0 - h, 8, h), Color(tc, ta * (0.9 if i < bars else 0.2)))
		if not exiting:
			var dial := Rect2(size.x * 0.5 - 120.0, size.y * 0.4 + 40.0, 240.0, 10.0)
			ci.draw_rect(dial, Color(tc, ta * 0.15))
			var cx := dial.position.x + (float(tr.get("carrier", 0.0)) * 0.5 + 0.5) * dial.size.x
			var nx := dial.position.x + (float(tr.get("needle", 0.0)) * 0.5 + 0.5) * dial.size.x
			ci.draw_rect(Rect2(cx - 6.0, dial.position.y, 12.0, dial.size.y), Color(tc, ta * 0.35))
			ci.draw_rect(Rect2(nx - 1.0, dial.position.y - 4.0, 2.0, dial.size.y + 8.0), Color(1, 1, 1, ta))
			ci.draw_string(f, Vector2(0, dial.end.y + 16.0), "TUNE THE CARRIER WITH A / D", HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(tc, ta * 0.5))
