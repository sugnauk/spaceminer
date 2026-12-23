extends SceneTree
## Dev tool: weapon, mining and salvage effects (src/art/strikes.gd).
##   xvfb-run -a godot --path godot -s res://tools/strike_shot.gd -- outdir what[,what...] [zoom] [frames] [hull key]
## what: guns (every gun type side by side, theirs under yours), hits (hull
## and shield), missiles, mine (each kind of mining beam in turn, or
## mine:lance for one), break (a rock going), salvage, tractor, war (warship
## beams), fly (engines, wing, dash), fly:idle, fly:cruise, fly:boost, hurt (battle damage), parts (sparks and
## a blast), around (scan pulse, charge, overheat, tow),
## dig (a drilling hull at a rock), steer:turn, steer:slide, steer:brake (the steering jets), border, torps (bombers' torpedoes), traffic (torches and cutters of the local crews).
## Saves `frames` (3) frames 0.12 s apart of each and prints the frame time.

const KINDS := ["beam", "plasma", "lance", "pierce", "graviton", "chain"]

var game: Node
var args: PackedStringArray
var todo: PackedStringArray
var frame := 0
var at := 0                    # frame this one started on
var n := 0
var steer := {}
var us := 0
var last := 0
var held := {}                 # warship id -> [place, heading]: they hold still

## Stages after the game's own step, which clears the frame's beams.
class Late extends Node:
	var tool
	func _process(_dt):
		tool.late()

func _initialize():
	args = OS.get_cmdline_user_args()
	todo = args[1].split(",")
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		if args.size() > 4:
			g.S.hull_id = g.db.data.HULLS.find_custom(func(h): return str(h.key) == args[4])
			if not g.S.hull_owned.has(g.S.hull_id):
				g.S.hull_owned.append(g.S.hull_id)
		g.rebuild_all()
		g.S.player = Vector2(-2600, 2200)
		g.S.velocity = Vector2.ZERO
		g.S.facing = 0.0
		for c in g.find_children("*", "CanvasLayer", true, false):
			if c.layer >= 0:
				c.visible = false
		var l := Late.new()
		l.tool = self
		l.process_priority = 1000
		root.add_child(l)
		at = frame
		return false
	if todo.is_empty():
		quit()
		return false
	g.zoom = float(args[2]) if args.size() > 2 else 1.6
	g.S.fuel = 1e6
	var now := Time.get_ticks_usec()
	us = now - last
	last = now
	var want := int(args[3]) if args.size() > 3 else 3
	if frame - at >= 50 + n * 7:
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [args[0], todo[0].replace(":", "_"), n])
		print("%s %d: %.1f ms, %d quads" % [todo[0], n, us / 1000.0, g.vworld.layer.drawn])
		n += 1
		if n >= want:
			n = 0
			at = frame
			todo.remove_at(0)
			g.strikes.clear()
			g.pilot.clear_missiles()
			g.S.worlds[int(g.S.current)].warships = []
	return false

func late():
	if frame <= 40 or todo.is_empty():
		return
	game.S.flag_hp = game.combat.flag_max()
	var what := todo[0].split(":")
	stage(what[0], what[1] if what.size() > 1 else "", frame - at)
	for s in game.S.worlds[int(game.S.current)].get("warships", []):
		if held.has(int(s.id)):
			s.p = held[int(s.id)][0]
			s.a = held[int(s.id)][1]
	game.vworld.redraw()

func foe(cls: String, p: Vector2, fac := "vharr") -> Dictionary:
	var g = game
	var s: Dictionary = g.combat.spawn(int(g.S.current), fac, cls, p)
	held[int(s.id)] = [p, 0.0 if p.x < game.S.player.x else PI]
	return s

func stage(what: String, sub: String, k: int):
	var g = game
	var me: Vector2 = g.S.player
	var t: float = g.time
	match what:
		"guns":
			if k % 6 == 0:
				for i in range(5):
					var y := -130.0 + i * 38.0
					g.dogfight.spawn(me + Vector2(-240, y), Vector2(620, 0), 0.9, 0.0, 0, "you", i)
					g.cfx.muzzle(me + Vector2(-240, y), Vector2.RIGHT, 0, g.sguns.t(g.dogfight.KINDS[i]).col)
				for i in range(3):
					g.dogfight.spawn(me + Vector2(260, 60.0 + i * 38.0), Vector2(-520, 0), 0.9, 0.0, 1, ["vharr", "rust", "concord"][i], [0, 1, 3][i])
		"hits":
			if k == 1:
				foe("gunship", me + Vector2(-140, -60))
				foe("frigate", me + Vector2(150, -70), "rust")
			for s in g.S.worlds[int(g.S.current)].get("warships", []):
				s.hp = float(g.combat.hp_cap(s))
				if k % 3 == 0:
					var r: float = g.dogfight.HIT_R[g.dogfight.size_of(s)]
					g.cfx.landed(s, s.p + Vector2(-r, r * 0.4), s.p.x < me.x, s.p.x > me.x, false, r)
			if k % 3 == 0:
				g.cfx.took(me + Vector2(200, 90), 5.0, 0.0 if k < 56 else 5.0)
		"missiles":
			if k % 24 == 1:
				g.pilot.launch_missile(me + Vector2(-200, -60), Vector2(230, -40), -3, 0)
				g.pilot.launch_missile(me + Vector2(240, -90), Vector2(-200, 60), -2, 1)
			if k == 30:
				g.pilot.flare_cd = 0.0
				g.pilot.st().flares = 6
				g.pilot.drop_flares()
		"mine", "break":
			var r: Dictionary = g.rocks.nearest(int(g.S.current), me, 4000.0, func(o): return float(o.size) > 24.0)
			if k == 1:
				g.S.player = r.p + Vector2(-120, 30)
			g.S.velocity = Vector2.ZERO
			g.S.facing = (r.p - g.S.player).angle()
			g.mfx.spool = 1.0
			if what == "break" and k == 46:
				g.rocks.damage(int(g.S.current), r, 1e9, me, true, 0, true)
			elif what == "mine":
				var kind := sub if sub != "" else str(KINDS[(k / 8) % KINDS.size()])
				g.beams.append([g.mfx.tip(0), g.ship.bite(r, g.mfx.tip(0)), g.ship.beam_color(), 4.0, kind, true])
		"salvage":
			var hs: Array = g.salvage.hulks(int(g.S.current))
			if hs.is_empty():
				for i in range(g.S.worlds.size()):
					if not g.salvage.hulks(i).is_empty():
						g.S.current = i
						g.rebuild_all()
						return
				return
			if g.S.player.distance_to(hs[0].p) > 400.0:
				g.S.player = hs[0].p + Vector2(-150, 60)
			var i: int = g.salvage.nearest_block(hs[0], g.S.player)
			if i >= 0:
				g.salvage.beam_on = true
				g.salvage.beam_to = g.salvage.block_pos(hs[0], i)
				g.salvage.jet.show_at(g.salvage.beam_to)
				g.S.facing = (g.salvage.beam_to - g.S.player).angle()
				if k % 10 == 0:
					g.salvage.scrape(hs[0], i)
		"tractor":
			g.ship.pulled = [{"p": me + Vector2(110, -50), "n": 1}, {"p": me + Vector2(60, 90), "n": 1}, {"p": me + Vector2(-120, 20), "n": 1}]
		"war":
			for i in range(3):
				var f: String = ["vharr", "rust", "concord"][i]
				if k == 1:
					foe("frigate", me + Vector2(-190, -120 + i * 100), f)
				var ws: Array = g.S.worlds[int(g.S.current)].warships
				if i < ws.size():
					ws[i].fx_t = t
					ws[i].fx_to = me + Vector2(210, -100 + i * 90)
		"fly":
			# fly:idle hangs still, fly:cruise holds its full speed
			if sub != "":
				if k == 1:
					steer = {"at": me, "x": 0.0}
					foe("gunship", me + Vector2(-60, -130), "concord")
				g.ship.thrust_vis = 1.6 if sub == "boost" else 0.0
				g.ship.lateral_vis = Vector2.ZERO
				g.S.facing = 0.0
				g.S.velocity = Vector2(float(g.ship.st.top), 0) if sub != "idle" else Vector2.ZERO
				g.S.player = steer.at
				return
			g.ship.thrust_vis = 1.0
			g.dogfight.dash_vis = 1.0 if k > 56 else 0.0
			if k == 1:
				foe("gunship", me + Vector2(-60, -130))
				foe("frigate", me + Vector2(220, 110), "rust")
		"hurt":
			g.S.flag_hp = g.combat.flag_max() * 0.12
		"parts":
			if k % 12 == 0:
				g.effects.fx_explosion(me + Vector2(110, -50), 26.0, 0)
				g.effects.fx_explosion(me + Vector2(-130, 40), 26.0, 0, true)
		"around":
			g.explore.ping_at = me
			g.explore.ping_fx = 1.0 - fmod(k * 0.03, 1.0)
			g.ship.firing = true
			g.ship.fire_time = 0.2
			g.ship.overheated = true
			g.ship.border_hit = 1.0
			g.fuel.rescue = {"phase": "tow", "p": me + Vector2(120, -60)}
		"dig":
			# a ship that drills, nose to the biggest rock near
			var dr: Dictionary = g.rocks.nearest(int(g.S.current), me, 4000.0, func(o): return float(o.size) > 34.0)
			if k == 1:
				g.ship.compute()
			dr.hp = float(dr.max)
			g.S.facing = -0.5
			g.S.player = dr.p - Vector2.from_angle(-0.5) * (float(dr.size) * 0.8 + float(g.ship.st.range) * 0.86)
			g.S.velocity = Vector2.ZERO
			g.ship.fire(0.016, true, true, dr.p)
			g.mfx.spool = 1.0
		"steer":
			# steer:turn, steer:slide, steer:brake: the steering jets (art/thrusters.gd)
			if k == 1 or not steer.has("v"):
				steer = {"t": t, "v": Vector2(260.0, 0) if sub == "brake" else Vector2.ZERO}
				foe("gunship", me + Vector2(-60, -130))
			var dt := t - float(steer.get("t", t))
			steer.t = t
			if k > 47:
				match sub:
					"slide": steer.v += Vector2(0, 160) * dt
					"brake": steer.v = (steer.v as Vector2).move_toward(Vector2.ZERO, 130.0 * dt)
					_: g.S.facing = float(g.S.facing) + 2.4 * dt
			if sub == "brake":
				g.S.facing = 0.0
			g.S.player = me + (steer.v as Vector2) * dt
			g.S.velocity = Vector2.ZERO
		"border":
			g.S.player = g.ship.border_centre() + Vector2.from_angle(0.6) * (g.ship.border() - 30.0)
			g.S.velocity = Vector2.ZERO
			g.ship.border_hit = 1.0
		"traffic":
			g.contraband.scan_t = -1.0
			for a in g.traffic.agents:
				var lg: Dictionary = g.traffic.by_id.get(int(a.get("lead", a.id)), a).leg
				if str(lg.k) == "work" and (lg.has("mine") or lg.has("salvage")):
					if int(lg.wi) != int(g.S.current):
						g.S.current = int(lg.wi)
						g.rebuild_all()
					var w: Array = g.traffic.where(a)
					if w[0] != null:
						g.S.player = w[0] + Vector2(-70, 60)
						return
		"torps":
			if k == 1:
				foe("frigate", me + Vector2(260, -40))
			g.ship.door = 1.0
			for s in g.S.worlds[int(g.S.current)].get("warships", []):
				g.bgoals.torps = [{"a": me + Vector2(-260, 30), "to": int(s.id), "side": "vharr", "t": 1.3 - fmod(k * 0.06, 1.2)}]
				g.bgoals.draw_voxel(g.vworld.layer)
