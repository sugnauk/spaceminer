extends RefCounted
## The escape pod (g.epod): the usual way out when your ship is lost. The seat
## fires you clear in a pod you can steer a little; a rescue comes for you
## within half a minute, and you wake at the station with the insurer's ship as
## before. pilot.die() starts it, combat.step_player() runs it in place of the
## claim wait, and _end() hands over to losses.tell() and pilot.wake().
##
##   * Who picks you up: a station you drift to (its dock radius), a friendly
##     ship already flying here if it can be there sooner than the tug
##     (a captain you know first, galaxy/captains.gd), or the rescue tug.
##   * Who gets there first, now and then: pirates outside the Core take you
##     alive (ransom, or they strip your wreck and set you down), the Vharr
##     shoot. Steer away from them and the rescue wins the race.
##   * Why you lose what you carry: thrown out at the last second, the pod fits
##     you in an emergency suit and nothing else, and the rest goes up with the
##     ship. Eject yourself in time (spread.gd) and there was time to grab it
##     all. If the pod is shot apart, you lose that too.
##   * GO_BACK (off: Angus chose "gone") leaves the gear in the wreck instead, as
##     a body box (losses.gd BOX_TIME, key "wreck:"): fly up slowly to get it
##     back; scavengers may be there.
##
## A fleet battle has its own pod (fleet_battle.gd eject()), a tutorial loss is
## free and skips this. Nothing here is saved but the box: load a game saved in
## the pod and you are at the station, waiting for your ship.
## Pictures: godot/tools/pod_shot.gd. Tests: group `mend`.

const E := preload("res://src/art/energy.gd")

const THRUST := 70.0
const TOP := 120.0
const DRAG := 0.22               # share of its speed lost a second
const KICK := 130.0              # how hard the ship throws it clear
const AUTO_T := 5.0              # the beacon calls by itself after this
const TUG_T := {"core": 9.0, "frontier": 13.0, "outer": 17.0}
const TUG_FROM := 1500.0
const FRIEND_R := 6000.0
const FRIEND_V := 520.0
const REEL_T := 1.4              # the last bit, on the tractor beam
const REEL_R := 70.0
const TUG := "vx_ship_kingfisher"

const HUNT_R := 1200.0           # hostiles this close may come for the pod
const GRACE := 3.0               # before they do
const GRAB_P := {"core": 0.0, "frontier": 0.45, "outer": 0.6}
const SHOOT_P := 0.35            # a Vharr ship opens fire on it
const GRAB_R := 46.0
const FIRE_R := 340.0
const HP := 100.0
const FIRE_DPS := 15.0
const DODGE := 0.35              # share that still hits while you cross their line
const RANSOM := [0.06, 500.0, 20000.0]     # share of your credits, least, most

const HELD_T := 45.0             # refuse with nothing on you and they sit on you this long

const GO_BACK := false           # gear waits in the wreck instead of burning with it
const PICK_R := 110.0            # your gear, from the wreck
const PICK_V := 90.0
const SCAV_R := 1500.0
const SCAV_AFTER := 150.0        # seconds before anyone finds the wreck
const SCAV_P := {"core": 0.0, "frontier": 0.35, "outer": 0.6}

const COL := Color("#8fd8ff")
const BAD := Color("#ff6b4a")
const GOOD := Color("#8fe07a")

var g
var pod := {}
var quick := false               # tests: settle it at once (also g.smoke, the mission bot)
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.randomize()

func on() -> bool:
	return not pod.is_empty()

func reset():
	pod = {}

func sec() -> String:
	return str(g.universe.security_of_planet(int(g.S.current)))

## Can a pod take you out here? Not from a free loss or a place with no sky.
func can() -> bool:
	return not g.guided.free_ship() and not g.deep.inside()

# ------------------------------------------------------------------- start

## Your ship is gone. d: {who, lost, how, out, aboard: items, extra, tale, flown, model}
func start(d: Dictionary):
	var at: Vector2 = g.S.player
	var box := {}
	var burnt: Array = []
	if not bool(d.out) and not go_back:
		burnt = g.losses.strip()
	elif not bool(d.out):
		box = g.loadout.make_box("wreck:%d" % int(float(g.S.play_time) * 10.0), "the wreck of your %s" % str(d.flown), int(g.S.current), at)
		box["model"] = str(d.model)
		box["t0"] = float(g.S.play_time)
	var foe := _hunter(at)
	var way := Vector2.from_angle(rng.randf() * TAU)
	if not foe.is_empty() and (foe.s.p as Vector2).distance_to(at) > 1.0:
		way = ((foe.s.p as Vector2).direction_to(at)).rotated(rng.randf_range(-0.5, 0.5))
	pod = d.duplicate()
	pod.merge({"t": 0.0, "p": at, "v": way * KICK, "a": way.angle(), "hp": HP, "box": box, "burnt": burnt, "foe": foe, "call": -1.0, "ship": {}, "reel": 0.0, "burn": 0.0,
		"rest": float(g.S.relaunch), "held": false}, true)
	g.S.relaunch = maxf(float(g.S.relaunch), 1.0)     # flag_down() while you are in it
	g.ship.autopilot = false
	if quick or g.smoke or g.damage.spread.auto:
		if not testing:
			_end("rescue")
		return
	g.audio.play("alert", Vector2.ZERO, -4.0)
	g.combat.alert("Pod away", BAD, false)
	g.notify(("You grabbed your gear on the way out" if d.out else "Only you and an emergency suit fit: your gear %s" % ("is in the wreck" if go_back else "went up with the ship")), BAD)

var testing := false             # tests fly it themselves
var go_back := GO_BACK

## Who would come for you: {s, kind: "grab" or "shoot"}, or {}.
func _hunter(at: Vector2) -> Dictionary:
	var best := {}
	var bd := HUNT_R
	for s in g.world().get("warships", []):
		if s.get("disabled", false) or float(s.hp) <= 0.0 or s.has("row") or s.get("scripted", false) or str(s.cls) == "pdturret" or not g.combat.foe_of_player(s):
			continue
		var d: float = (s.p as Vector2).distance_to(at)
		if d < bd:
			bd = d
			best = s
	if best.is_empty():
		return {}
	if str(best.fac) == "vharr":
		return {"s": best, "kind": "shoot"} if rng.randf() < SHOOT_P else {}
	if g.combat.is_pirate(best) or str(best.fac) == "rust":
		return {"s": best, "kind": "grab"} if rng.randf() < float(GRAB_P.get(sec(), 0.0)) else {}
	return {}

# -------------------------------------------------------------------- step

## In place of the claim wait (combat.step_player). `dir`: where you steer.
func step(dt: float, dir: Vector2):
	g.ship.autopilot = false
	g.S.relaunch = maxf(float(g.S.relaunch), 1.0)
	g.S.velocity = Vector2.ZERO
	if bool(pod.held):
		if g.ui != null and not g.smoke and not g.ui.modal.visible:
			_ask()
		return
	pod.t = float(pod.t) + dt
	if not (pod.ship as Dictionary).is_empty() and float(pod.reel) > 0.0:
		pod.reel = float(pod.reel) - dt
		pod.p = (pod.p as Vector2).lerp(pod.ship.p, minf(1.0, dt * 3.0))
		pod.v = Vector2.ZERO
		g.S.player = pod.p
		if float(pod.reel) <= 0.0:
			_end(str(pod.ship.kind))
		return
	dir = dir.limit_length(1.0)
	pod.burn = dir.length()
	var v: Vector2 = pod.v
	v += dir * THRUST * dt
	v -= v * DRAG * dt
	if v.length() > maxf(TOP, (pod.v as Vector2).length()):
		v = v.limit_length(maxf(TOP, (pod.v as Vector2).length()))
	pod.v = v
	pod.p = (pod.p as Vector2) + v * dt
	pod.a = lerp_angle(float(pod.a), dir.angle() if dir.length() > 0.1 else v.angle(), minf(1.0, dt * 3.0))
	g.S.player = pod.p
	if float(pod.t) > 2.0 and g.fuel.at_station():
		_end("station")
		return
	if float(pod.call) < 0.0 and float(pod.t) >= AUTO_T:
		call_rescue()
	_step_foe(dt)
	if on() and not pod.held:
		_step_ship(dt)

func call_rescue() -> bool:
	if not on() or float(pod.call) >= 0.0:
		return false
	pod.call = float(pod.t)
	var tug: float = float(TUG_T.get(sec(), 13.0))
	var f := _friend(tug)
	if not f.is_empty():
		pod.ship = f
	else:
		pod.ship = {"kind": "rescue", "name": "The rescue tug", "model": TUG, "p": (pod.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * TUG_FROM, "left": tug, "a": 0.0, "i": -1}
	g.notify("%s is coming for you: %d s" % [str(pod.ship.name), ceili(float(pod.ship.left))], GOOD)
	return true

## Somebody already flying here who can be there sooner than the tug.
func _friend(tug: float) -> Dictionary:
	var cap: Dictionary = g.captains.friend_near(pod.p, FRIEND_R) if g.get("captains") != null else {}
	if not cap.is_empty() and (cap.p as Vector2).distance_to(pod.p) / FRIEND_V < tug:
		var ag: Dictionary = g.traffic.agent(int(cap.id))
		return _hail(ag, "%s in the %s" % [str(cap.name), str(cap.call)], str(cap.model), cap.p, int(cap.i))
	var best := {}
	var bd := FRIEND_V * tug
	for a in g.traffic.agents_in(int(g.S.current)):
		if str(a.role) in ["bandit", "refugee"] or a.has("lead") or a.has("captain") or str(a.leg.k) != "fly" or str(a.get("fac", "")) == "vharr":
			continue
		if str(a.role) == "police" and g.law.wanted(g.db.system_of(int(g.S.current))) > 0:
			continue
		var w: Array = g.traffic.where(a)
		if w[0] == null:
			continue
		var d: float = (w[0] as Vector2).distance_to(pod.p)
		if d < bd:
			bd = d
			best = {"a": a, "p": w[0]}
	if best.is_empty():
		return {}
	return _hail(best.a, "A passing %s" % ({"hauler": "hauler", "courier": "courier", "miner": "mining ship", "police": "patrol"}.get(str(best.a.role), "ship")), str(best.a.model), best.p, -1)

## It breaks off its route for you, as a police ship does (traffic.engage()).
func _hail(a: Dictionary, called: String, model: String, p: Vector2, i: int) -> Dictionary:
	for k in [g.traffic.lane_in, g.traffic.lane_out]:
		if k.get(int(g.S.current), -1) == int(a.get("id", -2)):
			k.erase(int(g.S.current))
	if not a.is_empty():
		a.leg = {"k": "engaged", "wi": int(g.S.current), "t": 0.0, "dur": 60.0}
		a.plan = []
	return {"kind": "friend", "name": called, "model": model, "p": p, "left": maxf(4.0, p.distance_to(pod.p) / FRIEND_V), "a": p.direction_to(pod.p).angle(), "i": i, "id": int(a.get("id", -1)), "sc": float(a.get("sc", 0.9))}

func _step_ship(dt: float):
	var s: Dictionary = pod.ship
	if s.is_empty():
		return
	s.left = maxf(0.0, float(s.left) - dt)
	var to: Vector2 = pod.p
	var d: float = to.distance_to(s.p)
	s.a = lerp_angle(float(s.a), (to - s.p).angle(), minf(1.0, dt * 4.0))
	s.p = (s.p as Vector2).move_toward(to, maxf(160.0, d / maxf(0.3, float(s.left))) * dt)
	if (s.p as Vector2).distance_to(to) < REEL_R:
		pod.reel = REEL_T
		g.audio.play("clamp", Vector2.ZERO)

func _step_foe(dt: float):
	var f: Dictionary = pod.foe
	if f.is_empty() or float(pod.t) < GRACE:
		return
	var s: Dictionary = f.s
	if float(s.hp) <= 0.0 or s.get("disabled", false) or not (g.world().get("warships", []) as Array).has(s):
		_let_go()
		return
	if not f.has("v"):
		f["v"] = 92.0 + (s.p as Vector2).distance_to(pod.p) / 14.0
		s["scripted"] = true       # its own pilot leaves the stick alone (combat.step_world)
		g.combat.alert("A pirate is coming for your pod: steer away from it" if f.kind == "grab" else "The Vharr are firing on your pod: keep crossing their line", BAD, false)
	s.tid = -1
	var to: Vector2 = pod.p
	var line := (to - (s.p as Vector2)).normalized()
	var d: float = to.distance_to(s.p)
	s.a = line.angle()
	if f.kind == "grab":
		s.p = (s.p as Vector2) + line * float(f.v) * dt
		if d < GRAB_R:
			_caught()
		return
	if d > FIRE_R * 0.7:
		s.p = (s.p as Vector2) + line * float(f.v) * dt
	if d < FIRE_R:
		var across := absf((pod.v as Vector2).dot(line.orthogonal()))
		pod.hp = float(pod.hp) - FIRE_DPS * lerpf(1.0, DODGE, clampf(across / 80.0, 0.0, 1.0)) * dt
		if fmod(float(pod.t), 0.5) < dt:
			s["fx_t"] = float(g.time)
			s["fx_to"] = to + line.orthogonal() * (rng.randf_range(-30.0, 30.0) if across > 40.0 else 0.0)
		if float(pod.hp) <= 0.0:
			_end("killed")

func _let_go():
	if on() and not (pod.foe as Dictionary).is_empty():
		if pod.foe.has("v"):
			(pod.foe.s as Dictionary).erase("scripted")
		pod.foe = {}

# ------------------------------------------------------------------ pirates

func ransom() -> float:
	return roundf(minf(float(g.S.credits), clampf(float(g.S.credits) * RANSOM[0], RANSOM[1], RANSOM[2])))

func _caught():
	pod.held = true
	pod.v = Vector2.ZERO
	if not g.smoke:
		_ask()

func pay():
	if on() and pod.held:
		g.S.credits = float(g.S.credits) - ransom()
		_end("ransom")

func refuse():
	if on() and pod.held:
		_end("stripped")

func _ask():
	var ui = g.ui
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	ui.modal.add_child(v)
	v.add_child(ui.lbl("ESCAPE POD", 9, ui.C_DIM))
	v.add_child(ui.title_lbl("PIRATES HAVE YOUR POD", 22, BAD))
	var gear := "they take what you are carrying, then set you down at a station" if pod.out else "they take what is in your wreck, then set you down at a station" if go_back else "they hold you for %d seconds more before they set you down at a station" % int(HELD_T)
	v.add_child(ui.wrap_lbl("Pay and they leave you to the rescue. Refuse and %s." % gear, 10, ui.C_TEXT, 520.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)      # far apart: no misclicks
	v.add_child(row)
	row.add_child(ui.btn("Pay %s CR" % g.fmt(ransom()), func():
		ui.modal.hide()
		pay(), false, "", 11))
	row.add_child(ui.btn("Refuse, lose the gear" if pod.out or go_back else "Refuse, wait it out", func():
		ui.modal.hide()
		refuse(), false, "", 11))
	ui.modal.show()
	g.controls.focus_idx = 0
	g.controls.focus_surf = null

# --------------------------------------------------------------------- end

const ENDS := {
	"rescue": "The rescue tug picked up your pod.",
	"friend": "%s stopped for your pod.",
	"station": "Your pod drifted in to the station.",
	"ransom": "You paid the pirates, and the rescue tug picked up your pod.",
	"stripped": "Pirates took your gear and set you down.",
	"kept": "Pirates found nothing on you to take, and let you go in the end.",
	"killed": "Your pod was shot apart.",
}

func _end(how: String):
	var d := pod
	_let_go()
	pod = {}
	var ag: Dictionary = g.traffic.agent(int(d.ship.get("id", -1)))
	if not ag.is_empty():
		ag["at"] = d.ship.p          # a captain flies on from here (galaxy/captains.gd)
	var box: Dictionary = d.box
	if how == "stripped" and not d.out and not go_back:
		how = "kept"
	var line: String = str(ENDS[how]) % str(d.ship.name) if how == "friend" else str(ENDS[how])
	var you: Array = box.get("items", []) if not box.is_empty() else d.burnt
	var kept: bool = not box.is_empty() and not you.is_empty() and how in ["rescue", "friend", "station", "ransom"]
	if how in ["killed", "stripped"]:
		if bool(d.out):
			you = g.losses.strip()
			d.tale.out = false
		g.loadout.boxes().erase(box)
	if how == "killed" and not g.smoke:
		g.fx_explosion(d.p, 26.0, -1)
	if how == "friend" and int(d.ship.i) >= 0:
		g.captains.saved_you(int(d.ship.i))
	if how == "station":
		g.pilot.st().med_wi = int(g.S.current)
	g.S.relaunch = 0.0 if float(d.rest) <= 0.0 else maxf(0.5, float(d.rest) - float(d.t))
	if how == "kept":
		g.S.relaunch = float(g.S.relaunch) + HELD_T
	var tale: Dictionary = d.tale
	tale["pod"] = how
	tale["wreck"] = kept
	g.losses.tell("Ship lost" if how != "killed" else "Ship and pod lost", "%s %s" % [str(d.how), line], you.duplicate(true), d.aboard, d.extra, box if kept else {}, tale)
	if g.get("flagship") != null and g.flagship.respawn_aboard():
		g.combat.alert("%s You are aboard your %s" % [line, str(g.db.hull(int(g.S.hull_id)).name)], GOOD if how != "killed" else BAD)
		return
	g.pilot.wake(str(d.who), str(d.lost) if how != "kept" else "", line + (" You wake in the med bay" if how == "killed" else ""))

# --------------------------------------------------------------- your wreck

func wrecks() -> Array:
	return g.loadout.boxes().filter(func(b): return str(b.mid).begins_with("wreck:"))

static func at(b: Dictionary) -> Vector2:
	return Vector2(float(b.p[0]), float(b.p[1]))

## Every frame in flight: your gear, when you come back for it.
func step_wrecks():
	if on() or g.combat.flag_down():
		return
	for b in wrecks():
		if int(b.wi) != int(g.S.current):
			continue
		var d: float = at(b).distance_to(g.S.player)
		if d < SCAV_R and not b.get("seen", false):
			b["seen"] = true
			if float(g.S.play_time) - float(b.get("t0", 0.0)) > SCAV_AFTER and rng.randf() < float(SCAV_P.get(sec(), 0.0)):
				_scavengers(b)
		if d > PICK_R * 2.0:
			b.erase("full")
		if d < PICK_R and (g.S.velocity as Vector2).length() < PICK_V and not b.get("full", false):
			var got: Array = g.loadout.recover(b)
			if g.loadout.boxes().has(b):
				b["full"] = true
				g.notify("Your pack is full: the rest is still in the wreck", Color("#ffce69"))
			else:
				g.notify("You have your gear back: " + ", ".join(got.slice(0, 4)) + (" and more" if got.size() > 4 else ""), GOOD)

func _scavengers(b: Dictionary):
	for i in range(2 if sec() == "outer" else 1):
		var o: Dictionary = g.combat.spawn_pirate(int(b.wi), "fighter", at(b) + Vector2.from_angle(TAU * i / 2.0) * 150.0)
		o.aggro = true
		o.home = at(b)
	g.combat.alert("Scavengers are at your wreck", BAD)

# ------------------------------------------------------------------ on screen

## What the card over the pod says (ui/hud.gd): [title, body, button or ""].
func card() -> Array:
	var foe: Dictionary = pod.foe
	var s: Dictionary = pod.ship
	var body := "Steer with %s." % g.controls.fill("{move}")
	if foe.has("v"):
		body = "Pirates are coming for you. Steer away until help is here." if foe.kind == "grab" else "Pod hull %d%%. Cross their line of fire until help is here." % ceili(float(pod.hp))
	if float(pod.reel) > 0.0:
		body = "Got you. Coming aboard."
	elif not s.is_empty():
		body = "%s: %d s. %s" % [str(s.name), ceili(float(s.left)), body]
	return ["ESCAPE POD", body, g.controls.fill("{use}") + " Call for rescue" if float(pod.call) < 0.0 else ""]

func prompt() -> Dictionary:
	if not on() or float(pod.call) >= 0.0:
		return {}
	return {"kind": "pod", "text": "Call for rescue", "short": "CALL", "pos": null, "held": "", "run": call_rescue}

func marks() -> Array:
	return wrecks().map(func(b): return [str(b.mid), "Get your gear from %s" % str(b.site), Color("#ffce69"), int(b.wi), at(b), "YOUR WRECK"])

func draw_voxel(v):
	var t := float(g.time)
	for b in wrecks():
		var p := at(b)
		if int(b.wi) == int(g.S.current) and g.drawer.visible(p, 160.0) and not g.drawer.behind(p):
			_draw_wreck(v, b, p, t)
	if not on():
		return
	var lit := fmod(t, 0.9) < 0.18
	draw_pod(v, pod.p, float(pod.a), lit, float(pod.burn), t, 400.0)     # over its own ship's fireball
	var s: Dictionary = pod.ship
	if s.is_empty() or not v.has_sprite(str(s.model)):
		return
	var sc := float(s.get("sc", 0.9))
	v.put(str(s.model), s.p, float(s.a), sc)
	for e in v.anchor(str(s.model), "engine", s.p, float(s.a), sc):
		v.add_light(e - Vector2.from_angle(float(s.a)) * 6.0, 6.0, 46.0, COL, 1.0)
	if float(pod.reel) > 0.0:
		E.bolt(v, s.p, pod.p, v.energy(GOOD), int(t * 12.0), 0.3, 10.0, 6.0, (pod.p as Vector2).y + 12.0)

## The one pod model, for this and the fleet battle's.
static func draw_pod(v, p: Vector2, a: float, lit: bool, burn: float, t: float, over := 0.0):
	var nm := "vx_sf_pod" + ("_on" if lit else "")
	if not v.has_sprite(nm):
		return
	v.put(nm, p, a, 1.25, Color(0, 0, 0, 1), 6.0, p.y + over)
	if lit:
		v.add_light(p + Vector2.from_angle(a) * 10.0, 40.0, 90.0, Color(1.0, 0.25, 0.2), 2.2)
	if burn > 0.1:
		E.exhaust(v, p - Vector2.from_angle(a) * 26.0, a, 0.5 + 0.3 * burn, t, v.energy(Color("#cfe6ff"), -0.1, 0.6), 10.0)

func _draw_wreck(v, b: Dictionary, p: Vector2, t: float):
	var hull := str(b.get("model", ""))
	var two: Array = g.ffx.halves(hull) if v.has_sprite(hull) else []
	if two.is_empty():
		v.put("vx_wreck_medium", p, p.x * 0.013, 1.0)
	else:
		var a := p.x * 0.013 + t * 0.012
		for k in range(two.size()):
			var side := -1.0 if k == 0 else 1.0
			var ax := Vector2.from_angle(a)
			v.put(two[k], p + ax * (float(v.sprite(two[k]).off) + side * 13.0) + ax.orthogonal() * side * 8.0, a + side * 0.28, 1.0, v.engines(Color(0, 0, 0, 1), 2), 3.0 * (1.0 + sin(t * 0.5 + k * 2.0)))
	if fmod(t, 1.6) < 0.2:
		v.add_light(p, 30.0, 80.0, Color("#ffce69"), 1.8)
