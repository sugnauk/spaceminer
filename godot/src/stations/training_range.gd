extends "res://src/stations/set_piece.gd"
## The firing range of your home base (scene mode "range"; you come in from the
## range room, careers/home.gd enter_range()). The tutorial teaches you to fight
## here before it sends you into one (guided_start.gd step "range"), and it
## stays open: any time, any gun, nothing used up and nothing to lose.
##
## North, three lanes to shoot down; south, a lane for your legs. STEPS in order:
##   hip     three targets near by, from the hip
##   aim     two far ones on rails, down the sights
##   reload  the second tap (quick_load.gd)
##   vault   over both barriers
##   cover   slide in behind the crates, lean out, hit the one behind
##   door    kick it in and hit both before they swing away
##   done    your time and how many shots hit; every target back up to try guns on
##
## A target is an enemy to everything that aims, hits or hides (so your moves
## are the real ones), but it does nothing, and hit it only turns edge-on.

const Art := preload("res://src/stations/training_art.gd")
const STEPS := ["hip", "aim", "reload", "vault", "cover", "door", "done"]
const FOLD_T := 0.16
const UP_T := 2.2                # s a target of the finished course stays down
const DOOR_T := 9.0              # s before the pair behind the door swings back up
const RAIL := 30.0               # world units either way a target on a rail travels
const LANE := Color(0.31, 0.85, 0.94)
const HIT := Color("#8fe07a")

var step_i := 0
var shots := 0
var hits := 0
var began := -1.0
var lap := 0.0
var was := {}                    # counters as the step began
var tucked := false
var reloading := false
var door_t := 0.0
var best_was := 0.0

func drawing():
	return Art.new().range_()

func cast():
	for q in Art.TARGETS:
		var p := Vector2(q[1], q[2]) * T
		var e := plain(spawn_enemy(p, 0, ""))
		e.p = p
		e.merge({"target": str(q[0]), "post": p, "rail": bool(q[3]), "fold": 1.0, "back": -1.0, "hp": 1.0e6, "max_hp": 1.0e6, "bare": true, "dead": true, "face": PI, "name": "Target"}, true)
	objective = {"kind": "range", "p": Vector2(Art.OUT) * T, "done": false, "taken": false}
	hatch(Vector2(Art.OUT) * T)
	begin(0)

func now() -> String:
	return str(STEPS[step_i])

func mine(k := "") -> Array:
	var w := k if k != "" else now()
	return enemies.filter(func(e): return str(e.get("target", "")) == w)

func begin(i: int):
	step_i = i
	was = {"vault": vaults.count, "door": doorways.bursts, "quick": loader.got}
	tucked = false
	reloading = false
	for e in mine():
		stand_up(e)
	match now():
		"reload":
			if stats().has("regrow"):        # a gun that fills itself: nothing to learn with it
				begin(i + 1)
				return
			player.ammo = mini(int(player.ammo), maxi(0, int(stats().mag) - 1))
			_spare()
		"done":
			finish()

func stand_up(e: Dictionary):
	e.dead = false
	e.back = -1.0

## Practice ammo: there is always one more magazine.
func _spare():
	var gk := str(g.personal.gun().get("key", ""))
	var lo = g.get("loadout")
	if lo != null and lo.reserve(gk, spare_size()) <= 0:
		lo.pack_add("mag:" + gk, 1)

func finish():
	lap = maxf(0.0, t - began)
	var hm: Dictionary = g.home.st()
	best_was = float(hm.get("range_time", 0.0))
	if practice() and (best_was <= 0.0 or lap < best_was):
		hm.range_time = snappedf(lap, 0.1)
	objective.done = true
	exit_p = objective.p
	for e in enemies:
		stand_up(e)
	g.audio.play("contract", Vector2.ZERO)
	tell("done", "That's everything I know! You're better at it than I am, I haven't got legs.")
	g.guided.range_done()

# ------------------------------------------------------------------ targets

func step_enemy(e: Dictionary, dt: float):
	e.hit = maxf(0.0, float(e.hit) - dt * 4.0)
	e.state = "patrol"
	e.moving = false
	e.p = e.post + (Vector2(0, sin(t * 0.9 + float(e.n)) * RAIL) if bool(e.rail) else Vector2.ZERO)

func step_mission(dt: float):
	super(dt)
	for e in enemies:
		e.fold = move_toward(float(e.fold), 1.0 if e.dead else 0.0, dt / FOLD_T)
		if float(e.back) > 0.0:
			e.back = float(e.back) - dt
			if float(e.back) <= 0.0:
				stand_up(e)
	_teach(dt)

func hurt_enemy(e: Dictionary, _dmg: float, from: Vector2, _blast := false, _mine := true):
	if e.dead or not e.has("target"):
		return
	hits += 1
	e.hit = 1.0
	e.dead = true
	e.back = UP_T if now() == "done" else -1.0
	if now() == "cover" and not tucked:
		e.back = 0.8                       # from behind the crates, please
	g.home.st().range_hits = int(g.home.st().get("range_hits", 0)) + 1
	sparks.append({"p": e.p, "t": 0.25, "col": HIT})
	feel.wall(e.p, (e.p - from).normalized() * 300.0, GUN_H, "tracer")
	g.audio.play("clamp", Vector2.ZERO, -8.0)

func shoot(gs: Dictionary):
	if began < 0.0:
		began = t
	shots += 1
	super(gs)

func alert_near(_p: Vector2, _r: float, _room := -1):
	pass

func hurt_player(_dmg: float, _from: Vector2, _air := false):
	pass

func check_objective():
	pass

func _teach(dt: float):
	if int(player.ammo) <= 1:
		_spare()
	if began < 0.0 and step_i > 0:
		began = t
	match now():
		"hip":
			if t > 1.2:
				tell("hip", "This is your own range, pilot! Nothing here shoots back. Step up to the barriers and hit the three close ones.")
			_next_if(left() == 0)
		"aim":
			tell("aim", "From the hip your shots go wide. Now the far ones: aim first, then shoot.")
			_next_if(left() == 0)
		"reload":
			tell("reload", "Reload now. When the marker crosses the bright patch, tap again and it's done at once.")
			if float(player.reload) > 0.0:
				reloading = true
			elif reloading:
				if loader.got > int(was.quick) or not loader.tried:
					tell("quick", "Quick hands!" if loader.got > int(was.quick) else "Loaded. Try the second tap whenever you like, a miss costs you nothing.")
				begin(step_i + 1)
		"vault":
			tell("vault", "Now your legs. Come round to this side, run at the barriers and you go straight over.")
			_next_if(vaults.count - int(was.vault) >= 2)
		"cover":
			tell("cover", "See those crates? Slide right into them and you stick. Then aim, and you lean out.")
			tucked = tucked or tuck.on
			_next_if(tucked and left() == 0)
		"door":
			tell("door", "Last one! Kick that door in. Anybody close behind it is stunned, so be quick.")
			var burst: bool = doorways.bursts > int(was.door)
			if left() == 0:
				begin(step_i + 1)
			elif left() == 1:
				door_t += dt
				if door_t > DOOR_T or not burst:
					for e in mine():
						stand_up(e)
			else:
				door_t = 0.0

func left() -> int:
	return mine().filter(func(e): return not e.dead).size()

func _next_if(yes: bool):
	if yes:
		begin(step_i + 1)

func mark() -> Vector2:
	match now():
		"hip", "aim", "reload":
			return Vector2(5.0, 9.6) * T
		"vault":
			return Vector2(9.0, 14.0) * T if vaults.count == int(was.vault) else Vector2(17.0, 13.6) * T
		"cover":
			return Vector2(20.4, 13.4) * T
		"door":
			return Vector2(29.4, 14.0) * T if doorways.bursts == int(was.door) else Vector2(33.6, 18.4) * T
	return Vector2(Art.OUT) * T + Vector2(-30, 24)

# -------------------------------------------------------------------- words

func lesson() -> Array:
	var n := "Lesson %d of %d" % [step_i + 1, STEPS.size() - 1]
	var c = g.controls
	match now():
		"hip":
			return ["Shoot the three close targets: %s fires." % key("fire"), "From the hip is quick, but the shots go wide.", "%s: %d to hit" % [n, left()]]
		"aim":
			return ["Hold %s to aim, then hit the two far targets." % key("ads"), "The ring round your sights closes as you aim. You walk slower while you do.", "%s: %d to hit" % [n, left()]]
		"reload":
			return ["Press %s to reload. Press it again as the marker crosses the bright patch." % key("reload"), "Right on time and the gun is ready at once. A miss costs you nothing.", n]
		"vault":
			return ["Hold %s and run at the two barriers to vault them." % (key("sprint") if c.shown_device() != "pad" else "the stick all the way"), "Go round by the left to the lower lane. Close up, %s takes you over as well." % key("roll"), "%s: %d of 2" % [n, mini(2, vaults.count - int(was.vault))]]
		"cover":
			return ["Lean out with %s and hit the target." % key("ads") if tuck.on else "Run at the crates and slide into them with %s." % key("roll"), "Tucked in, nothing from the far side hits you. Walk away from it to get up.", n]
		"door":
			if doorways.bursts > int(was.door):
				return ["Hit both targets before they swing away!", "Whoever stands close behind a door you kick in is stunned for a second.", "%s: %d to hit" % [n, left()]]
			return ["Stand at the door and press %s to kick it in." % key("melee"), "Walking through opens it quietly. Sliding into it works like a kick.", n]
	var acc := roundi(100.0 * minf(1.0, float(hits) / maxf(1.0, shots)))
	var how := "Done in %d s, %d%% of your shots hit." % [roundi(lap), acc]
	if best_was > 0.0:
		how += " Your best: %d s." % roundi(minf(best_was, lap))
	return [how, "Try your other guns on the targets, or leave by the door here %s." % key("interact"), "Training complete"]

func update_near():
	super()
	if near is Dictionary and str(near.kind) == "exit":
		prompt = key("interact") + (" Back to your base" if objective.done else " Leave (you can start again any time)")

# --------------------------------------------------------------------- draw

func draw_enemy(v, e: Dictionary):
	_board(v, e)

func _board(v, e: Dictionary):
	if not visible_at(e.p, 60.0):
		return
	var k := float(e.fold)
	v.put("vx_fs_target", e.p, (-0.29 + 0.5 * k) * PI, 1.0, Color(0, 0, 0.6 * float(e.hit), 1), 0.0, e.p.y + 0.1)

func draw_room(v):
	super(v)
	for e in enemies:                 # turned away (derelict.gd leaves out the dead)
		if e.dead:
			_board(v, e)
	var n := 0
	for e in mine():
		if not e.dead and n < 4 and visible_at(e.p, 40.0):
			n += 1
			v.add_light(e.p, 34.0, 60.0, Color(1.0, 0.82, 0.5), 0.8)

func draw_fx():
	super()
	for e in mine():                  # which ones it is about
		if not e.dead and now() != "done":
			fx_node.draw_arc(e.p, 15.0 + 1.5 * sin(t * 4.0), 0.0, TAU, 28, Color(LANE, 0.75), 1.4)
