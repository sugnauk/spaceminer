extends RefCounted
## Break the base (field_jobs.gd type "assault"): a walled base on a plateau,
## laid out by big_gen.gd "fortress". You land out of range of it.
##
##   three ways in   the main gate (guards, two gun nests, a burnt crawler in
##                   the way), the cliff path past the lookouts and down to a
##                   breach, or the old mine, choked with rubble in two places
##   inside          three posts: the shield, the guns, the radio. Two have to
##                   go. What you leave running helps their commander: the
##                   shield halves what hits them, the guns keep the nests
##                   firing, the radio calls dropships
##   the commander   comes out of the command post when the second one stops
##   and back out    to your ship
##
## m.sv is what else the client wants, and it can be done at any time:
##   "charges"    three charges, blown once you are outside the wall
##   "plans"      off the desk by the command post, once their commander is down
##   "prisoners"  let them out of the cells: they fight beside you, and the pay
##                is by how many reach the ship
##
## Who is awake, the siren, the lights, the workers and the dogs: base_life.gd.
##
## The Burro (mech.gd) digs, shoves and drags in seconds what takes your hands
## most of a minute. It never fights, and they shoot at it.

const Big := preload("res://src/planets/big_gen.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Energy := preload("res://src/art/energy.gd")
const CROWD := 4                 # and the tier: the most who come for you at once
const Dropships := preload("res://src/planets/dropships.gd")
const SiteBunker := preload("res://src/stations/site_bunker.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const BaseLife := preload("res://src/planets/base_life.gd")
const POSTS := ["shield", "guns", "radio"]
const NAME := {"shield": "the shield", "guns": "the guns", "radio": "the radio"}
const DO := {"shield": "Shut the shield down", "guns": "Cut the guns' power", "radio": "Pull the radio's core"}
const NEED := 2
const SHUT_T := 7.0
const DIG := [30.0, 3.0]         # s by hand, s for the mech: each heap in the mine
const DRAG := [20.0, 3.0]
const SHOVE_T := 3.5
const PLANT_T := 2.6
const FREE_T := 5.0
const PLANS_T := 4.0
const PRISONERS := 3
const RADIO_FIRST := 45.0        # s of fighting before they call for help
const RADIO_T := 80.0
const SHIELDED := 0.5            # what gets through to the commander
const QUIET := 0.62              # how far they look while nothing is wrong
const HOME_R := 95.0
const BLOW_T := 3.0
const NAMES := ["Colonel Vane", "Brask the Elder", "Commander Ilse Rook", "Old Tarrow", "Major Quill", "Hester Drumm"]
const HELD := ["Pim", "Sorrel", "Dace", "Wren Halley", "Tobin"]

var h
var s
var g
var rng: RandomNumberGenerator
var f: Dictionary                # the place (big_gen.gd m.fort)
var sv := ""
var stage := "in"                # in, boss, out
var off := {}                    # which posts are shut down
var works: Array = []            # heavy work (field_jobs.gd heavy())
var jam := {}                    # the crawler: {p, from, to, k}
var boss = null
var loud := 0.0                  # s of fighting so far
var calls := 0
var call_t := RADIO_FIRST
var bombs: Array = []            # {p, k (post or ""), set, at}
var blown := -1.0
var mates: Array = []
var plans := false
var door := 0.0                  # the command post's shield, fading
var told := {}
var shook := false

func _init(hub):
	h = hub
	s = h.s
	g = h.g
	rng = h.rng

func start():
	f = s.map.fort
	sv = str(h.m.get("sv", "charges"))
	var tier: int = s.tier_n()
	_heavies()
	_garrison(tier)
	s.life = BaseLife.new(self, int(h.m.seed) ^ 0x11fe)
	for p in [s.ramp_p + Vector2(110, 30), f.gate + Vector2(-150, -120), f.door + Vector2(150, 34), f.work.radio + Vector2(60, 30)]:
		h.boxes.append({"p": s.clear_spot(p), "used": false})
	if sv == "charges":
		bombs = [{"p": f.tanks + Vector2(0, 26), "set": false, "name": "fuel tanks"}, {"p": f.command + Vector2(-54, 52), "set": false, "name": "command post"},
			{"p": f.radio + Vector2(-26, 32), "set": false, "name": "radio mast"}]
	s.objective.p = f.gate
	h.say("Quartermaster Bell", str(s.site.name), "You're down, and they haven't seen you. There's the gate, a path up the cliff on the west side, or the old mine on the east. %s Shut down two of the three posts in there and their commander will come out."
		% ("I've left a Burro by your ship." if s.mech != null and s.mech.lent else "Your Burro will be some use."))

func _heavies():
	for i in range(2):
		var p: Vector2 = f.dig[i]
		var r := Rect2(p - Vector2(66, 15), Vector2(132, 30))
		h.block(r, true, 900.0)
		works.append(h.heavy("dig%d" % i, p, DIG[0], DIG[1], "Dig through the rubble", "drill", func(): _dug(p, r), {"at": p, "r": 52.0}))
	var j: Rect2 = f.jam
	h.block(j, true, 900.0)
	jam = {"p": j.get_center(), "from": j.get_center(), "to": j.get_center() + Vector2(-150, 74), "k": 0.0, "on": false}
	works.append(h.heavy("jam", Vector2(j.get_center().x, j.end.y - 6.0), 0.0, SHOVE_T, "Shove the wreck aside", "clamp", func(): _shoved(j), {"r": 64.0, "mech": true}))
	var q := Rect2((f.drag as Vector2) - Vector2(44, 11), Vector2(88, 22))
	h.block(q, true, 900.0)
	works.append(h.heavy("drag", f.drag, DRAG[0], DRAG[1], "Drag the dead turret off the door", "clamp", func(): _dragged(q), {"r": 60.0}))

func heavies() -> Array:
	return works

func _work(id: String) -> Dictionary:
	for w in works:
		if str(w.id) == id:
			return w
	return {}

func _dug(p: Vector2, r: Rect2):
	h.block(r, false)
	for i in range(8):
		s.acts.smoke(p + Vector2(rng.randf_range(-56, 56), rng.randf_range(-10, 10)), 6.0, 1.3, true)
	g.audio.play("break", Vector2.ZERO)
	g.notify("The way through is open", h.GOOD)

func _shoved(r: Rect2):
	h.block(r, false)
	jam.on = true
	g.audio.play("break", Vector2.ZERO)
	g.notify("The gate is clear", h.GOOD)

func _dragged(r: Rect2):
	h.block(r, false)
	g.audio.play("clamp", Vector2.ZERO)
	g.notify("The door to the guns is clear", h.GOOD)

## Who holds it. The rooms are big_gen.gd's: 0 the yard, 1 the shield, 2 the
## radio and the cells, 3 the gate, 4 the cliff, 5 the mine's mouth.
func _garrison(tier: int):
	var posts := [3, 3, 4, 4, 5, 5, 0, 0, 1, 1, 2, 2]
	for k in range((tier - 1) * 2):
		posts.append([0, 3, 1, 2, 4, 0][k % 6])
	for i in range(posts.size()):
		var ri: int = posts[i]
		var r: Rect2i = s.rooms[ri]
		var p := Vector2(r.position) * 24.0 + Vector2(rng.randf_range(0.15, 0.85) * r.size.x, rng.randf_range(0.2, 0.8) * r.size.y) * 24.0
		var role := ""
		if tier >= 2 and i > 1:
			role = "sniper" if ri == 4 and i % 2 == 0 and tier >= 3 else "?"
		var e: Dictionary = s.spawn_enemy(p, ri, role)
		if ri == 5:
			e.beat = i % 2           # they walk to the mine and back
	for i in range(3 if tier >= 3 else 2):
		_nest(f.nests[i], tier)

func _nest(p: Vector2, tier: int):
	var td: Dictionary = s.td()
	var e: Dictionary = s.spawn_enemy(p, 3, "turret")
	var u: Dictionary = SiteBunker.GUN
	e.merge({"p": p, "emplace": true, "rest": PI * 0.5, "face": PI * 0.5, "hp": float(u.hp) * float(td.hp) + 15.0 * tier, "dmg": float(u.dmg) * float(td.dmg), "range": float(u.range),
		"speed": 0.0, "shots": 0, "seen": false, "phase": rng.randf() * TAU, "name": "Gun nest", "nest": true}, true)
	e.max_hp = e.hp
	s.covers.append(Rect2(p - Vector2(9, 6), Vector2(18, 12)))

# -------------------------------------------------------------------- step

func inside(p: Vector2) -> bool:
	return Big.within(s.map, p, 0.98)

func fighting() -> bool:
	return s.enemies.any(func(e): return not e.dead and str(e.state) == "fight" and str(e.role) != "turret" and not e.get("surrendered", false) and e.p.distance_to(h.me()) < 700.0)

func step(dt: float):
	var war := fighting()
	if war:
		loud += dt
	if bool(jam.on) and float(jam.k) < 1.0:
		jam.k = minf(1.0, float(jam.k) + dt / 1.1)
		jam.p = (jam.from as Vector2).lerp(jam.to, smoothstep(0.0, 1.0, float(jam.k)))
		if float(jam.k) >= 1.0:
			h.block(Rect2((jam.p as Vector2) - (f.jam.size as Vector2) * 0.5, f.jam.size), true)
	s.life.step(dt)
	door = move_toward(door, 0.0 if off.has("shield") else 1.0, dt * 1.6)
	_radio(war, dt)
	_hints()
	if boss != null and stage == "boss" and not told.has("half") and float(boss.hp) < float(boss.max_hp) * 0.5 and not bool(boss.dead):
		told.half = true
		h.say(str(boss.name), str(s.site.name), "To me! Everyone who can still stand, to me!", h.BAD, true)
		for i in range(_room(2 + tier_half())):
			h.attacker((f.door if i % 2 == 0 else f.gate + Vector2(0, -60)) + Vector2(20 * i - 20, 30), boss.p, "")
	if boss != null and stage == "boss":
		s.objective.p = boss.p               # your marker stays on them
		if bool(boss.dead):
			_boss_down()
	if sv == "charges" and blown < 0.0 and stage == "out" and _primed() and not inside(h.me()):
		_blow()
	if blown >= 0.0:
		_booms(dt)
	if stage == "out" and _extra() and h.me().distance_to(s.ramp_p) < HOME_R and not s.leaving:
		_won()

## With the radio up, a fight that goes on brings dropships.
func _radio(war: bool, dt: float):
	if not war or off.has("radio") or calls >= (1 if s.tier_n() == 1 else 2) or stage == "out":
		return
	call_t -= dt
	if call_t <= 0.0:
		if _room(1) == 0:                # they are all on you already
			call_t = 8.0
			return
		call_t = RADIO_T
		calls += 1
		_drop(1 + (s.tier_n() + 1) / 2, h.me())
		g.notify("Their radio has called a dropship in" if str(h.m.foe) != "husk" else "Their beacon has called more of them up", h.BAD)

func tier_half() -> int:
	return s.tier_n() / 2

## How many more may join the fight, of n: never more at you at once than you
## could hold off with cover and a full pack.
func _room(n: int) -> int:
	var on_you: int = s.enemies.filter(func(e): return not e.dead and str(e.state) == "fight" and not e.get("nest", false)).size()
	return clampi(CROWD + s.tier_n() - on_you, 0, n)

func _drop(n: int, near_: Vector2, least := 0):
	n = maxi(least, _room(n))
	if n == 0:
		return
	var p: Vector2 = Dropships.spot(s, near_, 330.0)
	Dropships.call_in(s, str(h.m.foe), n, p, "", func(e): e.state = "fight")
	g.audio.play("alert", Vector2.ZERO)

func _hints():
	var me: Vector2 = h.me()
	if not told.has("mine") and me.distance_to(f.mouth) < 150.0:
		told.mine = true
		h.say("Quartermaster Bell", str(s.site.name), "That's the old mine. It comes out inside their wall, but it's full of rubble. The Burro will be through in seconds.")
	if not told.has("cliff") and me.distance_to(f.cliff[1]) < 190.0:
		told.cliff = true
		h.say("Quartermaster Bell", str(s.site.name), "Lookouts up here. Go round behind the rocks. The path comes down at a hole in the wall.")
	if not told.has("gate") and me.distance_to(f.gate) < 460.0 and me.y > f.gate.y and s.los(me, f.gate + Vector2(0, 40)):
		told.gate = true
		h.say("Quartermaster Bell", str(s.site.name), "Two guns on that gate, and something burnt out in the middle of it. The Burro could shove it aside.")
	if not told.has("in") and inside(me):
		told["in"] = true
		h.say("Quartermaster Bell", str(s.site.name), "You're in. Shield, guns, radio: any two. Whatever you leave running, their commander will use.")

func _shut(k: String):
	if off.has(k):
		return
	off[k] = true
	g.audio.play("explode", Vector2.ZERO, -8.0)
	s.shake = maxf(s.shake, 0.3)
	s.acts.smoke(f.work[k], 14.0, 1.4)
	g.notify({"shield": "The shield is down", "guns": "The guns are dead", "radio": "The radio is off the air"}[k], h.GOOD)
	if k == "guns":
		for e in s.enemies:
			if e.get("nest", false) and not e.dead:
				e.dead = true
				s.acts.smoke(e.p, 8.0, 1.2)
	s.alert_near(f.work[k], 260.0)
	if off.size() >= NEED and boss == null:
		_commander()                       # he comes himself, with whoever is left
	else:
		_come_and_see(k)

## A post that goes quiet brings a few of them out of the barracks to it.
func _come_and_see(k: String):
	if stage != "in":
		return
	var from: Vector2 = f.door + Vector2(-60, 40)
	if from.distance_to(f.work[k]) < 260.0:
		from = f.gate + Vector2(0, -60)
	var n := _room(2 + s.tier_n() / 2)
	for i in range(n):
		h.attacker(from + Vector2(rng.randf_range(-40, 40), rng.randf_range(-14, 14)), f.work[k], "" if i < 2 else "?")
	if off.size() < NEED and n > 0:
		g.notify("They've noticed: a squad is coming to see why", h.WARN)

func _commander():
	stage = "boss"
	s.objective.p = f.door
	var tier: int = s.tier_n()
	boss = s.spawn_enemy(f.door + Vector2(0, 12), 0, "")
	boss.boss = true
	boss.hp = (float(s.foe.hp) * 5.5 + 75.0 * tier + 40.0) * (1.0 if tier < 3 else 1.15)
	boss.max_hp = boss.hp
	boss.dmg = float(s.foe.dmg) * 1.5
	boss.name = str(h.m.get("boss", NAMES[int(h.m.seed) % NAMES.size()]))
	g.bosses.fit(boss, h.m)
	boss.state = "fight"
	for i in range(1 + tier / 2):
		var e: Dictionary = s.spawn_enemy(f.door + Vector2(-34 + 68 * (i % 2), 26 + 14 * i), 0, "heavy" if i == 0 and tier >= 3 and str(h.m.foe) != "husk" else "")
		e.state = "fight"
	var left_: String = POSTS.filter(func(k): return not off.has(k))[0] if off.size() < 3 else ""
	h.say(str(boss.name), str(s.site.name), {"shield": "You left my shield up. Come and waste your bullets.", "guns": "My guns still work. Come and stand in front of them.",
		"radio": "I still have a radio. You have about a minute to enjoy this.", "": "Everything I had here, you've broken. Fine. Just us."}[left_], h.BAD, true)
	if left_ == "radio":
		_drop(1 + (tier + 1) / 2, f.door, 1)
	g.audio.play("alert", Vector2.ZERO)

func _boss_down():
	stage = "out"
	s.objective.p = s.ramp_p
	h.say("Quartermaster Bell", str(s.site.name), "That was their commander! " + {"charges": "Set whatever charges you've got left and get outside the wall. I'll blow them from here.", "plans": "The plans should be on the desk by the command post. Take them and get out.",
		"prisoners": "Now get everyone back to your ship."}[sv])
	_drop(2 + tier_half(), f.gate.lerp(s.ramp_p, 0.45), 2)
	g.notify("The last of them are coming down between you and your ship", h.BAD)

## Is what else they wanted done?
func _extra() -> bool:
	match sv:
		"charges":
			return blown > BLOW_T
		"plans":
			return plans
	return true

func _primed() -> bool:
	return bombs.all(func(b): return bool(b.set))

func _blow():
	blown = 0.0
	g.notify("Blowing the charges", h.WARN)

func _booms(dt: float):
	var was := blown
	blown += dt
	for i in range(bombs.size()):
		var at := 0.7 + 0.75 * i
		if was < at and blown >= at:
			var p: Vector2 = bombs[i].p
			s.booms.append({"p": p + Vector2(0, -20), "r": 130.0, "t": 0.0, "a": rng.randf() * TAU, "gun": ""})
			s.blasts.append({"p": p, "t": 0.5, "r": 110.0})
			s.shake = maxf(s.shake, 1.0)
			g.audio.play("explode", Vector2.ZERO, -2.0)
			for e in s.enemies:
				if not e.dead and e.p.distance_to(p) < 110.0:
					s.hurt_enemy(e, 120.0, p, true, false)

func _won():
	var note := ""
	match sv:
		"prisoners":
			var n := mates.filter(func(a): return not a.down).size()
			if not mates.is_empty():
				h.m.freed = n
				note = "%d of %d prisoners out" % [n, PRISONERS]
			else:
				note = "the prisoners are still in there"
			h.m.reward = g.pay.tidy(float(h.m.reward) * (0.6 + 0.4 * n / float(PRISONERS)))
		"plans":
			note = "with their plans"
		"charges":
			note = "and there is not much left of it"
	h.say("Quartermaster Bell", str(s.site.name), "That base won't trouble anyone for a long time. Good work.")
	h.finish("%s is broken, %s" % [str(s.site.name), note])

func _free():
	var names: Array = HELD.duplicate()
	for i in range(PRISONERS):
		var p: Vector2 = s.clear_spot(f.work.cells + Vector2(-26 + 26 * i, 22))
		var nm: String = names.pop_at(rng.randi() % names.size())
		var a := {"name": nm, "p": p, "hp": 120.0 * float(s.td().dmg), "max_hp": 120.0 * float(s.td().dmg), "face": PI * 0.5, "walk": 0.0, "moving": false, "cool": rng.randf_range(0.2, 0.8), "to": p, "down": false,
			"slot": s.allies.size(), "marine": true, "join": true, "folk": Folk.armed(["overalls", "jacket", "dockhand"][i], int(h.m.seed) % 9000 + i * 31)}
		mates.append(a)
		s.allies.append(a)
	h.say(str(mates[0].name), str(s.site.name), "We thought nobody was coming. Their guns were on the wall in here, so now they're ours. Lead on.")
	s.alert_near(f.work.cells, 200.0)

# ------------------------------------------------------- what the hub asks

func guard(e: Dictionary, _mine: bool) -> float:
	if boss != null and is_same(e, boss) and not off.has("shield"):
		s.sparks.append({"p": e.p, "t": 0.15, "col": Color(0.5, 0.85, 1.0)})
		return SHIELDED
	return 1.0

func sight() -> float:
	if fighting():
		return 0.95
	return QUIET * (1.2 if s.driving() else 1.0)

func lost(_th: Dictionary, _from: Vector2):
	pass

func shot(_b: Dictionary, _q: Vector2):
	pass

func blast(_p: Vector2, _r: float, _dmg: float):
	pass

func strike() -> bool:
	return false

func pace() -> float:
	return 1.0

func lift() -> float:
	return 0.0

func lean() -> Vector2:
	return Vector2.ZERO

func heat() -> float:
	if stage == "boss":
		return 3.0
	if fighting():
		return 2.3
	return 0.8 if not inside(h.me()) else 1.4

func leaving() -> String:
	return "" if off.is_empty() and stage == "in" else "You took off with %s still standing" % str(s.site.name)

# ---------------------------------------------------------- near, use, text

func near() -> Dictionary:
	var me: Vector2 = h.me()
	var k: String = h.key()
	var w := by_hand()
	if not w.is_empty():
		return w
	w = h.box_near()
	if not w.is_empty():
		return w
	w = s.life.near()
	if not w.is_empty():
		return w
	for q in POSTS:
		if not off.has(q) and me.distance_to(f.work[q]) < 34.0 and (q != "guns" or bool(_work("drag").done)):
			if s.life.locked():
				return {"do": "", "at": f.work[q], "text": "Locked down while the siren sounds"}
			return {"do": "shut", "at": f.work[q], "ref": q, "text": "%s %s" % [k, DO[q]]}
	if sv == "prisoners" and mates.is_empty() and me.distance_to(f.work.cells) < 40.0:
		return {"do": "free", "at": f.work.cells, "text": "%s Cut the cells open" % k}
	if sv == "plans" and not plans and me.distance_to(f.desk) < 44.0:
		if stage != "out":
			return {"do": "", "at": f.desk, "text": "The plans are locked to their commander's code"}
		return {"do": "plans", "at": f.desk, "text": "%s Take the plans" % k}
	for b in bombs:
		if not bool(b.set) and me.distance_to(b.p) < 36.0:
			return {"do": "plant", "at": b.p, "ref": b, "text": "%s Set a charge by the %s" % [k, str(b.name)]}
	return {}

func by_hand() -> Dictionary:
	var w: Dictionary = h.by_hand()
	if not w.is_empty() and w.ref.has("mech"):
		if h.me().distance_to(f.gap) < 40.0:
			return {}                    # squeezing past it
		return {"do": "", "at": w.at, "text": "Too heavy for you: the Burro can shove it aside. There's room to squeeze past"}
	return w

func use(what: String, ref):
	if s.life.use(what, ref):
		return
	match what:
		"heavy":
			h.take_on(ref)
		"box":
			h.open_box(ref)
		"shut":
			h.hold("shut", f.work[ref], SHUT_T, str(DO[ref]), func(): _shut(str(ref)))
		"free":
			h.hold("free", f.work.cells, FREE_T, "Cutting the cells open", _free, 46.0, "cut")
		"plans":
			h.hold("plans", f.desk, PLANS_T, "Copying the plans", func():
				plans = true
				g.audio.play("contract", Vector2.ZERO, -6.0)
				g.notify("You have the plans", h.GOOD))
		"plant":
			h.hold("plant", ref.p, PLANT_T, "Setting the charge", func():
				ref.set = true
				g.notify("Charge set: %d of %d" % [bombs.filter(func(b): return bool(b.set)).size(), bombs.size()], h.GOOD))

func text() -> String:
	match stage:
		"in":
			if not inside(h.me()) and off.is_empty():
				return "Get into %s: the gate, the cliff path or the old mine" % str(s.site.name)
			return "Shut down two of the three: %s" % ", ".join(POSTS.map(func(k): return "%s%s" % [NAME[k], " (down)" if off.has(k) else ""]))
		"boss":
			return "Take down %s" % str(boss.name)
	match sv:
		"charges":
			if blown < 0.0:
				return "Get outside the wall" if _primed() else "Set the rest of the charges"
		"plans":
			if not plans:
				return "Take the plans from the desk by the command post"
		"prisoners":
			if mates.is_empty():
				return "Free the prisoners, then get back to your ship"
			return "Get the prisoners back to your ship"
	return "Get back to your ship"

func hud() -> Array:
	var out: Array = s.life.hud()
	if stage == "boss" and not off.has("shield"):
		out.append(["Their shield is still up: %s takes half of every hit" % str(boss.name), h.WARN])
	if fighting() and not off.has("radio") and calls < 1 and stage == "in":
		out.append(["Their radio is still on: a long fight brings a dropship", h.WARN])
	match sv:
		"charges":
			if blown < 0.0:
				out.append(["Charges set: %d of %d" % [bombs.filter(func(b): return bool(b.set)).size(), bombs.size()], h.TEAL])
		"prisoners":
			if mates.is_empty():
				out.append(["Prisoners in the cells, west side", h.TEAL])
			else:
				var up := mates.filter(func(a): return not a.down).size()
				out.append(["Prisoners with you: %d of %d%s" % [up, PRISONERS, ", help the others up" if up < PRISONERS else ""], h.GOOD if up == PRISONERS else h.WARN])
		"plans":
			if not plans:
				out.append(["The client wants the plans off the command post's desk", h.TEAL])
	return out

# ------------------------------------------------------------ playtest bot

## dev: the way the playtest bot goes in (--g-way gate, cliff or mine).
var bot_way := ""

func bot_goal() -> Vector2:
	if not h.toil.is_empty():
		return h.me()
	var me: Vector2 = h.me()
	if h.bot_box(420.0):
		return h.full_box()
	if bot_way == "":
		var args := OS.get_cmdline_user_args()
		var i := args.find("--g-way")
		bot_way = args[i + 1] if i >= 0 and i + 1 < args.size() else ["gate", "cliff", "mine"][int(h.m.seed) % 3]
	if stage == "in" and not inside(me) and not told.has("bot_in"):
		match bot_way:
			"cliff":
				for i in range(f.cliff.size()):
					if not told.has("c%d" % i):
						if me.distance_to(f.cliff[i]) < 70.0:
							told["c%d" % i] = true
							continue
						return f.cliff[i]
			"mine":
				for i in range(2):
					if not bool(_work("dig%d" % i).done):
						return (f.dig[i] as Vector2) + Vector2(0, 34)
		return f.gap if bot_way == "gate" else f.c
	told.bot_in = true
	if sv == "prisoners" and mates.is_empty():
		return f.work.cells + Vector2(0, 8)
	if stage == "in":
		for k in (["radio", "shield", "guns"] if bot_way != "mine" else ["guns", "shield", "radio"]):
			if not off.has(k):
				return f.work[k] + Vector2(0, 6) if k != "guns" or bool(_work("drag").done) else (f.drag as Vector2) + Vector2(0, 26)
	if stage == "boss":
		return boss.p
	for b in bombs:
		if not bool(b.set):
			return b.p + Vector2(0, 8)
	if sv == "plans" and not plans:
		return f.desk + Vector2(0, 20)
	return s.ramp_p

func bot_wants(what: String) -> bool:
	return what != ""

# ----------------------------------------------------------------- drawing

func draw(v):
	var t: float = s.t
	h.draw_boxes(v)
	s.life.draw_place(v)
	_house(v, "command", blown > 1.6, t)
	_house(v, "shield", off.has("shield"), t)
	_house(v, "guns", off.has("guns"), t)
	_house(v, "radio", off.has("radio") or blown > 2.4, t)
	if s.visible_at(f.cells, 90.0):
		v.put("vx_fo_cells" + ("_open" if not mates.is_empty() else ""), f.cells, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(f.cells), f.cells.y + 17.0)
	for i in range(2):
		var w: Dictionary = _work("dig%d" % i)
		if s.visible_at(w.p, 90.0):
			v.put("vx_fo_rubble_%d" % (2 if bool(w.done) else (1 if float(w.k) > 0.45 else 0)), w.p, 0.0, 1.35, Color(0, 0, 0, 1), s.ground_lift(w.p), w.p.y + (-20.0 if bool(w.done) else 0.0))
	if s.visible_at(jam.p, 130.0):
		var jz: float = s.ground_lift(jam.p)
		var shake := sin(t * 40.0) * 0.8 if float(_work("jam").k) > 0.0 and not bool(jam.on) and s.mech != null and not s.mech.work.is_empty() else 0.0
		v.put("vx_cv_wreck_haul", (jam.p as Vector2) + Vector2(shake, 0), PI * 0.5 + 0.35 * float(jam.k), (f.jam.size.x as float) / 78.0, Color(0, 0, 0, 1), jz, (jam.p as Vector2).y + 20.0)
	var dg: Dictionary = _work("drag")
	if s.visible_at(f.drag, 120.0):
		var to: Vector2 = (f.drag as Vector2) + (Vector2(-92, 18) if bool(dg.done) else Vector2.ZERO)
		dg.at = (dg.get("at", f.drag) as Vector2).lerp(to, 0.08)
		v.put("vx_fo_deadgun", dg.at, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(dg.at), (dg.at as Vector2).y)
	for b in bombs:
		if s.visible_at(b.p, 30.0) and blown < 0.7:
			var z: float = s.ground_lift(b.p)
			if bool(b.set):
				v.put("vx_cv_charge", b.p, 0.3, 0.8, Color(0, 0, 0, 1), z, b.p.y)
				h.lamp(v, b.p, 10.0, 40.0, Color(1.0, 0.25, 0.15), 1.0 if fmod(t, 0.8) < 0.25 else 0.15)
	if door > 0.02 and s.visible_at(f.command, 160.0):
		_fence(v, t)
	if boss != null and not bool(boss.dead) and not off.has("shield"):
		Energy.shell(v, boss.p, 17.0, v.energy(Color(0.4, 0.8, 1.0)), t, s.ground_lift(boss.p) + 12.0, boss.p.y + 3.0)
	for i in range(bombs.size()):
		if blown > 0.7 + 0.75 * i and s.visible_at(bombs[i].p, 80.0):
			for k in range(3):
				var q: Vector2 = (bombs[i].p as Vector2) + Vector2(-24 + 24 * k, -8 + 6 * (k % 2))
				Blasts.flame(v, q, t + k * 1.7 + i, 0.9 + 0.25 * k, 0.0, s.ground_lift(q) + 2.0, q.y + 2.0)

## The shield round the command post: a fence of light between its corners.
func _fence(v, t: float):
	var tint: Color = v.energy(Color(0.35, 0.75, 1.0))
	var z: float = s.ground_lift(f.command)
	var pts: Array = [Vector2(-92, 44), Vector2(-34, 66), Vector2(40, 66), Vector2(94, 44), Vector2(98, -40), Vector2(-98, -40)]
	for i in range(pts.size()):
		var a: Vector2 = f.command + (pts[i] as Vector2) * door
		var b: Vector2 = f.command + (pts[(i + 1) % pts.size()] as Vector2) * door
		Energy.orb(v, a, 7.0 + sin(t * 4.0 + i), tint, t + i * 0.3, z + 30.0, a.y + 2.0)
		if i != 1 or boss == null:           # the door lets its own people through
			Energy.bolt(v, a, b, tint, int(t * 7.0) + i * 13, 0.7, z + 18.0, 0.0, maxf(a.y, b.y))
			Energy.bolt(v, a, b, tint, int(t * 6.0) + i * 29, 0.7, z + 36.0, 5.0, maxf(a.y, b.y))
	h.lamp(v, f.command + Vector2(0, 60), 30.0, 150.0, Color(0.4, 0.75, 1.0), 0.8)

func _house(v, k: String, dead: bool, t: float):
	var p: Vector2 = f[k]
	if not s.visible_at(p, 130.0):
		return
	var half: float = (f.solid[k] as Vector2).y * 0.5
	var z: float = s.ground_lift(p)
	v.put("vx_fo_%s%s" % [k, "_dead" if dead else ""], p, 0.0, 1.0, Color(0, 0, 0, 1), z, p.y + half)
	if dead:
		Blasts.flame(v, p + Vector2(10, half - 6.0), t + p.x, 0.5, 0.0, z + 12.0, p.y + half + 1.0)
		return
	match k:
		"shield":
			Energy.orb(v, p, 15.0 + sin(t * 3.0), v.energy(Color(0.4, 0.8, 1.0)), t, z + 58.0, p.y + half + 1.0)
			h.lamp(v, p, 60.0, 130.0, Color(0.4, 0.75, 1.0), 0.9 + 0.2 * sin(t * 5.0))
		"guns":
			h.lamp(v, p + Vector2(0, 40), 20.0, 90.0, Color(1.0, 0.45, 0.2), 0.7 + 0.2 * sin(t * 7.0))
		"radio":
			h.lamp(v, p, 100.0, 90.0, Color(1.0, 0.2, 0.15), 1.1 if fmod(t, 1.6) < 0.5 else 0.2)

func fx():
	s.life.fx()
	for w in works:
		if not bool(w.done) and float(w.k) > 0.0 and s.visible_at(w.p, 40.0):
			h.ring(w.p, float(w.k), h.TEAL, 18.0)

func over_hud():
	h.label_boxes()
	s.life.over_hud()
	if stage == "in":
		for k in POSTS:
			if not off.has(k) and s.visible_at(f.work[k], 40.0) and h.me().distance_to(f.work[k]) > 60.0:
				h.label(f.work[k], {"shield": "Shield", "guns": "Guns", "radio": "Radio"}[k], h.TEAL, 84.0)
		if s.visible_at(f.breach, 40.0) and not inside(h.me()):
			h.label(f.breach, "A hole in the wall", h.TEAL, 60.0)
		if s.visible_at(f.mouth, 40.0) and not bool(works[0].done):
			h.label(f.mouth, "The old mine", h.TEAL, 60.0)
	for b in bombs:
		if not bool(b.set) and inside(h.me()) and s.visible_at(b.p, 40.0):
			h.label(b.p, "Charge here", h.WARN, 40.0)
