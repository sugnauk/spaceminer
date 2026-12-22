extends SceneTree
## Dev tool: a fleet battle (src/galaxy/fleet_battle.gd). Stages a siege where
## you are, joins the defenders and flies you in the line.
##   godot --path godot -s res://tools/battle_shot.gd -- out.png [secs] [zoom] [att] [def] [s_att] [s_def] [safe|pod|ult|cmd|bombers|tender|duel|open] [hull] [after]
## `safe` puts you hurt behind your line, `pod` shoots you down 3 s before the shot;
## `ult` flies `hull` (default bastion) into the line and fires its ultimate at `secs`,
## saving the frame `after` seconds later; `cmd` has the enemy flagship aim its own at you.
## `bombers`, `tender`, `duel` and `open` stage an objective or the capital duel
## (battle_goals.gd; `open`: with the enemy flagship's pylons down) and look at it.
## `siege` flies you at the enemy titan of a full siege (titans.gd), `yours` at your own,
## `field` between them, `trench` down the trench, `blast` watches it blow up `after`
## seconds in, `hulk` is a border clash's wreck field.
## Saves a frame after `secs` of game time and prints frame times. Run under
## xvfb-run (--headless for the times without drawing). How battles
## play out (length, winner, your kills): the mission bot's `battle` kind.

var game: Node
var frame := 0
var args: PackedStringArray
var t0 := 0.0
var e: Dictionary = {}
var last := 0
var ms: Array = []
var shot := false

func _initialize():
	args = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func arg(i: int, d: String) -> String:
	return args[i] if args.size() > i else d

func stage(att: String, def: String, sa: float, sd: float) -> Dictionary:
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.battle.cur = {}
	g.S.fuel = 1e6
	var si: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	gs.owner[str(si)] = def
	gs.strength[str(si)] = sd
	gs.known[str(si)] = 1
	gs.contested[str(si)] = {"att": att, "def": def, "s": sa, "from": si, "t": 0.0}
	var ev: Dictionary = g.gevents.open(si)
	return ev

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		e = stage(arg(3, "vharr"), arg(4, "concord"), float(arg(5, "130")), float(arg(6, "125")))
		e.siege = arg(7, "") in ["siege", "yours", "field", "trench", "blast"]
		g.gevents.join(int(e.id), arg(4, "concord"))
		g.S.player = e.p + Vector2(330, 60)
		g.S.velocity = Vector2.ZERO
		if arg(7, "") == "ult":
			for i in range(g.db.data.HULLS.size()):
				if str(g.db.hull(i).key) == arg(8, "bastion"):
					g.S.hull_id = i
			g.rebuild_all()
		t0 = float(g.time)
		return false
	var how := arg(7, "")
	if how in ["bombers", "tender", "duel", "open"]:
		var o = g.bgoals
		if frame == 42:
			g.zoom = float(arg(2, "0.5"))
			e.bt.ph = 1 if how in ["bombers", "tender"] else 2
			e.bt.goals = {"t": 9999.0, "n": 0, "last": "", "won": 0, "lost": 0, "cur": {}}
			if how in ["bombers", "tender"]:
				o.start(e, how)
		var see: Dictionary = {}
		for s in o.wanted(e):
			if str(s.get("goal", "")) == {"bombers": "bomb", "tender": "tender"}.get(how, "pylon") and see.is_empty():
				see = s
		if how in ["duel", "open"]:
			see = o.flagship_of(e, str(e.foe))
			if how == "open" and e.bt.has("duel") and int(e.bt.duel.left[str(e.foe)]) > 0 and float(g.time) - t0 > 1.0:
				for s in o.pylons(e, str(e.foe)):
					s.by_player = true
					g.combat.destroy(int(e.wi), s)
		if not see.is_empty():
			g.S.player = (see.p as Vector2) + g.battle.OUT * -230.0 + Vector2(0, 90)
			g.S.velocity = Vector2.ZERO
	var q = g.titans
	if q.has(e) and how in ["siege", "yours", "field", "trench", "blast"]:
		var foe := str(e.foe)
		e.bt.goals = {"t": 9999.0, "n": 0, "last": "", "won": 0, "lost": 0, "cur": {}}
		if how in ["trench", "blast"] and not q.bare(e, foe) and float(g.time) - t0 > 0.6:
			for s in q.parts(e, foe):
				s.by_player = true
				g.combat.destroy(int(e.wi), s)
		var spot := Vector2(-120, 175)
		if how == "trench":
			spot = Vector2(500 - maxf(0.0, float(g.time) - t0 - 1.0) * 60.0, 0)
		elif how == "blast":
			spot = Vector2(-120, 60)
			if not shot and float(g.time) - t0 >= float(arg(1, "8")):
				shot = true
				q.blow(e, foe, true)
		g.S.player = e.p if how == "field" else q.on(e, str(e.ally) if how == "yours" else foe, spot)
		g.S.velocity = Vector2.ZERO
		if how == "trench":
			g.S.facing = q.ang(e, foe) + PI
			g.S.velocity = Vector2.from_angle(g.S.facing) * 90.0
	elif how == "hulk":
		g.S.player = (q.hulks(e)[0].p as Vector2) + Vector2(60, 90)
		g.S.velocity = Vector2.ZERO
	var after := float(arg(9, "2.4")) if how in ["ult", "cmd", "blast"] else 0.0
	if how == "ult":
		if not shot and float(g.time) - t0 >= float(arg(1, "8")):
			g.abilities.st().charge = 100.0
			g.abilities.charging = {}
			shot = g.ults.use()
			print("ULT %s: %s %s" % [g.ults.kind(), shot, g.ults.blocked()])
		elif not shot:
			g.abilities.st().charge = 74.0
	elif how == "cmd" and not shot and float(g.time) - t0 >= float(arg(1, "8")):
		shot = true
		e.bt.ph = 1
		g.ults.step_cmd(e, 0.01)
		for c in g.battle.ships(e, str(e.foe)):
			if c.get("cmdr", false):
				var m: Dictionary = g.ults.cmd[int(c.id)]
				m.at = g.ults.AT_YOU
				m.t = g.ults.CMD_WIND
				m.aim = (g.S.player - c.p).angle()
	if how == "safe":
		g.S.player = g.battle.safe_pos(e) + Vector2(-60, 40)
		g.S.velocity = Vector2.ZERO
	elif how == "pod" and int(e.get("losses", 0)) == 0 and float(g.time) - t0 >= float(arg(1, "8")) - 3.0:
		g.devmode.set_god(false) if g.devmode.has_method("set_god") else null
		e.kills = 5
		e.assists = 2
		e.bonds = 14200.0
		g.pilot.die("vharr")
	var us := Time.get_ticks_usec()
	if last > 0 and float(g.time) - t0 > 2.0:
		ms.append((us - last) / 1000.0)
	last = us
	g.zoom = float(arg(2, "0.5"))
	g.zoom_target = g.zoom
	g.bot_fire = how in ["", "siege", "field", "hulk", "ult", "bombers", "tender", "open"]
	g.S.flag_hp = g.combat.flag_max() * (0.45 if how == "safe" else 1.0)
	if not how in ["safe", "pod"] and g.get("devmode") != null and g.devmode.has_method("set_god"):
		g.devmode.set_god(true)
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	var t: Dictionary = g.combat.find(g.world(), int(g.dogfight.target_id))
	if not t.is_empty():
		if how != "trench":
			g.S.facing = (g.dogfight.pip(t) - g.S.player).angle()
	if float(g.time) - t0 >= float(arg(1, "8")) + after:
		ms.sort()
		print("BATTLE %d ships, median frame %.1f ms, p95 %.1f ms" % [g.battle.ships(e).size(), ms[ms.size() / 2], ms[int(ms.size() * 0.95)]])
		if DisplayServer.get_name() != "headless":
			root.get_texture().get_image().save_png(arg(0, "/tmp/battle.png"))
		quit()
		return true
	return false
