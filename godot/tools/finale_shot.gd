extends SceneTree
## Dev tool: screenshots of a story chain's flagship finale
## (galaxy/story_finale.gd, stations/site_finale.gd). Run under xvfb-run:
##   godot --path godot -s res://tools/finale_shot.gd -- out.png <spot> [warmaster|archivist]
## spot, in space: hail (the battle with their opening taunt), open (pylons
## down, the prompt), pod (the crossing), breakup (the flagship going behind
## you), pieces (its hull adrift in three); on foot: breach (just aboard), deck (a broadside on the way),
## bridge (the target behind their bodyguards), special (their attack
## marked on the deck), windows (blown out), kneel, escape (the decks going).
var game: Node
var frame := 0
var out := "/tmp/finale.png"
var spot := "bridge"
var chain := "warmaster"
var last := 0
const SPACE := ["hail", "open", "pod", "breakup", "pieces"]
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2:
		out = args[0]
		spot = args[1]
	if args.size() >= 3:
		chain = args[2]
	root.size = Vector2i(320, 180)      # small while it loads: software rendering is slow
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
func _shoot() -> bool:
	root.get_texture().get_image().save_png(out)
	OS.kill(OS.get_process_id())
	return true
func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 30:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "late")
		g.goals.cards.clear()
		g.finale.dev_start(chain, "" if spot == "hail" else ("open" if spot in SPACE else "aboard"))
		g.comms.clear()
	if frame <= 30:
		return false
	var e: Dictionary = g.finale.event(chain)
	if spot in SPACE:
		return _space(g, e)
	var s = g.scenes.mode_node
	if s == null or g.scenes.busy():
		return false
	last += 1
	var end: int = {"breach": 60, "deck": 14, "windows": 26, "escape": 16, "kneel": 45}.get(spot, 24)
	if last == end - 5:
		root.size = Vector2i(1600, 900)
	if last == 5:
		_stage(g, s)
	if last > 5 and spot == "special":
		for h in s.fin.haz:
			h.t = minf(float(h.t), float(h.dur) * 0.7)
	if last == end:
		return _shoot()
	return false
## Full size for the last few frames only, then the picture.
var big := 0
func _ready_at(n: int) -> bool:
	if n < 0:
		return false
	big += 1
	if big == 1:
		root.size = Vector2i(1600, 900)
	return big == 5 and _shoot()
func _space(g, e: Dictionary) -> bool:
	last += 1
	g.goals.cards.clear()
	match spot:
		"hail":
			if last == 60:
				g.finale.taunt(chain, "hail", true)
			return _ready_at(last - 90)
		"open":
			if last == 60:
				var f: Dictionary = g.bgoals.flagship_of(e, str(e.foe))
				g.S.player = (f.p as Vector2).lerp(e.p, 0.55)
				g.finale.taunt(chain, "open", true)
			return _ready_at(last - 90)
		"pod":
			if last == 50:
				g.finale.launch()
			return last > 50 and g.battle.pod.has("board") and _ready_at(9 if float(g.battle.pod.t) > float(g.battle.pod.dur) * 0.62 else -99)
		"breakup", "pieces":
			if last == 50:
				e.boarded = true
				var f: Dictionary = g.bgoals.flagship_of(e, str(e.foe))
				g.battle.pod = {"t": g.finale.POD_OUT * 0.36, "dur": g.finale.POD_OUT, "from": f.p, "a": 0.0, "home": false, "who": "", "lost": "", "board": "out", "won": true}
				g.S.relaunch = 0.1
				g.S.player = f.p
			return last > 50 and str(e.bt.over) != "" and _ready_at(9 if (float(g.finale.slow_t) < 1.3 if spot == "breakup" else (g.blasts.hulks.is_empty() or float(g.time) - float(g.blasts.hulks[0].t0) > 2.2)) else -99)
	return false
func _stage(g, s):
	var F = s.SiteFinale
	F._once(s, "aboard")
	var T: float = s.T
	var L = s.layout
	if spot == "breach":
		g.finale.voice(chain, "aboard", true)
		return
	for d in s.breach.doors:
		if spot != "deck" or int(d.i) > 1:
			F.SiteBreach.open_door(s, d, true)
	s.build_ship_nav()
	if spot == "deck":
		s.player.p = s.clear_spot(s.room_centre(s.rooms.size() - 3) + Vector2(20, 30))
		s.aim = Vector2.UP
		for a in s.allies:
			a.p = s.clear_spot(s.player.p + Vector2(-50 + 45 * int(a.slot), 45))
		F.broadside(s, true)
		return
	if spot == "escape":
		s.fin.phase = "kneel"
		F.finish(s, 0)
		s.fin.esc_t = 9.0
		s.fin.sd = 19.4
		s.fin.fall = 0.45
		s.player.p = s.clear_spot(Vector2(L.tile(L.cc, 0).x, F.fall_y(s) + 70.0))
		s.aim = Vector2.DOWN
		for a in s.allies:
			a.p = s.clear_spot(s.player.p + Vector2(-50 + 45 * int(a.slot), 40))
		F._collapse(s, 0.0, F.fall_y(s))
		F._tear(s)
		for i in range(3):
			s.fin.haz.append({"kind": "fire", "p": s.player.p + Vector2(-60 + 55 * i, 60 + 25 * (i % 2)), "t": 0.4, "dur": 3.0, "r": 20.0, "dmg": 0.0})
		g.finale.voice(chain, "escape", true)
		return
	s.player.p = s.clear_spot(L.seat_p + Vector2(-20, 125))
	s.aim = Vector2.UP
	for a in s.allies:
		a.p = s.clear_spot(s.player.p + Vector2(-70 + 60 * int(a.slot), 25))
	s.fin.phase = "bridge"
	s.captain.state = "fight"
	s.captain.p = s.clear_spot(L.seat_p + Vector2(0, 34))
	match spot:
		"bridge":
			g.finale.taunt(chain, "bridge", true)
		"special":
			F.stage(s, 2)
			F.special(s, s.captain)
		"windows":
			F.stage(s, 3)
			s.fin.pull = 3.2
		"kneel":
			for e in s.enemies:
				if not e.get("king", false):
					e.dead = true
			F.stage(s, 3)
			s.fin.pull = 0.0
			F.kneel(s, s.captain)
