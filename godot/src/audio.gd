extends Node
## Sound manager: Music / Ambience / SFX buses, pooled spatial players with
## distance attenuation, per-sound concurrency limits and cooldowns so large
## fleets never become a wall of noise, looping weapon/engine/machinery beds
## and a layered soundtrack that grows with the industrial empire.

var g
var streams := {}
var pool2d: Array = []
var pool_ui: Array = []
var last := {}            # name -> time last played
var playing := {}         # name -> count currently playing
var loops := {}
var stems := {}
var layer_vol := {"pad": 1.0, "arp": 0.0, "bass": 0.0, "drums": 0.0}

const LIMITS := {"collect": [3, 0.05], "break": [4, 0.06], "break_big": [3, 0.1], "pulse": [4, 0.04], "clamp": [2, 0.2],
	"crunch": [2, 0.25], "deliver": [2, 0.15], "explode": [3, 0.08], "build": [2, 0.2], "tick": [2, 0.05],
	"notify": [1, 1.5], "alert": [1, 0.6], "ui_open": [1, 0.08], "ui_close": [1, 0.08], "swoop": [1, 1.0]}
const PRIORITY := {"discover_big": 10, "clear": 10, "achievement": 9, "discover": 8, "contract": 7, "research": 7, "upgrade": 6,
	"overheat": 6, "warp": 6, "deliver": 5, "break_big": 4, "explode": 4, "break": 3, "launch": 3, "collect": 2, "pulse": 1, "fracture": 5, "laser_spool": 3}

func _init(game):
	g = game

func _ready():
	for bus in ["Music", "Ambience", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	var names := ["pulse", "launch", "explode", "break", "break_big", "collect", "deliver", "upgrade", "equip", "build",
		"research", "discover", "discover_big", "clear", "contract", "achievement", "tick", "warp", "overheat", "clamp", "crunch",
		"ui_open", "ui_close", "notify", "alert", "swoop", "laser_spool", "fracture"]
	for n in names:
		var path = "res://assets/sfx/" + n + ".wav"
		if ResourceLoader.exists(path):
			streams[n] = load(path)
	for i in range(20):
		var p := AudioStreamPlayer2D.new()
		p.bus = "SFX"
		p.max_distance = 1500.0
		p.attenuation = 1.6
		p.finished.connect(_done.bind(p))
		add_child(p)
		pool2d.append(p)
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.finished.connect(_done.bind(p))
		add_child(p)
		pool_ui.append(p)
	for n in ["laser_loop", "engine_loop", "machine_loop"]:
		var path = "res://assets/sfx/" + n + ".wav"
		if ResourceLoader.exists(path):
			var s: AudioStreamWAV = load(path)
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = s.get_length() * s.mix_rate if s.mix_rate > 0 else 22050
			var p := AudioStreamPlayer.new()
			p.stream = s
			p.bus = "Ambience" if n == "machine_loop" else "SFX"
			p.volume_db = -80.0
			add_child(p)
			p.play()
			loops[n] = p
	for n in layer_vol:
		var path = "res://assets/music/" + n + ".ogg"
		if ResourceLoader.exists(path):
			var s = load(path)
			s.loop = true
			var p := AudioStreamPlayer.new()
			p.stream = s
			p.bus = "Music"
			p.volume_db = -80.0
			add_child(p)
			stems[n] = p
	for n in stems:
		stems[n].play()
	# menus muffle the soundtrack behind them, like a helmet visor closing
	var mi := AudioServer.get_bus_index("Music")
	if mi >= 0 and AudioServer.get_bus_effect_count(mi) == 0:
		muffle = AudioEffectLowPassFilter.new()
		muffle.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(mi, muffle)
	apply_volumes()

var muffle: AudioEffectLowPassFilter

func _process(dt: float):
	if muffle == null or g.ui == null:
		return
	var menu: bool = g.ui.blocking() or (g.ui.win != null and g.ui.win.visible) or g.paused
	var target := 1100.0 if menu else 20000.0
	# ease in log space so the sweep sounds even
	muffle.cutoff_hz = exp(lerpf(log(muffle.cutoff_hz), log(target), minf(1.0, dt * 5.0)))

func _done(p):
	var n := str(p.get_meta("name", ""))
	playing[n] = maxi(0, int(playing.get(n, 1)) - 1)

func lin(v: float) -> float:
	return linear_to_db(maxf(0.0001, v))

func apply_volumes():
	var s: Dictionary = g.settings
	AudioServer.set_bus_volume_db(0, lin(float(s.get("master", 0.8))))
	for pair in [["Music", "music"], ["Ambience", "ambience"], ["SFX", "sfx"]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, lin(float(s.get(pair[1], 0.7))))

## Play a one-shot. pos == Vector2.ZERO means a non-spatial interface sound.
func play(name: String, pos: Vector2, db := 0.0):
	if not streams.has(name):
		return
	var lim: Array = LIMITS.get(name, [4, 0.03])
	var now: float = g.time
	if now - float(last.get(name, -99.0)) < float(lim[1]):
		return
	if int(playing.get(name, 0)) >= int(lim[0]):
		return
	var spatial := pos != Vector2.ZERO
	if spatial and g.camera and pos.distance_to(g.camera.position) > 1800.0:
		return
	var pool: Array = pool2d if spatial else pool_ui
	var p = null
	for q in pool:
		if not q.playing:
			p = q
			break
	if p == null:
		# steal the lowest-priority voice if this sound matters more
		var pr := int(PRIORITY.get(name, 2))
		for q in pool:
			if int(PRIORITY.get(str(q.get_meta("name", "")), 2)) < pr:
				p = q
				_done(q)
				q.stop()
				break
	if p == null:
		return
	last[name] = now
	playing[name] = int(playing.get(name, 0)) + 1
	p.set_meta("name", name)
	p.stream = streams[name]
	p.volume_db = db
	p.pitch_scale = randf_range(0.94, 1.06)
	if spatial:
		p.global_position = pos
	p.play()

func tick(dt: float):
	if g.ship == null:
		return
	var firing: bool = g.ship.firing and str(g.ship.st.get("kind", "")) in ["beam", "plasma", "lance", "graviton", "pierce", "chain", "wide"]
	if loops.has("laser_loop"):
		var lp: AudioStreamPlayer = loops.laser_loop
		# the beam spools up: its hum swells and climbs to pitch with the head's charge
		var sp: float = g.mfx.spool if g.mfx != null else 1.0
		lp.volume_db = lerpf(lp.volume_db, -16.0 + 7.0 * sp if firing else -80.0, minf(1.0, dt * 12))
		lp.pitch_scale = {"plasma": 0.7, "lance": 1.4, "graviton": 0.55, "chain": 1.25, "wide": 0.85}.get(str(g.ship.st.get("kind", "")), 1.0) * (0.75 + 0.25 * sp)
	if loops.has("engine_loop"):
		var ep: AudioStreamPlayer = loops.engine_loop
		var th := float(g.ship.thrust_vis)
		ep.volume_db = lerpf(ep.volume_db, -26.0 + th * 16.0 if th > 0.05 else -80.0, minf(1.0, dt * 6))
		ep.pitch_scale = 0.8 + th * 0.4
	# industrial ambience: nearby working machinery and capital units
	if loops.has("machine_loop"):
		var w: Dictionary = g.world()
		var near := 0.0
		for b in w.structures:
			if b.p.distance_to(g.S.player) < 600.0:
				near += 1.0
		for u in w.units:
			if g.db.unit(int(u.kind)).role in ["capital", "platform"] and u.p.distance_to(g.S.player) < 700.0:
				near += 2.0
		var mp: AudioStreamPlayer = loops.machine_loop
		mp.volume_db = lerpf(mp.volume_db, -30.0 + minf(18.0, near * 3.0) if near > 0 else -80.0, minf(1.0, dt * 2))
	# soundtrack layers: isolation early, rhythm and industry as the empire grows
	var units: int = g.progress.units_total()
	var structs := 0
	for w2 in g.S.worlds:
		structs += w2.structures.size()
	var e := log(1.0 + units + structs * 3.0) / log(10.0)
	var target := {"pad": 1.0, "arp": clampf(e - 0.3, 0.0, 1.0), "bass": clampf(e - 0.9, 0.0, 1.0), "drums": clampf(e - 1.5, 0.0, 1.0)}
	for n in stems:
		layer_vol[n] = lerpf(float(layer_vol[n]), float(target[n]), minf(1.0, dt * 0.2))
		stems[n].volume_db = lin(float(layer_vol[n])) - 6.0
