extends RefCounted
## Fights in your ship against something giant, in a place of its own that
## only a small hull gets into. Reached as g.deep. You are still flying: the
## same guns, missiles, abilities and shields, but the place is far off the
## chart (AT) and nothing else runs while you are in it (game.gd sim_step
## hands each step over here). The place is hollow.gd, the beast one file
## (moon_worm.gd) with step(), shot(), draw() and bot().
##
## Nothing here costs you your ship: you get TRIES, the worm keeps its wounds
## between them, and after the last you are thrown out and can come back.
## The game is saved as you go in and not again until you are out.

const Voxel := preload("res://src/art/voxel.gd")
const Hollow := preload("res://src/galaxy/deep/hollow.gd")
const PLACES := {"moon": {"name": "Moon worm", "rock": "hollow", "beast": preload("res://src/galaxy/deep/moon_worm.gd"), "start": Vector2(-2150, 1000), "hall": Vector2(-430, 330)}}
const AT := Vector2(90000, -90000)
const TRIES := 3
const TILT := 38.0
const CLS := "S"                  # the only hulls that fit
const DASH_SAFE := 0.36           # seconds of a dash nothing touches you
const BACK := 20.0                 # energy a clean dash gives back
const WALL_HURT := 0.03
const FADE := 0.55
const TOUGH := [0.8, 1.0, 1.15, 1.3, 1.45]     # a blow, by tier

var g
var h                             # where you are, or null
var w                             # what lives there
var under: Node2D                 # voxels down its holes
var night: Node2D
var hud: CanvasLayer
var own := {}                     # your own ship, while you fly one lent to you
var tier := 1
var tries := TRIES
var falls := 0
var drag := Vector2.ZERO          # what pulls at you, units a second
var landed := {}                  # which blows of a move have met you
var safe_t := 0.0                 # nothing touches you
var fade := 0.0
var then := Callable()            # once it is dark
var clock := 0.0
var door := Vector2.ZERO          # where you were outside
var on_end := Callable()          # on_end.call("won" / "beaten" / "left")
var over := ""
var over_t := 0.0
var scrape_t := 0.0
var hint_q := ""
var hint_t := 0.0
var name_t := 0.0
var name_s := ""
var sub_s := ""
var kept := {}                    # what to put back: the layer's light
var dodged := 0
var hurts: Array = []             # tests: what met you
var auto := false                 # tests and pictures: the beast's bot() flies
var care := 1.0                   # ... and how many of its moves it heeds

func _init(game):
	g = game

func inside() -> bool:
	return h != null

func fighting() -> bool:
	return h != null and w.stage == "fight"

## Goes in, from where you are. o: {tier, on_end, hull (one lent to you for as
## long as you are inside, -1 for your own)}
func enter(kind: String, o := {}):
	if h != null or then.is_valid():
		return
	g.save_now()
	if hud == null and not g.smoke:
		hud = preload("res://src/galaxy/deep/deep_hud.gd").new(self)
		g.add_child(hud)
	_dark(func(): _go_in(kind, o))

## Into another ship.
func _board(i: int):
	g.S.hull_id = i
	g.ship.compute()

func _dark(f: Callable):
	if g.smoke:
		f.call()
		return
	then = f

func _go_in(kind: String, o: Dictionary):
	var pl: Dictionary = PLACES[kind]
	tier = clampi(int(o.get("tier", 1)), 1, 5)
	on_end = o.get("on_end", Callable())
	own = {}
	if int(o.get("hull", -1)) >= 0:
		var sh: Dictionary = g.pilot.st()
		own = {"hull": int(g.S.hull_id), "hp": g.combat.flag_hp(), "sh_f": sh.get("sh_f", 0.0), "sh_r": sh.get("sh_r", 0.0), "energy": g.S.energy, "fuel": g.S.fuel}
		_board(int(o.hull))
	door = g.S.player
	h = Hollow.new(str(pl.rock), AT)
	g.pilot.clear_missiles()
	g.S.player = AT + (pl.start as Vector2)
	g.S.velocity = Vector2.ZERO
	g.S.facing = -1.1
	g.ship.autopilot = false
	g.ship.cruise_toggle = false
	g.waypoint = null
	tries = TRIES
	falls = 0
	over = ""
	clock = 0.0
	drag = Vector2.ZERO
	landed = {}
	hurts = []
	dodged = 0
	safe_t = 1.5
	hint_t = 0.0
	_heal()
	w = pl.beast.new(self)
	_arm()
	if g.vworld != null and not g.smoke:
		_dress(str(pl.rock))
		g.zoom = 0.95
		g.zoom_target = 0.95
	hint("Follow the split down. Something lives at the end of it", "way")

## Its weak places as your guns see them.
func _arm():
	var wi := int(g.S.current)
	for i in range(w.CLUSTERS.size() + 1):
		var s: Dictionary = g.combat.spawn(wi, "vharr", "frigate", AT + Vector2(0, 30000))
		s.deep = i
		s.aggro = true
		s.scripted = true
		s.disabled = true
		s.sh = 0.0
		s.hit_as = "small"
		if i < w.CLUSTERS.size():
			w.targets.append(s)
		else:
			w.throat = s

func _disarm():
	for wd in g.S.worlds:
		if wd.has("warships"):
			wd.warships = wd.warships.filter(func(s): return not s.has("deep"))

func _dress(rock: String):
	var nodes: Array = h.nodes(rock)
	night = Node2D.new()
	night.show_behind_parent = true
	night.draw.connect(func(): night.draw_rect(Rect2(AT - Vector2(9000, 9000), Vector2(18000, 18000)), Color(0.012, 0.016, 0.035)))
	under = Voxel.new(g)
	under.draw_fn = func(v): if h != null: w.draw(v, true)
	var v0 = g.vworld.layer
	for n in [night, nodes[0], under, nodes[1]]:
		g.add_child(n)
		g.move_child(n, v0.get_index())
	kept = {}
	for v in [v0, under]:
		for k in LIGHT:
			if v == v0:
				kept[k] = v.material.get_shader_parameter(k)
			v.material.set_shader_parameter(k, LIGHT[k])
	_show(false)

## Open space and what the HUD says of it.
func _show(on: bool):
	for n in [g.bg, g.planet_view, g.ui.minimap]:
		n.visible = on
	g.ui.w_hud.radar_lbl.visible = on and not g.touch

## Down here there is no sun: a thin cold light from above, and the lamps.
const LIGHT := {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.62, 0.74, 1.0), "rim_col": Color(0.35, 0.5, 1.0), "amb_col": Color(0.13, 0.17, 0.33), "fill_col": Color(0.40, 0.45, 0.64)}

func _undress():
	if under == null:
		return
	for n in [night, h.cave, h.lid, under]:
		n.queue_free()
	under = null
	for k in kept:
		g.vworld.layer.material.set_shader_parameter(k, kept[k])
	_show(true)

## Out again, by `how`.
func leave(how: String):
	if h == null or then.is_valid():
		return
	_dark(func(): _go_out(how))

func _go_out(how: String):
	_undress()
	_disarm()
	h = null
	w = null
	g.pilot.clear_missiles()
	g.S.player = door
	g.S.velocity = Vector2.ZERO
	g.shake_amt = 0.0
	if not g.smoke:
		g.zoom_target = g.PLAY_ZOOM
		g.camera.position = door
	if not own.is_empty():
		_board(int(own.hull))                 # your own ship, as you left it
		g.S.flag_hp = float(own.hp)
		g.pilot.st().merge({"sh_f": own.sh_f, "sh_r": own.sh_r}, true)
		g.S.energy = own.energy
		g.S.fuel = own.fuel
		own = {}
	elif how == "beaten":
		g.S.flag_hp = g.combat.flag_max() * 0.35
	var f := on_end
	on_end = Callable()
	if f.is_valid():
		f.call(how)

# ------------------------------------------------------------------ each step

## Runs whether you are in or out: only the dark between the two.
func tick(dt: float):
	if then.is_valid():
		fade = minf(1.0, fade + dt / FADE)
		if fade >= 1.0:
			var f := then
			then = Callable()
			f.call()
	else:
		fade = maxf(0.0, fade - dt / FADE)

func step(dt: float, trigger: bool):
	clock += dt
	h.t = clock
	var wi := int(g.S.current)
	g.beams.clear()
	safe_t = maxf(0.0, safe_t - dt)
	scrape_t = maxf(0.0, scrape_t - dt)
	hint_t = maxf(0.0, hint_t - dt)
	name_t = maxf(0.0, name_t - dt)
	g.S.fuel = maxf(float(g.S.fuel), float(g.ship.st.fuel_cap) * 0.3)
	var was: float = g.dogfight.dash_cd
	if auto:
		trigger = _fly_itself()
	var held: bool = then.is_valid() or over == "won"
	var push: float = g.ship.fly(Vector2.ZERO if then.is_valid() else g.input_dir, dt)
	if g.dogfight.dash_cd > was + 0.5:
		safe_t = maxf(safe_t, DASH_SAFE)
	g.S.player += drag * dt
	_walls()
	g.combat.step_player(wi, dt, trigger and not held)
	_shots()
	g.ship.power(dt, false, push, false)
	g.pilot.step(dt, false)
	w.step(dt)
	if h == null:
		return                     # out already (tests have no dark)
	g.step_effects(dt)
	var m: Vector2 = w.me()
	if w.stage == "tunnel":
		var pl: Dictionary = PLACES.moon
		if m.distance_to(pl.hall) < 150.0:
			w.size_up(tier)
			w.begin()
			hint("Its light swells between the plates: that is where it can be hurt", "bands")
			if not g.smoke:
				g.zoom_target = 0.8
		elif clock > 3.0 and m.y > 1180.0:
			leave("left")
	if over == "won":
		over_t -= dt
		if over_t <= 0.0:
			over = "out"
			leave("won")

func _fly_itself() -> bool:
	if w.stage == "tunnel":
		# along the way, waiting out what crosses it
		var x: float = h.along(w.me())[0]
		var to: Vector2 = h.way[mini(int(x / h.WAY) + 4, h.way.size() - 1)]
		g.input_dir = (to - w.me()).normalized() * 0.85
		if w.move == "cross" and w.me().distance_to(w.aim) > 110.0 and x < float(h.along(w.aim)[0]) and (g.S.velocity as Vector2).length() * 0.5 + 150.0 > w.me().distance_to(w.aim):
			g.input_dir = Vector2.ZERO
		return false
	var b: Array = w.bot()
	g.input_dir = b[0]
	if b[2]:
		g.S.velocity += g.dogfight.try_dash(b[0], float(g.ship.st.top))
	g.dogfight.face_at = null if b[3] == Vector2.INF else b[3] + AT
	return b[1]

func _walls():
	var m: Vector2 = w.me()
	var c: Array = h.clear(m)
	var n: Vector2 = c[1]
	m = c[0]
	# rock came down behind you
	if w.stage != "tunnel":
		var q := m - PLACES.moon.hall * 1.12 as Vector2
		var o: Vector2 = -(PLACES.moon.hall as Vector2).normalized()
		if q.dot(o) < 0.0 and m.distance_to(PLACES.moon.hall) < 420.0:
			m -= o * q.dot(o)
			n = o
	if n != Vector2.ZERO:
		var v: Vector2 = g.S.velocity
		var into := -v.dot(n)
		if into > 0.0:
			g.S.velocity = v + n * into * 1.15
			if into > 190.0 and scrape_t <= 0.0:
				scrape_t = 0.5
				hurt(WALL_HURT * clampf(into / 320.0, 0.6, 1.6), m - n * 20.0 + AT)
				burst(m - n * 16.0, 20.0)
				g.audio.play("hit_hull", g.S.player, -6.0)
	g.S.player = m + AT

## Your shots meet rock and hide before dogfight.gd would see them hit.
func _shots():
	var df = g.dogfight
	var i: int = df.b_pos.size() - 1
	while i >= 0:
		if df.b_own[i] == 0:
			var q: Vector2 = df.b_pos[i] - AT
			var k: int = w.struck(q)
			if k > -2:
				var dmg: float = df.b_dmg[i]
				var dir: Vector2 = -(df.b_vel[i] as Vector2).normalized()
				var good: bool = k == -1 or w.cluster(k) >= 0
				g.strikes.spall(df.b_pos[i], dir, 16.0 if good else 8.0)
				if good:
					g.fx_spark(df.b_pos[i], w.PINK, 6.0)
				w.shot(k, dmg)
				if h == null:
					return
				df._remove(i)
			elif h.rock(q) > 4.0 or w.stage != "tunnel" and q.length() < w.CORE * 0.7:
				g.strikes.spall(df.b_pos[i], -(df.b_vel[i] as Vector2).normalized(), 8.0)
				df._remove(i)
		i -= 1

## From combat.player_damage: missiles, turrets and abilities on a weak place.
func struck(s: Dictionary, amt: float):
	if w == null:
		return
	if int(s.deep) < w.CLUSTERS.size():
		w.wound(int(s.deep), amt)
	else:
		w.shot(-1, amt * 2.2)          # a missile down its throat

func name_of(s: Dictionary) -> String:
	return "OPEN MAW" if int(s.deep) >= w.CLUSTERS.size() else "BAND OF LIGHT"

func left_in(s: Dictionary) -> float:
	return w.frac() if int(s.deep) >= w.CLUSTERS.size() or w.pools.is_empty() else clampf(float(w.pools[int(s.deep)]) / maxf(1.0, w.top * w.BAND), 0.0, 1.0)

# ----------------------------------------------------------------- what hits you

func gone() -> bool:
	return safe_t > 0.0 or g.abilities.phased()

## A blow worth `share` of all your hull and shields, once a move. true if it
## met you.
func blow(share: float, from: Vector2, id: String, push: Vector2, line := "") -> bool:
	if landed.has(id) or then.is_valid() or over != "":
		return false
	if gone():
		if not landed.has("~" + id):
			landed["~" + id] = true
			_clean()
		return false
	landed[id] = true
	hurts.append([id, w.move, snappedf(w.t, 0.1)])
	g.S.velocity = (g.S.velocity as Vector2) * 0.3 + push
	hurt(share * TOUGH[tier - 1], from + AT)
	quake(7.0 + share * 20.0)
	g.flash(Color(1.0, 0.35, 0.4), 0.25)
	g.audio.play("hit_hull", g.S.player, 2.0, 0.8)
	if line != "":
		g.float_text(g.S.player + Vector2(0, -40), line, Color("#ffb3c6"))
	safe_t = maxf(safe_t, 0.55)
	return true

func hurt(share: float, from: Vector2):
	if g.devmode != null and g.devmode.god():
		return
	var ship := g.combat.flag_max() as float
	var amt: float = share * (ship + g.pilot.shield_max())
	var f: String = g.pilot.face_towards(from) if from != Vector2.INF else "f"
	var sh: float = g.pilot.shield(f)
	var st: Dictionary = g.pilot.st()
	var took := minf(sh, amt * 0.6)          # shields soften it, they don't stop it
	st["sh_" + f] = sh - took
	st.calm = 0.0
	g.pilot.shield_flash = Vector2.ONE
	g.S.flag_calm = 0.0
	g.S.flag_hp = g.combat.flag_hp() - (amt - took)
	g.cfx.took(from, took, amt - took)
	if float(g.S.flag_hp) <= 0.0:
		_fall()

## You would have lost her there.
func _fall():
	g.S.flag_hp = 1.0
	if over != "":
		return
	falls += 1
	tries -= 1
	quake(16.0)
	g.blasts.shock(g.S.player, 260.0, 0.8, Color(0.6, 0.85, 1.0))
	if tries <= 0 or w.stage == "tunnel" and tries <= 0:
		over = "beaten"
		say("THROWN OUT", w.me())
		leave("beaten")
		return
	safe_t = 3.0
	drag = Vector2.ZERO
	_dark(_up_again)

func _up_again():
	_heal()
	g.pilot.clear_missiles()
	drag = Vector2.ZERO
	landed = {}
	safe_t = 3.0
	g.S.velocity = Vector2.ZERO
	if w.stage == "tunnel":
		var x: float = h.along(w.me())[0]
		g.S.player = AT + h.way[clampi(int(x / h.WAY), 0, h.way.size() - 1)]
	elif w.stage == "fight":
		g.S.player = AT + (PLACES.moon.hall as Vector2) * 0.8
		w.again()
	name_s = "%d %s LEFT" % [tries, "TRY" if tries == 1 else "TRIES"]
	sub_s = "It keeps every wound you gave it"
	name_t = 2.6

func _heal():
	g.S.flag_hp = g.combat.flag_max()
	var st: Dictionary = g.pilot.st()
	st.sh_f = g.pilot.shield_max()
	st.sh_r = g.pilot.shield_max()
	g.S.energy = float(g.ship.st.capacitor)
	g.S.heat = 0.0

## Something solid you are against: out of it, and no further in.
func shove(by: Vector2, n: Vector2):
	g.S.player += by
	var v: Vector2 = g.S.velocity
	if v.dot(n) < 0.0:
		g.S.velocity = v - n * v.dot(n) * 1.1

func _clean():
	dodged += 1
	w.edge = w.EDGE_T
	g.S.energy = minf(float(g.ship.st.capacitor), float(g.S.energy) + BACK)
	g.float_text(g.S.player + Vector2(0, -34), "CLEAN", Color("#a8f0ff"))
	g.audio.play("tick", g.S.player, 0.0, 1.5)

## A move is over: if it never met you, your guns bite harder for a while.
func passed(id: String):
	var k: String = {"lunge": "head", "bite": "head", "inhale": "maw"}.get(id, id)
	if not landed.has(k):
		dodged += 1
		w.edge = w.EDGE_T
	landed.erase(k)
	landed.erase("~" + k)

# --------------------------------------------------------- how it looks and sounds

func quake(a: float):
	if not g.smoke:
		g.shake(a)

func rumble(k: float):
	if not g.smoke and g.shake_amt < 2.6 * k:
		g.shake(0.5 * k)

func roar(k: float):
	g.audio.play("explode", AT, -4.0 + 4.0 * k, 0.42 / sqrt(maxf(0.3, k)))
	g.audio.play("warp", AT, -10.0 + 4.0 * k, 0.4)

func growl():
	g.audio.play("gun_thump", AT, 2.0, 0.35)

func burst(q: Vector2, r: float):
	var o := q + AT
	g.strikes.dust(o, r * 0.8)
	if r > 60.0:
		for i in range(3):
			g.strikes.dust(o + Vector2.from_angle(i * 2.1 + r) * r * 0.5, r * 0.55)
	g.fx_debris(o, Vector2.from_angle(randf() * TAU), 0, 2 + int(r / 24.0))

func slam(q: Vector2):
	burst(q, 170.0)
	quake(14.0)
	g.blasts.shock(q + AT, 380.0, 0.8, Color(0.75, 0.8, 1.0))
	g.audio.play("break", AT + q, 6.0, 0.5)
	g.audio.play("explode", AT + q, 2.0, 0.5)

func say(text: String, q: Vector2):
	g.float_text(q + AT + Vector2(0, -70), text, Color("#ffd0dc"))

func hint(text: String, _key := ""):
	hint_q = text
	hint_t = 5.0

func title(s: String):
	name_s = s
	sub_s = ""
	name_t = 3.4

func stage_up(p: int):
	name_s = ["", "IT IS HURT", "IT IS STARVING"][p]
	sub_s = ["", "It breathes in now, and rings you round", "It will eat the crystal to live: make it let go"][p]
	name_t = 3.0
	roar(1.5)
	quake(12.0)
	g.blasts.shock(AT, 600.0, 1.2, w.PINK)

func won():
	over = "won"
	over_t = 5.0
	name_s = "THE MOON WORM IS DEAD"
	sub_s = "The crystal is lighting up again"
	name_t = 5.0

# --------------------------------------------------------------------- the view

## Where the camera looks: ahead of you in the way in, and in the hollow
## somewhere between you and the middle. Never past the edge of the picture.
func focus(_was: Vector2) -> Vector2:
	var q: Vector2 = g.S.player
	if w.stage == "tunnel":
		q += (g.S.velocity as Vector2) * 0.35
	else:
		q = q.lerp(AT, 0.34)
	var half: Vector2 = g.view_world() * 0.5
	var r: Rect2 = h.rect
	r.position += AT
	q.x = clampf(q.x, r.position.x + half.x, maxf(r.position.x + half.x, r.end.x - half.x))
	q.y = clampf(q.y, r.position.y + half.y, maxf(r.position.y + half.y, r.end.y - half.y - 90.0))
	return q

func zoom_ok(z: float) -> float:
	return clampf(z, 0.62, 1.5)

## The voxel layer's frame, in place of all that stands in open space.
func draw_layer(vw, v):
	w.draw(v, false)
	w.draw_rest(v)
	vw.step_debris()
	vw.draw_debris(v)
	g.blasts.draw_voxel(v)
	g.strikes.draw_voxel(v)
	g.abfx.draw_voxel(v, g.world())
	g.blasts.end_waves()
	vw.draw_me(v)
	var q: Vector2 = w.me()
	var f := Vector2.from_angle(float(g.S.facing))
	v.add_light(g.S.player + f * 6.0, 60.0, 130.0, Color(0.7, 0.82, 1.0), 0.75)
	w.lamps(v)
	h.lamp(Vector3(q.x + f.x * 130.0, q.y + f.y * 130.0, 26), 330.0, Color(0.72, 0.84, 1.0), 0.75)
	h.lamp(Vector3(q.x, q.y, 50), 190.0, Color(0.6, 0.78, 1.0), 0.55)
	if float(g.ship.thrust_vis) > 0.1:
		h.lamp(Vector3(q.x - f.x * 40.0, q.y - f.y * 40.0, 6), 120.0, Color(0.35, 0.65, 1.0), 0.8 * float(g.ship.thrust_vis))
	var n := 0
	for i in range(g.dogfight.b_pos.size()):
		if i % 3 == 0 and n < 4:
			n += 1
			var o: Vector2 = g.dogfight.b_pos[i] - AT
			h.lamp(Vector3(o.x, o.y, 10), 110.0, g.dogfight.round_col(i), 0.6)
	for m in g.pilot.m_pos.size():
		var o: Vector2 = g.pilot.m_pos[m] - AT
		h.lamp(Vector3(o.x, o.y, 10), 170.0, Color(1.0, 0.7, 0.35), 0.9)
	h.dim = lerpf(h.dim, 1.0 - 0.45 * w.fed if w.stage != "dead" else 1.35, 0.05)
	h.light()
	h.cave.queue_redraw()
	h.lid.queue_redraw()
	under.queue_redraw()

func draw_world(dr):
	w.draw_flat(dr.ci)
	dr.draw_beams()
	dr.draw_shots()
	dr.draw_player()
	dr.draw_effects()
	g.pilot.draw(dr, int(g.S.current))
	g.dogfight.draw(dr, int(g.S.current))
