extends "res://src/stations/larder_site.gd"
## The Larder, where the Swarm keeps whoever it takes alive (careers/law.gd
## HOUSES.swarm), on foot. No sentence and no clock: you wake in a cell of wax
## and there is one way out.
##
##  * Your cell: STRIPS strips of wax. Tear one on the heartbeat (TEAR_T
##    seconds of it) and nothing hears; off it, somebody comes, and after
##    HEARD_MAX of those they seal it again.
##  * The comb: prisoners are let out to feed, so walking about is nobody's
##    business. Running is. Four of them each know a piece of the way.
##  * Anywhere else you are meat out of its cell, unless you smell of them:
##    squeeze a gland in the moulting room and for SCENT_T seconds they take you
##    for one of theirs. Run, or bump a sleeper, and they don't.
##  * The vats: one of them has grown your shape. It wakes when you come in,
##    and scent doesn't fool it (larder_site.gd, `dbl`). The gullet is the way
##    on (larder_gullet.gd).
##  * Hands on you: back in your cell. After law.RANSOM_AFTER times a trader
##    offers to buy you out, at the feeder.
## Scene mode "larder" (law.ensure_mode()).

const K := {"w": 104, "h": 66, "rooms": [["The comb", Vector2(36, 21), Vector2(25, 9.4)], ["The blood room", Vector2(82, 18), Vector2(9.5, 7.2)], ["The moulting room", Vector2(12, 49), Vector2(8.0, 6.6)],
	["The sleeping hall", Vector2(41, 50), Vector2(14.5, 7.4)], ["The vats", Vector2(75, 45), Vector2(10.5, 8.0)], ["The gullet", Vector2(95, 56), Vector2(5.2, 4.8)]],
	"links": [[0, 1, [Vector2(63, 17), Vector2(70, 17)], true], [0, 2, [Vector2(15, 32), Vector2(11, 40)], false], [0, 3, [Vector2(40, 33), Vector2(41, 40)], true],
		[2, 3, [Vector2(21, 52), Vector2(27, 52)], false], [3, 4, [Vector2(57, 49), Vector2(62, 47)], true], [1, 4, [Vector2(82, 28), Vector2(79, 36)], true], [4, 5, [Vector2(85, 50), Vector2(89, 54)], true]]}
const CELLS := 12
const YOURS := 5
const STRIPS := 4
const TEAR_T := 1.3              # s after a beat in which nothing hears you
const HEARD_MAX := 2
const SCENT_T := 80.0
const GLAND_T := 45.0            # s until a gland fills again
const BUMP := 19.0
const CRACK_T := 2.6             # s from the first crack in the vat until it is out
const CRACK_R := 250.0
const VAT := Vector2(77.4, 40.4)
const DOWN := Vector2(96.4, 56.4)
## job, x, y, facing, name, the piece they know.
const CAPTIVES := [
	["engineer", 30.0, 23.0, 0.2, "Marlow Reyes", "They don't know a face from a boot. They go by smell. There's a room down the left-hand tunnel where they shed, with glands as big as your head. Squeeze one over you and you're one of them, for a minute or so."],
	["officer", 41.8, 24.0, 2.9, "Hana Sorrel", "The hall below is where they sleep. Walk through it, never run, and don't touch one. Only food runs."],
	["engineer", 33.6, 26.4, -1.2, "Piet Aldous", "They took blood from you, didn't they? Past the hall are the vats. What grew from mine had my hands. It won't care what you smell of."],
	["medic", 22.0, 22.0, 0.4, "Ines Tamm", "Beyond the vats it's a throat, all the way down to a split in the shell. The doors open on the heartbeat. They tie the ships up out there until they get round to eating them."]]

var cell_p := Vector2.ZERO
var strips := 0
var heard := 0
var captives: Array = []         # {who, p, face, name, say, told}
var scent := 0.0
var crack := -1.0                # s since your vat began to go
var fade := 0.0
var fading := {}
var smelt := false               # said once: it is wearing off

func plan_map() -> Dictionary:
	return K

func torn() -> bool:
	return bool(jail().get("torn", false))

func _floor():
	for q in tiles:
		var wax: bool = gr.place(q.x, q.y) in ["The comb", "The moulting room", "The blood room"]
		statics.append([("vx_vl_floor_%d%d" if wax else "vx_vn_floor_%d%d") % [q.x % 4, 3 - q.y % 4], (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, -2.4, -10000.0 + q.y])

func furnish():
	_comb()
	_blood()
	_moult()
	_hall()
	_vats()
	deco(5, [["stalk", 1], ["bones", 1]])
	player.p = home_p()
	player.face = 1.4

func home_p() -> Vector2:
	return cell_p + Vector2(0, 1.5 * T)

func _comb():
	for n in range(CELLS):
		var x := 14.6 + n * 3.9
		var y := 21.0 - 9.4 * sqrt(maxf(0.0, 1.0 - pow((x - 36.0) / 25.0, 2.0)))
		if n == YOURS:
			cell_p = Vector2(x, y + 0.2) * T
		else:
			thing("vx_vl_cell" + ("_empty" if n in [2, 9] else ["", "_v2", "_v3"][n % 3]), x, y + 0.2, 6.0)
		covers.append(Rect2(Vector2(x - 1.7, y - 1.0) * T, Vector2(3.4, 1.7) * T))
		glow(x, y + 1.4, 3.0, HONEY, 0.8)
		for s in [-1.0, 1.0]:
			thing("vx_vl_comb" + ["", "_v2", "_v3", "_v4"][(n + int(s > 0)) % 4], x + s * 1.8, y - 0.3, -12.0)
	for q in [[12.6, 20.6], [59.6, 20.2]]:
		thing("vx_vl_comb_v2", q[0], q[1], -6.0)
	thing("vx_vl_feeder", 36, 21.5, 10.0)
	statics.append(["vx_vl_drip", Vector2(36, 23.6) * T, 0.0, RUST_SLOT, 0.2, -8000.0])
	glow(36, 23.4, 5.0, HONEY, 1.0)
	for q in CAPTIVES:
		captives.append({"who": Folk3.make(q[0], hash([q[1], q[2]])), "p": Vector2(q[1], q[2]) * T, "face": q[3], "name": q[4], "say": q[5], "told": false})
	bug("gunner", [[50, 23, 6.0, 2.8], [54.6, 25.4, 5.0, 2.4], [46, 20.4, 4.0, 1.2]])
	bug("gunner", [[27, 26.6, 7.0, -0.5], [24, 19.8, 6.0, 0.7]])
	bug("brute", [[40, 28.6, 9.0, -1.2], [32, 29, 7.0, -1.6]])
	for q in [[23.0, 18.6, "pillar"], [49.0, 18.4, "pillar_v2"], [28.4, 27.4, "heap"], [46.0, 26.6, "heap_v2"], [16.4, 24.0, "heap"], [55.4, 21.6, "heap"], [44.4, 20.4, "polyp"], [26.6, 22.6, "bones"], [52.0, 26.0, "husk"], [18.6, 19.6, "polyp"]]:
		thing("vx_vn_" + str(q[2]), q[0], q[1])
	for q in [[25.0, 24.6], [47.6, 23.0], [33.0, 28.0], [54.0, 24.4], [17.0, 21.6], [40.0, 18.0]]:
		statics.append(["vx_vn_vein" + ["", "_v2", "_v3"][int(q[0]) % 3], Vector2(q[0], q[1]) * T, q[0], RUST_SLOT, -0.6, -8900.0])
		statics.append(["vx_vn_slime" + ["", "_v2"][int(q[0]) % 2], Vector2(q[0] + 2.0, q[1] - 1.0) * T, q[0], RUST_SLOT, -0.6, -8890.0])
	for q in [[24, 24], [36, 27], [48, 24], [18, 20], [54, 21]]:
		glow(q[0], q[1], 6.5, HONEY, 0.6)
	use("tear", home_p(), 0.45, "Tear at the wax", "Tearing")
	use("ransom", Vector2(36, 23.4) * T, 1.2, "", "Saying yes")

## Where they take it from you.
func _blood():
	for x in [79.0, 85.6]:
		thing("vx_vl_seat", x, 17.4, 4.0)
	glow(82, 18.6, 5.6, BLOOD, 1.0)
	for q in [[75.4, 14.6], [89.4, 15.0]]:
		thing("vx_vn_artery", q[0], q[1])
	bug("officer", [[82.2, 20.2, 8.0, -1.4], [77.4, 20.6, 4.0, 2.6], [87.0, 20.4, 4.0, 0.4]])
	deco(1, [["stalk", 2], ["heap", 1]])

func _moult():
	for q in [[8.0, 46.6, ""], [11.2, 45.0, "_v2"], [16.4, 47.4, ""], [7.4, 51.4, "_v2"], [15.0, 53.0, ""]]:
		thing("vx_vl_skin" + str(q[2]), q[0], q[1])
	for q in [[13.6, 45.4], [10.6, 49.6]]:
		var p := Vector2(q[0], q[1]) * T
		covers.append(Rect2(p - Vector2(15, 11), Vector2(30, 22)))
		use("gland", p + Vector2(0, 24), 1.4, "Squeeze the gland over yourself", "Squeezing", {"at": p, "mark": true, "wet": 0.0})
		glow(q[0], q[1] + 0.8, 3.4, VIOLET, 0.8)
	thing("vx_vl_musk_dry", 17.0, 50.6)
	deco(2, [["husk", 1], ["husk_v2", 2], ["bones", 1]])

func _hall():
	for q in [[31.4, 47.0], [36.6, 45.6], [42.4, 45.2], [48.0, 46.6], [32.6, 53.4], [38.4, 54.6], [45.0, 54.4], [50.6, 52.4]]:
		var p := Vector2(q[0], q[1]) * T
		props.append(["vx_vn_roost" + ("" if int(q[0]) % 2 else "_v2"), p, 0.0, RUST_SLOT, 0.0, p.y - 16.0])
		covers.append(Rect2(p + Vector2(-26, -24), Vector2(52, 12)))
		if int(q[0]) != 42:
			bug(["gunner", "gunner", "leaper"][int(q[0]) % 3], [[q[0], q[1] + 0.1, 9.0, -PI * 0.5]], true)
	glow(41, 50, 8.0, DUSK, 0.62)
	bug("gunner", [[37.0, 49.8, 5.0, 0.2], [46.0, 50.0, 5.0, 2.9]])
	deco(3, [["stalk_v2", 3], ["pillar", 1]])

func _vats():
	for q in [[68.6, 42.2], [73.0, 40.2], [81.6, 42.4]]:
		thing("vx_vn_vat" + ["", "_v2", "_v3"][int(q[0]) % 3], q[0], q[1], 6.0)
		glow(q[0], q[1] + 0.8, 3.4, VIOLET, 0.8)
	covers.append(Rect2(VAT * T - Vector2(23, 18), Vector2(46, 34)))
	glow(VAT.x, VAT.y + 1.4, 4.4, Color(0.8, 0.6, 1.0), 1.1)
	bug("spitter", [[71.0, 47.6, 8.0, -0.6], [77.0, 49.8, 6.0, -1.2]])
	deco(4, [["stalk_violet", 2], ["heap", 2]])

# ------------------------------------------------------------- your cell

func step_player(dt: float):
	if not fading.is_empty():
		player.moving = false
		return
	if not torn():
		player.moving = false
		player.p = home_p()
		return
	super(dt)

## One strip: on the beat nothing hears it.
func _tear():
	var quiet: bool = beat < TEAR_T + 0.45
	strips += 1
	feel.sound("dry", -2.0, 0.6)
	shake = maxf(shake, 0.15)
	if not quiet:
		heard += 1
		brood._sound("brood_hiss", home_p(), -4.0)
		if heard >= HEARD_MAX:
			strips = 0
			heard = 0
			g.notify("One of them seals the wax again. Tear it on the heartbeat", Color("#ff6b4a"))
			return
		g.notify("Something heard that. Wait for the heartbeat", Color("#ffb347"))
	if strips >= STRIPS:
		jail().torn = true
		g.audio.play("discover", Vector2.ZERO, -6.0)
		g.notify("You're out. Walk: they only look up when somebody runs", Color("#8fe07a"))

# ------------------------------------------------------------ scent, sight

func masked() -> bool:
	return scent > 0.0

func offence() -> bool:
	if not torn() or not fading.is_empty():
		return false
	return running() or not masked() and place_now() != "The comb"

func step_enemy(e: Dictionary, dt: float):
	if e.get("asleep", false) and not e.has("rouse") and masked() and not running() and (e.p as Vector2).distance_to(player.p) > BUMP:
		e.moving = false
		e.stir = maxf(0.0, float(e.stir) - 0.11 * dt)
		return
	if masked() and e.get("asleep", false) and not e.has("rouse") and player.moving and (e.p as Vector2).distance_to(player.p) <= BUMP:
		e.stir = 1.0
	super(e, dt)

func spot(e: Dictionary):
	if fading.is_empty():
		super(e)

func shows_sight() -> bool:
	return offence()

func held_still() -> bool:
	return not fading.is_empty()

func seized(_e: Dictionary):
	send_back()

## However you go down in here, they want you alive.
func die():
	send_back()

func send_back():
	if not fading.is_empty() or leaving:
		return
	for u in uses:
		u.on = false
		u.t = 0.0
	fading = {"t": 0.0, "sent": false}
	g.audio.play("slam", Vector2.ZERO, -2.0)

func _step_fade(dt: float):
	if fading.is_empty():
		fade = maxf(0.0, fade - dt * 2.0)
		return
	fading.t = float(fading.t) + dt
	fade = minf(1.0, float(fading.t) * 2.5)
	if float(fading.t) > 0.7 and not fading.sent:
		fading.sent = true
		law().caught_out()
		player.hp = g.personal.max_hp()
		player.p = home_p()
		cam = player.p
		strips = 0
		heard = 0
		scent = 0.0
		crack = -1.0
		dbl = {}
		for e in enemies:
			e.know = 0.0
			e.notice = 0.0
			e.erase("path")
			e.erase("seen")
			if e.has("bed"):
				e.merge({"asleep": true, "stir": 0.0, "p": e.bed, "face": -PI * 0.5}, true)
				e.erase("rouse")
	if float(fading.t) > 1.1:
		fading = {}

# ---------------------------------------------------------------- the vats

func _step_vat(dt: float):
	if crack < 0.0:
		if (player.p as Vector2).distance_to(VAT * T) < CRACK_R and place_now() == "The vats":
			crack = 0.0
			brood._sound("brood_fill", VAT * T, 2.0)
			g.combat.alert("Your shape opens its eyes", Color("#ff6a5a"), true, "Run")
		return
	var was := crack
	crack += dt
	if was < CRACK_T and crack >= CRACK_T:
		g.audio.play("break_big", Vector2.ZERO, -2.0)
		shake = maxf(shake, 0.6)
		acts.smoke(VAT * T + Vector2(0, 14), 6.0, 1.2, true)
		set_double(clear_spot(VAT * T + Vector2(0, 34)), 1.5)

func go_down():
	if leaving:
		return
	leaving = true
	law().breakout_started()
	g.audio.play("acid_splash", Vector2.ZERO)
	g.scenes.switch(law().GULLET_MODE, {"label": "THE GULLET", "sub": "The Larder"})

# ----------------------------------------------------------------- the frame

func step_site(dt: float):
	_step_fade(dt)
	super(dt)
	_step_plan()
	if scent > 0.0:
		scent = maxf(0.0, scent - dt)
		if scent <= 12.0 and not smelt:
			smelt = true
			g.notify("The scent is wearing off", Color("#ffb347"))
	for u in uses:
		if str(u.k) == "gland":
			u.wet = maxf(0.0, float(u.wet) - dt)
	if not torn() or not fading.is_empty():
		return
	_step_vat(dt)
	if (player.p as Vector2).distance_to(DOWN * T) < 34.0:
		go_down()

func _step_plan():
	if t < 1.5 or jail().has("plan"):
		return
	jail().plan = 1
	law().tell({"id": "tipoff", "icon": "cell", "col": Color("#ffd27a"), "cap": "The Larder  ·  mission", "title": "Get out of the Larder", "secs": 14.0,
		"body": "Nobody serves time here. They keep you alive until they need you.",
		"facts": [["cell", "Tear your cell open on the heartbeat: nothing hears you then"], ["badge", "Talk to the others at the feeder. Each of them knows a piece of the way"]]})

func can_use(u: Dictionary) -> bool:
	if not fading.is_empty() or bool(u.shut):
		return false
	match str(u.k):
		"tear":
			return not torn()
		"gland":
			return torn() and float(u.wet) <= 0.0
		"ransom":
			return torn() and law().ransom_open()
	return true

func reach_of(_u: Dictionary) -> float:
	return 34.0

func used(u: Dictionary):
	match str(u.k):
		"tear":
			_tear()
		"gland":
			u.wet = GLAND_T
			scent = SCENT_T
			smelt = false
			brood._sound("acid_splash", u.p, -4.0)
			acts.smoke(player.p, 4.0, 0.9)
			g.notify("You smell like one of them. Walk like one", Color("#c9b0ff"))
		"ransom":
			leaving = law().pay_ransom()

func update_near():
	near = null
	prompt = ""
	if dead or not fading.is_empty():
		return
	super()
	if near is Dictionary and str(near.kind) == "use":
		if str(near.u.k) == "ransom" and not bool(near.u.on):
			prompt = g.controls.prompt("interact") + " Let the trader buy you out: %s CR" % g.fmt(law().ransom())
		return
	near = null
	prompt = ""
	if not torn():
		return
	for m in captives:
		if (player.p as Vector2).distance_to(m.p) < 34.0:
			near = {"kind": "captive", "m": m}
			prompt = g.controls.prompt("interact") + " Talk to %s" % str(m.name)

func interact():
	if near is Dictionary and str(near.kind) == "captive":
		near.m.told = true
		g.comms.say(str(near.m.name), "BESIDE YOU", str(near.m.say), Color("#ffd27a"))
		return
	super()

func step_text() -> Array:
	if dead or not fading.is_empty():
		return []
	if not torn():
		return ["Tear the wax", home_p()]
	if not dbl.is_empty() or crack >= 0.0 or place_now() in ["The vats", "The gullet"]:
		return ["Down the gullet", DOWN * T]
	if not captives.any(func(m): return m.told) and not masked():
		return ["Talk to %s" % str(captives[0].name), captives[0].p]
	if not masked() and not place_now() in ["The sleeping hall", "The blood room"]:
		var u := nearest("gland")
		if not u.is_empty():
			return ["Squeeze a gland", u.p]
	return ["On to the vats", Vector2(75, 46) * T]

func objective_text() -> String:
	if hunted():
		return "They know: get out of their sight"
	if not torn():
		return "Tear out of your cell: %d of %d strips" % [strips, STRIPS]
	if not dbl.is_empty() or crack >= 0.0:
		return "Run: down the gullet, %d m" % metres(DOWN * T)
	var next := step_text()
	return "%s, %d m" % [str(next[0]), metres(next[1])] if not next.is_empty() else "They have you"

func hint() -> String:
	if not torn():
		return "Now" if beat < TEAR_T else "Wait for the heartbeat"
	if law().ransom_open() and place_now() == "The comb":
		return "A trader will buy you out: say yes at the feeder"
	if not dbl.is_empty():
		return "It isn't fooled by scent. Doors stop it until the next beat"
	if masked():
		return "You smell like them for %d s. Don't run, don't touch one" % ceili(scent)
	if place_now() == "The comb":
		return "Walk. They only look up when somebody runs"
	return "Out here you are meat out of its cell: stay out of their sight"

# ------------------------------------------------------------------ drawing

func draw_hud():
	super()
	if fade > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, fade))

func _draw_sight(on: bool):
	if on:
		super.draw_fx()
		return
	var l := enemies
	enemies = enemies.filter(func(e): return e.get("asleep", false))
	super.draw_fx()
	enemies = l

func draw_fx():
	_draw_sight(offence())
	if not torn() and fading.is_empty():
		# the beat, over your cell: green while nothing hears
		var m := up_at(home_p(), 74.0)
		var quiet := beat < TEAR_T
		fx_node.draw_arc(m, 11.0, 0.0, TAU, 32, Color(0, 0, 0, 0.5), 5.0)
		fx_node.draw_arc(m, 11.0, -PI / 2, -PI / 2 + TAU * (1.0 - beat / beat_t()), 32, Color("#8fe07a") if quiet else Color("#ff6b4a"), 3.0)
		for i in range(STRIPS):
			fx_node.draw_circle(m + Vector2(-12 + i * 8, 19), 2.6, Color("#ffd27a") if i < strips else Color(0, 0, 0, 0.55))
	elif masked() and not dead:
		for i in range(5):
			var u := fposmod(t * 0.5 + i * 0.2, 1.0)
			fx_node.draw_circle(up_at(player.p + Vector2(sin(i * 2.1 + t) * 9.0, 0), 10.0 + 34.0 * u), 3.0 + 4.0 * u, Color(0.62, 0.46, 1.0, 0.3 * (1.0 - u) * minf(1.0, scent / 12.0)))

func draw_room(v):
	super(v)
	if visible_at(cell_p, 120.0):
		v.put("vx_vl_cell_torn" if torn() else "vx_vl_cell_empty", cell_p, 0.0, 1.0, NONE, 0.0, cell_p.y + 6.0)
	for m in captives:
		if visible_at(m.p, 40.0):
			var hot: bool = near is Dictionary and near.get("m") == m
			Folk3.draw(v, m.who, m.p, float(m.face), 0.0, m.p.y + 0.1, 0.0, false, Folk3.doing(m.who, "talk" if hot else "wait", t), "",
				Folk3.toward(m.p, float(m.face), player.p) if hot else Folk3.glance(m.who, t), 0.25 if hot else 0.0)
	for u in uses:
		if str(u.k) == "gland" and visible_at(u.at, 60.0):
			var full := float(u.wet) <= 0.0
			v.put("vx_vl_musk" if full else "vx_vl_musk_dry", u.at, 0.0, 1.0, NONE, 0.0, u.at.y)
			if full:
				v.add_light((u.at as Vector2) + Vector2(0, 10), 26.0, 90.0, VIOLET, 0.8 + 0.2 * sin(t * 1.6))
	var vp := VAT * T
	if visible_at(vp, 110.0):
		var on := crack < CRACK_T
		var sh := sin(t * 44.0) * 1.6 if on and crack >= 0.0 else 0.0
		v.put("vx_vl_vat" if on else "vx_vn_vat_dead", vp + Vector2(sh, 0), 0.0, 1.0, NONE, 0.0, vp.y + 6.0)
		if on:
			v.add_light(vp + Vector2(0, 22), 34.0, 120.0, VIOLET, 0.8 if crack < 0.0 else 1.6 + 0.6 * sin(t * 30.0))
