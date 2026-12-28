extends RefCounted
## Fights in your ship against something giant, in a place of its own that
## only a small hull gets into (the Old Ram's and the Squatter's take only a big one: BIG). Reached as g.deep. You are still flying: the
## same guns, missiles, abilities and shields, but the place is far off the
## chart (AT) and nothing else runs while you are in it (game.gd sim_step
## hands each step over here). The place is hollow.gd or a script on it (sea.gd, ring.gd, verge.gd, corona.gd, graves.gd, wound.gd, haze.gd, whaling.gd, dead_station.gd),
## the beast one file (moon_worm.gd, leviathan.gd, ring_eel.gd, nautilus.gd, sun_moth.gd, ship_eater.gd, moon_drinker.gd, chain.gd, old_ram.gd, squatter.gd) with step(), shot(), draw(),
## bot() and the rest that moon_worm.gd lists.
##
## Nothing here costs you your ship: you get TRIES, the beast keeps its wounds
## between them, and after the last you are thrown out and can come back.
## The game is saved as you go in and not again until you are out.

const Voxel := preload("res://src/art/voxel.gd")
const Hollow := preload("res://src/galaxy/deep/hollow.gd")
const Sea := preload("res://src/galaxy/deep/sea.gd")
const Ring := preload("res://src/galaxy/deep/ring.gd")
const Eye := preload("res://src/galaxy/deep/eye.gd")
const Verge := preload("res://src/galaxy/deep/verge.gd")
const Corona := preload("res://src/galaxy/deep/corona.gd")
const Graves := preload("res://src/galaxy/deep/graves.gd")
const Wound := preload("res://src/galaxy/deep/wound.gd")
const Haze := preload("res://src/galaxy/deep/haze.gd")
const Whaling := preload("res://src/galaxy/deep/whaling.gd")
const DeadStation := preload("res://src/galaxy/deep/dead_station.gd")
const Shoal := preload("res://src/galaxy/deep/shoal.gd")
const Scorch := preload("res://src/art/scorch.gd")
const PLACES := {
	"moon": {"name": "Moon worm", "rock": "hollow", "place": Hollow, "beast": preload("res://src/galaxy/deep/moon_worm.gd"), "start": Vector2(-2150, 1000), "face": -1.1},
	"nebula": {"name": "Nebula leviathan", "rock": "reef", "place": Sea, "beast": preload("res://src/galaxy/deep/leviathan.gd"), "start": Vector2(-3440, 715), "face": -0.5},
	"ring": {"name": "Ring eel", "rock": "ring", "place": Ring, "beast": preload("res://src/galaxy/deep/ring_eel.gd"), "start": Vector2(-300, 60), "face": 0.0},
	"storm": {"name": "Storm cloud ray", "rock": "eye", "place": Eye, "beast": preload("res://src/galaxy/deep/cloud_ray.gd"), "start": Vector2(-3480, 520), "face": 0.0},
	"hole": {"name": "Black hole nautilus", "rock": "hole", "place": Verge, "beast": preload("res://src/galaxy/deep/nautilus.gd"), "start": Vector2(0, 430), "face": -PI / 2},
	"sun": {"name": "Sunwing", "rock": "sun", "place": Corona, "beast": preload("res://src/galaxy/deep/sun_moth.gd"), "start": Vector2(0, 430), "face": -PI / 2},
	"grave": {"name": "Ship eater", "rock": "grave", "place": Graves, "beast": preload("res://src/galaxy/deep/ship_eater.gd"), "start": Vector2(0, 430), "face": -PI / 2},
	"wound": {"name": "Moon drinker", "rock": "wound", "place": Wound, "beast": preload("res://src/galaxy/deep/moon_drinker.gd"), "start": Vector2(0, 430), "face": -PI / 2},
	"chain": {"name": "The Chain", "rock": "chain", "place": Haze, "beast": preload("res://src/galaxy/deep/chain.gd"), "start": Vector2(0, 160), "face": -PI / 2},
	"ram": {"name": "Old Ram", "rock": "whaling", "place": Whaling, "beast": preload("res://src/galaxy/deep/old_ram.gd"), "start": Vector2(0, 430), "face": -PI / 2},
	"squat": {"name": "Squatter", "rock": "deadstation", "place": DeadStation, "beast": preload("res://src/galaxy/deep/squatter.gd"), "start": Vector2(0, 470), "face": -PI / 2},
}
const AT := Vector2(90000, -90000)
const TRIES := 3
const CLS := "S"                  # the only hulls that fit
const BIG := {"ram": ["L", "XL", "X"], "squat": ["L", "XL", "X"]}      # ... but for these, which take no other
const DASH_SAFE := 0.36           # seconds of a dash nothing touches you
const BACK := 20.0                 # energy a clean dash gives back
const WALL_HURT := 0.03
const FADE := 0.55
const TOUGH := [0.8, 1.0, 1.15, 1.3, 1.45]     # a blow, by tier

var g
var kind := ""                    # which of PLACES you are in
var h                             # where you are, or null
var w                             # what lives there
var after                         # the dust where its blows went (art/scorch.gd)
var shoal                         # ... and what swims beside it (shoal.gd)
var under: Node2D                 # voxels down its holes, or under its cloud
var drawn: Array = []             # every node put up for it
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
var on_end := Callable()          # on_end.call("won" / "beaten" / "left", or "calm": the Chain let you go)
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

## The hull classes that get into one of PLACES.
static func fits(what: String) -> Array:
	return BIG.get(what, [CLS])

## Where her nose must point while you hold fire, if the beast is fought broadside: an angle, or null (dogfight.gd).
func helm():
	return w.helm() if h != null and w != null and w.has_method("helm") else null

## Your guns are on her sides here: true if they took the shot (combat.gd).
func battery(dmg: float, dt: float) -> bool:
	return h != null and w != null and w.has_method("battery") and w.battery(dmg, dt)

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

func dark(f: Callable):
	_dark(f)

func _dark(f: Callable):
	if g.smoke:
		f.call()
		return
	then = f

func _go_in(what: String, o: Dictionary):
	kind = what
	var pl: Dictionary = PLACES[kind]
	tier = clampi(int(o.get("tier", 1)), 1, 5)
	on_end = o.get("on_end", Callable())
	own = {}
	if int(o.get("hull", -1)) >= 0:
		var sh: Dictionary = g.pilot.st()
		own = {"hull": int(g.S.hull_id), "hp": g.combat.flag_hp(), "sh_f": sh.get("sh_f", 0.0), "sh_r": sh.get("sh_r", 0.0), "energy": g.S.energy, "fuel": g.S.fuel}
		_board(int(o.hull))
	door = g.S.player
	h = pl.place.new(str(pl.rock), AT)
	g.pilot.clear_missiles()
	g.S.player = AT + (pl.start as Vector2)
	g.S.velocity = Vector2.ZERO
	g.S.facing = float(pl.face)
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
	shoal = Shoal.new(self, what)
	after = Scorch.new({"moon": Color("#8a90b0"), "nebula": Color("#e8c890"), "ring": Color("#cfe6f4"), "storm": Color("#a8c4d4"), "hole": Color("#d8b48c"), "sun": Color("#e0a070"), "grave": Color("#8fa4c4"), "wound": Color("#a59a94"), "chain": Color("#b8a0e0"), "ram": Color("#8fc4c0"), "squat": Color("#c49a78")}.get(what, Color("#b0b0c0")))
	after.thin = true
	_arm()
	if g.vworld != null and not g.smoke:
		_dress(str(pl.rock))
		g.zoom = 0.95
		g.zoom_target = 0.95
	hint(w.WAY_IN, "way")

## Its weak places as your guns see them.
func _arm():
	var wi := int(g.S.current)
	for i in range(w.spots()):
		var s: Dictionary = g.combat.spawn(wi, "vharr", "frigate", AT + Vector2(0, 30000))
		s.deep = i
		s.aggro = true
		s.scripted = true
		s.disabled = true
		s.sh = 0.0
		s.hit_as = "small"
		w.armed(i, s)

func _disarm():
	for wd in g.S.worlds:
		if wd.has("warships"):
			wd.warships = wd.warships.filter(func(s): return not s.has("deep"))

func _dress(rock: String):
	var nodes: Dictionary = h.nodes(rock)
	var night := Node2D.new()
	night.show_behind_parent = true
	night.draw.connect(func(): night.draw_rect(Rect2(AT - Vector2(9000, 9000), Vector2(18000, 18000)), h.night))
	under = Voxel.new(g)
	under.draw_fn = func(v): if h != null: w.draw(v, true)
	var v0 = g.vworld.layer
	drawn = [night] + nodes.low + [under] + nodes.mid
	for n in drawn:
		g.add_child(n)
		g.move_child(n, v0.get_index())
	for i in range(nodes.top.size() - 1, -1, -1):
		g.add_child(nodes.top[i])
		g.move_child(nodes.top[i], v0.get_index() + 1)
	drawn += nodes.top
	kept = {}
	for v in [v0, under]:
		for k in h.shine:
			if v == v0:
				kept[k] = v.material.get_shader_parameter(k)
			v.material.set_shader_parameter(k, h.shine[k])
	_show(false)

## Open space and what the HUD says of it.
func _show(on: bool):
	for n in [g.bg, g.planet_view, g.ui.minimap]:
		n.visible = on
	g.ui.w_hud.radar_lbl.visible = on and not g.touch

func _undress():
	if under == null:
		return
	for n in drawn:
		n.queue_free()
	drawn = []
	under = null
	for k in kept:
		g.vworld.layer.material.set_shader_parameter(k, kept[k])
	_show(true)

## From one of its places to another in the same fight: down its throat, and out.
func swap(place, rock: String, p: Vector2):
	var shown := under != null
	_undress()
	h = place.new(rock, AT)
	g.S.player = AT + p
	if shown:
		_dress(rock)
		g.camera.position = focus(g.S.player)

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
	shoal = null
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
	shoal.step(dt)
	after.drift = Vector2(-float(h.get("pace")), 0.0) if h.get("pace") != null else Vector2.ZERO      # the ice goes by
	after.step(_prints(), dt)
	g.step_effects(dt)
	var m: Vector2 = w.me()
	if clock > 3.0 and w.gone_out(m):
		leave("left")
	if over == "won":
		over_t -= dt
		if over_t <= 0.0:
			over = "out"
			leave("won")

func _fly_itself() -> bool:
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
	var hall: Vector2 = w.door()
	if hall != Vector2.INF:
		var q := m - hall * 1.12
		var o := -hall.normalized()
		if q.dot(o) < 0.0 and m.distance_to(hall) < 420.0:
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
				var good: bool = w.tender(k)
				g.strikes.spall(df.b_pos[i], dir, 16.0 if good else 8.0)
				if good:
					g.fx_spark(df.b_pos[i], w.COL, 6.0)
				w.shot(k, dmg)
				if h == null:
					return
				df._remove(i)
			elif h.rock(q) > 4.0 or w.blocks(q):
				g.strikes.spall(df.b_pos[i], -(df.b_vel[i] as Vector2).normalized(), 8.0)
				df._remove(i)
		i -= 1

## From combat.player_damage: missiles, turrets and abilities on a weak place.
func struck(s: Dictionary, amt: float):
	if w != null:
		w.spot_hit(int(s.deep), amt)

func name_of(s: Dictionary) -> String:
	return w.spot_name(int(s.deep))

func left_in(s: Dictionary) -> float:
	return w.spot_left(int(s.deep))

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
	g.abilities._hitstop(0.08 if share >= 0.2 else 0.05)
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
	if tries <= 0:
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
	if w.on_way():
		var x: float = h.along(w.me())[0]
		g.S.player = AT + h.way[clampi(int(x / h.WAY), 0, h.way.size() - 1)]
	elif w.stage == "fight":
		g.S.player = AT + w.back_at()
		w.again()
	name_s = "%d %s LEFT" % [tries, "TRY" if tries == 1 else "TRIES"]
	sub_s = str(w.AGAIN[(falls - 1) % w.AGAIN.size()])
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
## Where its blows are on their way to, for the dust that shows it afterwards
## (art/scorch.gd).
func _prints() -> Array:
	var out: Array = []
	if w.stage != "fight":
		return out
	if not w.lane.is_empty() and (w.lane[0] as Vector2).distance_to(w.lane[1]) > 1.0:
		out.append({"p": w.lane[0], "to": w.lane[1], "r": w.REACH, "k": w.lane[2]})
	for m in w.marks:
		out.append({"p": m.p, "r": m.r, "k": w.mark_k(m)})
	return out

func passed(id: String):
	if w == null:
		return                     # (that was your last try, a moment ago)
	var k: String = w.BLOWS.get(id, id)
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

## Something huge comes down on the cloud.
func slam_at(q: Vector2):
	quake(14.0)
	g.blasts.shock(q + AT, 420.0, 0.9, Color(0.82, 0.78, 1.0))
	g.audio.play("explode", AT + q, 4.0, 0.4)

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
	name_s = w.RISE[p][0]
	sub_s = w.RISE[p][1]
	name_t = 3.0
	roar(1.5)
	quake(12.0)
	g.blasts.shock(AT, 600.0, 1.2, w.COL)

func won():
	over = "won"
	over_t = 5.0
	name_s = w.DEATH[0]
	sub_s = w.DEATH[1]
	name_t = 5.0

# --------------------------------------------------------------------- the view

## Where the camera looks: ahead of you in the way in, and in the hollow
## somewhere between you and the middle. Never past the edge of the picture.
func focus(_was: Vector2) -> Vector2:
	var q: Vector2 = g.S.player
	if w.on_way():
		q += (g.S.velocity as Vector2) * 0.35
	else:
		q = q.lerp(AT, 0.34)
	if w.eye() != Vector2.INF:
		q = q.lerp(w.eye() + AT, 0.3)
	var half: Vector2 = g.view_world() * 0.5
	var r: Rect2 = h.view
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
	shoal.draw(v)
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
	h.dim = lerpf(h.dim, w.bright(), 0.05)
	h.light()
	under.queue_redraw()

func draw_world(dr):
	w.draw_flat(dr.ci)
	dr.ci.draw_set_transform(h.at)
	after.draw(dr.ci)
	dr.ci.draw_set_transform(Vector2.ZERO)
	dr.draw_beams()
	dr.draw_shots()
	dr.draw_player()
	dr.draw_effects()
	g.pilot.draw(dr, int(g.S.current))
	g.dogfight.draw(dr, int(g.S.current))
