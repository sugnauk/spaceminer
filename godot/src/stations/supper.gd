extends "res://src/stations/warbase_raid.gd"
## Supper at Mother Slake's table (Old Marlow's story, onfoot/crew_tales_own.gd;
## scene mode "supper"): the deck of Slake's Kitchens you can also dock at
## (lair_plans.gd, lair_deck.gd), walked as her guests.
##
##   in     from the berth up the ramp, along the cook line, to her room in the
##          bow. The guards watch you go by and nobody has a gun out: neither
##          do you
##   table  you sit down, and she has her say (PAGES, on ui/crew_talk.gd)
##   out    she has what she wants and would rather you stayed. The guards you
##          walked past are between you and the ship, more come from the vat
##          hall, and the ramp is shut until the kitchen hand at the lever
##          lifts it

const Lair := preload("res://src/stations/lair_plans.gd")
const LairDeck := preload("res://src/stations/lair_deck.gd")
const Own := preload("res://src/onfoot/crew_tales_own.gd")
const Look := preload("res://src/onfoot/crew_look.gd")
const Talk := preload("res://src/ui/crew_talk.gd")

const PIECE := {"theme": "pit", "kit": "den", "x0": 21, "x1": 103, "y0": 3, "y1": 46, "in": Vector2(68.5, 38.7), "from": Vector2(76.4, 22.0), "name": "Your berth", "hall": "#4a4038",
	"posts": [["The Slip", 0], ["The Ramp", 0], ["The Cook Line", 0], ["The Vat Hall", 0], ["The Drying Loft", 0], ["Slake's Table", 0]]}
const TABLE := Vector2(94.0, 26.0)
const GATE := Rect2(60, 33.6, 5, 1.0)          # across the ramp, once you are her guests for good
const LEVER := Vector2(59.0, 32.2)
const GATE_R := 190.0
const GATE_T := 1.6
const SIT_R := 44.0
const OUT_R := 60.0
const SQUADS_OUT := 2
## [footprint] of what stands about, as lair_deck.gd _place() has them.
const SIZE := {"pot": Vector2(62, 48), "still": Vector2(86, 28), "bench": Vector2(64, 24), "rack": Vector2(100, 8), "hung": Vector2(150, 40), "cage": Vector2(26, 20),
	"names": Vector2(100, 10), "pipes": Vector2(140, 10), "drums": Vector2(48, 32), "column": Vector2(20, 14), "crates": Vector2(32, 24), "loader": Vector2(20, 16), "seats": Vector2(30, 14)}
const LOW := ["bench", "drums", "crates", "seats", "loader"]       # you can shoot over these
const COOKS := [[31.6, 29.8], [41.4, 29.8], [47.0, 29.9], [61.0, 30.0], [69.2, 29.9], [77.0, 29.9], [36.2, 21.4], [64.0, 19.8]]
const PAGES := [
	{"lines": ["Sit. Not there, that's the cat's. Marlow, you've got old. I haven't, before you say anything. And this is the captain who lets you near a stove."], "say": ["We've brought the log", "Something smells good"]},
	{"lines": ["Thirty years I've cooked from that book. Every night I put it on the table and every night it's wrong, and they all say lovely, Mother, because they know what happens to the ones who don't.", "Give it here. Let me see your page."], "say": ["Marlow hands it to her"]},
	{"lines": ["Smoked salt. Smoked. You old fool. You never said, and I never asked. I thought you were keeping it from me."], "say": ["He thought you'd left him", "Then it's a fair swap for the book?"]},
	{"lines": ["Well. Now I know what, and I know how much. And so do the two of you. That's two more people than I like.", "You'll stay, I think. There's always washing up. Boys, see they don't get lost on the way to the door."], "say": ["Get up from the table"]}]
const GUEST := "You're her guest. Not in here"

var ph := "in"                   # in | table | out
var watch: Array = []            # {p, face, home, model, z}: the guards, before
var cooks: Array = []            # {who, p}
var slake := {}
var slake_p := Vector2.ZERO
var gate := 0.0                  # how far the ramp's shutter is up, once it has come down
var gate_box := Rect2()
var hand := {}                   # Tansy, at the lever
var hand_p := Vector2.ZERO
var called := false
var talk = null
var said := 0.0

## A room of its own, laid out by hand: no cover of big_rows.gd in it.
func low_kit() -> Dictionary:
	return {}

func deck_id() -> String:
	return "kitchens"

func whole_plan() -> Dictionary:
	return Lair.plan(deck_id())

func piece() -> Dictionary:
	return PIECE

func ld(nm: String) -> String:
	return "vx_ld_" + nm

func _dress():
	var whole := whole_plan()
	for m in whole.marks:
		var kind := str(m[0])
		var p := at_deck(Vector2(m[1], m[2]))
		var k: int = int(m[3]) if m.size() > 3 else 0
		match kind:
			"pad":
				statics.append([ld("pad"), p, 0.0, RUST_SLOT, 0.5, -8000.0])
				if k > 0:
					solids.append(Rect2(p - Vector2(66, 34), Vector2(132, 68)))
			"vat":
				statics.append([ld("vat"), p, 0.0, RUST_SLOT, 0.5, -8400.0])
				for s in [-1.0, 1.0]:
					solids.append(Rect2(p + Vector2(s * 72.0 - 44.0, -72.0), Vector2(88.0, 144.0)))
			"slake":
				slake_p = p + Vector2(0, -23)
				props.append([ld("chair"), p + Vector2(0, -38), 0.0, RUST_SLOT, 0.0, p.y - 38.0])
				props.append([ld("table"), p, 0.0, RUST_SLOT, 0.0, p.y])
				solids.append(Rect2(p - Vector2(49, 40), Vector2(98, 58)))
			_:
				var md_: String = {"crates": ["vx_int_crate_2x2", "vx_int_crates", "vx_int_cargo_box"][int(p.x) % 3], "loader": "vx_int_loader_bot", "seats": "vx_md_rust_table"}.get(kind,
					ld("%s_%d" % [kind, k]) if kind in ["pot", "bench", "rack"] else ld(kind))
				props.append([md_, p, 0.0, RUST_SLOT, 16.0 if kind == "cage" else 0.0, p.y])
				var sz: Vector2 = SIZE.get(kind, Vector2(32, 24))
				(covers if kind in LOW else solids).append(Rect2(p - sz * 0.5, sz))
	for l in whole.lamps:
		lamps.append(at_deck(Vector2(l[0], l[1])))
	for l in whole.lights:
		if str(l[4]) != Lair.RED:
			lamps.append(at_deck(Vector2(l[0], l[1])))
	lamps.append(exit_p)
	statics.append(["vx_int_floor_grate", exit_p, 0.0, RUST_SLOT, 1.0, -9000.0])
	for i in range(COOKS.size()):
		cooks.append({"who": Folk.make("chef" if i % 3 != 2 else "overalls", 40 + i), "p": at_deck(Vector2(COOKS[i][0], COOKS[i][1]))})
	gate_box = Rect2(at_deck(GATE.position), GATE.size * T)
	hand = Own.person("tansy")
	hand_p = at_deck(LEVER)
	slake = Own.person("slake")

func _goals():
	objective = {"kind": "supper", "p": at_deck(TABLE), "done": false, "taken": false}

## Her people, where they stand when you dock here too.
func _guards():
	for q in whole_plan().posts:
		var p := at_deck(Vector2(q[0], q[1]))
		if floor_at(p):
			watch.append({"p": p, "home": float(q[2]), "face": float(q[2]), "model": str(q[3])})

# --------------------------------------------------------------- the evening

func fire() -> bool:
	if ph == "out":
		return super()
	if t - said > 3.0:
		said = t
		g.notify(GUEST, GLOW.rust)
	return false

func grenade() -> bool:
	return super() if ph == "out" else fire()

func _step_alarm(dt: float):
	if ph != "out" or squads <= 0:
		return
	squad_t -= dt
	if squad_t > 0.0:
		return
	squads -= 1
	squad_t = SQUAD_GAP
	for k in range(2 + tier_n() / 2):
		var e := spawn_enemy(from + Vector2(rng.randf_range(-40, 40), rng.randf_range(-24, 24)), 3)
		e.state = "fight"
		e.hunt = true
	g.notify("More of them, out of the vat hall", GLOW.rust)

func step_mission(dt: float):
	_step_alarm(dt)
	if ph != "out":
		for w in watch:
			var d: Vector2 = player.p - (w.p as Vector2)
			w.face = lerp_angle(float(w.face), d.angle() if d.length() < LairDeck.WATCH_R else float(w.home), minf(1.0, dt * 2.6))
		return
	if not called and (player.p as Vector2).distance_to(gate_box.get_center()) < GATE_R:
		called = true
		g.audio.play("clamp", Vector2.ZERO)
		g.comms.say(str(hand.name), "At the lever", "Go on, quick! I never saw you. Tell him it needs more salt!", GLOW.rust, true)
	if called and gate < 1.0:
		gate = minf(1.0, gate + dt / GATE_T)
		if gate >= 1.0:
			solids.erase(gate_box)
			build_nav()
	if gate >= 1.0 and not objective.done and (player.p as Vector2).distance_to(exit_p) < OUT_R:
		objective.done = true
		g.audio.play("contract", Vector2.ZERO)

func check_objective():
	pass                         # step_mission() says when

func sit():
	ph = "table"
	talk = Talk.new(g, self, slake, {"pages": PAGES, "page": 0})
	talk.on_done = up
	add_child(talk)

## Up from the table: from here on you are not guests.
func up():
	talk = null
	ph = "out"
	alarm = true
	squads = SQUADS_OUT
	squad_t = SQUAD_GAP * 0.7
	for i in range(watch.size()):
		var w: Dictionary = watch[i]
		var role := "heavy" if str(w.model).contains("heavy") else ("sniper" if str(w.model).contains("sniper") else "")
		var e := spawn_enemy(w.p, clampi(i % rooms.size(), 0, rooms.size() - 1), role)
		e.p = w.p
		e.to = w.p
		e.face = w.face
		var near_table: bool = (w.p as Vector2).distance_to(player.p) < 330.0
		e.state = "fight" if near_table else "patrol"
		e.hunt = near_table
		e.notice = 1.0 if near_table else 0.0
	watch = []
	solids.append(gate_box)
	build_nav()
	objective.p = exit_p
	g.audio.play("alert", Vector2.ZERO)
	g.combat.alert("Supper's over. Get back to your ship", Color("#ff6b4a"), true, "Get out")
	relight()

## Nothing on the deck moves while she is talking.
func _process(dt: float):
	super(0.0 if talk != null and is_instance_valid(talk) else dt)

func update_near():
	if ph == "table":
		near = null
		prompt = ""
		return
	super()
	if ph == "in" and (player.p as Vector2).distance_to(at_deck(TABLE) + Vector2(0, 26)) < SIT_R:
		near = {"kind": "warbase"}
		prompt = g.controls.prompt("interact") + " Sit down"

func interact():
	if near is Dictionary and str(near.get("kind", "")) == "warbase":
		if ph == "in":
			sit()
		return
	super()

func exit_prompt() -> String:
	return g.controls.prompt("interact") + (" Aboard, and away" if objective.done else " Leave (she'll be offended, and you'll have to come back)")

func objective_text() -> String:
	if objective.done:
		return "Back aboard your ship"
	if ph != "out":
		return "Walk to Mother Slake's table, %d m, and sit down" % int((player.p as Vector2).distance_to(at_deck(TABLE)) / 10.0)
	if called or gate >= 1.0:
		return "The ramp is open. Get to your ship, %d m" % int((player.p as Vector2).distance_to(exit_p) / 10.0)
	return "Get out: along the cook line, down the ramp, %d m" % int((player.p as Vector2).distance_to(gate_box.get_center()) / 10.0)

# -------------------------------------------------------------------- light

func light_mood() -> String:
	return "lockdown" if ph == "out" else "outpost"

func lamp_light(i: int, p: Vector2) -> Array:
	if ph == "out" and i % 3 == 0:
		return [InteriorLight.RED, 0.9, 4.0]
	return [Color(0.78, 0.9, 0.5) if i % 2 == 0 else Color(1.0, 0.84, 0.58), 0.85, 4.2]

func edge_light(_q: Vector2i) -> Array:
	return [Color(0.55, 0.85, 0.3), 0.1]

func paint_light(lm):
	for l in whole_plan().lights:
		var c := Color(str(l[4]))
		lm.pool(at_deck(Vector2(l[0], l[1])), float(l[3]) * 0.9, c, 0.55 if str(l[4]) == Lair.RED else 0.6)
	lm.pool(at_deck(TABLE) + Vector2(0, 14), T * 5.0, Color(1.0, 0.86, 0.6), 1.0)
	lm.pool(exit_p, T * 3.0, Color(0.5, 1.0, 0.75), 0.8)

# --------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	for l in whole_plan().lights:
		var p := at_deck(Vector2(l[0], l[1]))
		if visible_at(p, float(l[3])):
			v.add_light(p, float(l[2]), float(l[3]), Color(str(l[4])), float(l[5]) * (0.9 + 0.1 * sin(t * 1.7 + p.x)))
	for w in watch:
		if visible_at(w.p, 60.0):
			v.put(str(w.model), w.p, float(w.face), 1.0, tint(RUST_SLOT), floor_rise(w.p), (w.p as Vector2).y + 0.1)
	for c in cooks:
		if visible_at(c.p, 60.0):
			# heads down behind the benches when the shooting starts
			Folk.draw(v, c.who, c.p, -PI * 0.5, floor_rise(c.p), (c.p as Vector2).y + 0.1, 0.0, false, "" if ph == "out" else Folk.doing(c.who, "serve", t + (c.p as Vector2).x), "sit" if ph == "out" else "")
	if visible_at(slake_p, 90.0):
		var d: Vector2 = player.p - slake_p
		Look.draw(v, slake, slake_p, PI * 0.5, float(LairDeck.BOSS.slake.up), slake_p.y + 0.2, {"arms": Folk.doing(Look.who(slake), "talk" if d.length() < 130.0 else "idle", t), "turn": clampf(angle_difference(PI * 0.5, d.angle()), -0.9, 0.9)})
	if ph == "out":
		_ramp(v)

## The shutter over the ramp, and who is holding it up.
func _ramp(v):
	var c := gate_box.get_center()
	if not visible_at(c, 160.0):
		return
	if gate < 1.0:
		for i in range(5):
			var p := at_deck(Vector2(GATE.position.x + 0.5 + i, GATE.position.y + 0.5))
			v.put("vx_ds_door_ew", p, 0.0, 1.0, tint(RUST_SLOT), gate * 40.0, p.y)
	v.add_light(c + Vector2(0, -10), 40.0, 120.0, Color(1.0, 0.3, 0.2).lerp(Color(0.5, 1.0, 0.7), gate), 1.0)
	Look.draw(v, hand, hand_p, (c - hand_p).angle() if called else PI * 0.5, 0.0, hand_p.y + 0.1, {"arms": Folk.doing(Look.who(hand), "serve", t) if called else "", "t": t})
