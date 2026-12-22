extends SceneTree
## Dev tool: screenshot a space dogfight. Spawns a hostile wing round your
## ship, lets the fight run for a few seconds with your trigger held, then
## saves a frame.
##   godot --path godot -s res://tools/dogfight_shot.gd -- out.png [mix] [secs] [zoom] [hull_key] [guns] [fac]
## guns: comma list of ship gun types for your hardpoints (ship_guns.gd);
## fac: the enemy faction (default vharr), or police, pirate or hunter for
## their own ships.
## mix: comma list of classes (default fighter,fighter,interceptor,gunship);
## a "cruiser" or "battleship" in it shows turret arcs. Run under xvfb-run.
## abil: ship abilities to fire, "slot@seconds" comma list (slot 1-3), e.g.
## "2@3.4" fires ability 2 at 3.4 s (abilities.gd); full energy each time.
## "e:lance@2.0" makes the first hostile start that enemy ability
## (foe_abilities.gd DEFS) at 2.0 s, to catch its wind-up or effect.

var game: Node
var frame := 0
var out := "/tmp/dogfight.png"
var mix := "fighter,fighter,interceptor,gunship"
var secs := 4.0
var zoom := 1.0
var hull := ""
var start := -1
var guns := ""
var fac := "vharr"
var abil := ""
var t0 := 0.0            # game time at the start: abilities and the shot go by it
var fired := {}

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: mix = args[1]
	if args.size() >= 3: secs = float(args[2])
	if args.size() >= 4: zoom = float(args[3])
	if args.size() >= 5: hull = args[4]
	if args.size() >= 6: guns = args[5]
	if args.size() >= 7: fac = args[6]
	if args.size() >= 8: abil = args[7]
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		if hull != "":
			for i in range(g.db.data.HULLS.size()):
				if str(g.db.hull(i).key) == hull:
					g.S.hull_id = i
		g.rebuild_all()
		var wi := int(g.S.current)
		g.S.player = Vector2(-2600, 2200)
		g.S.velocity = Vector2.ZERO
		g.S.fuel = 1e6
		var cls_list := mix.split(",")
		for i in range(cls_list.size()):
			var p: Vector2 = g.S.player + Vector2.from_angle(TAU * i / cls_list.size() + 0.4) * (260.0 + 40.0 * i)
			var s: Dictionary = g.combat.spawn(wi, {"police": "concord", "pirate": "rust", "hunter": "rust"}.get(fac, fac), cls_list[i], p)
			if g.combat_view.FStyle.CREWS.has(fac):
				s.crew = fac
			s.aggro = true
		g.zoom = zoom
		if guns != "" and g.get("sguns") != null:
			var gl := guns.split(",")
			for i in range(g.sguns.hardpoints().size()):
				g.sguns.set_kind(i, gl[mini(i, gl.size() - 1)])
		start = frame
		t0 = float(g.time)
	if start > 0:
		g.bot_fire = true
		var df = g.get("dogfight")
		var t: Dictionary = g.combat.find(g.S.worlds[int(g.S.current)], int(df.target_id)) if df != null else {}
		if not t.is_empty():
			df.face_at = df.pip(t)
			g.S.facing = (df.pip(t) - g.S.player).angle()
		if g.get("devmode") != null and g.devmode.has_method("set_god"):
			g.devmode.set_god(true)
		g.S.flag_hp = g.combat.flag_max()
		g.S.fuel = 1e6
		g.zoom = zoom
	if start > 0 and g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()      # no level-up card over the shot
	if start > 0 and abil != "" and g.get("abilities") != null:
		for e in abil.split(","):
			var bits := e.split("@")
			if bits.size() == 2 and not fired.has(e) and float(g.time) - t0 >= float(bits[1]):
				fired[e] = true
				if bits[0].begins_with("e:") and g.get("foeab") != null:
					# an enemy casts: the first hostile wings up the named ability
					var ws: Array = g.S.worlds[int(g.S.current)].get("warships", [])
					if not ws.is_empty():
						g.foeab._start(ws[0], bits[0].substr(2))
						print("enemy %s" % bits[0])
					continue
				g.S.energy = float(g.ship.st.capacitor)
				g.abilities.cds.clear()
				print("ability %s: %s" % [bits[0], g.abilities.use(int(bits[0]) - 1)])
	if start > 0 and frame % 30 == 0:
		var df2 = g.dogfight
		var mine := 0
		for o in df2.b_own:
			if o == 0: mine += 1
		print("t=%.1f bolts mine=%d enemy=%d target=%d fight=%s stats=%s" % [(frame - start) / 60.0, mine, df2.b_own.size() - mine, df2.target_id, df2.in_fight(), g.cfx.stats])
	if start > 0 and ((abil == "" and frame == start + int(secs * 60.0)) or (abil != "" and float(g.time) - t0 >= secs)):
		root.get_texture().get_image().save_png(out)
		quit()
	return false
