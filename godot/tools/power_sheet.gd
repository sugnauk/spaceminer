extends SceneTree
## The powers of the Relic sets (onfoot/powers.gd) big enough to judge, on a
## plain floor: a row a set, a column a moment (SHOW). A few seconds, where
## power_shot.gd shows them in a real site.
##   godot --path godot -s res://tools/power_sheet.gd -- out.png [colossus,bull,...] [zoom]

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Powers = preload("res://src/onfoot/powers.gd")
const W := 100.0
const H := 84.0
## What a kit's own state is at each moment, set by name.
const SHOW := {
	"colossus": [{"out": true, "wake": 1.0}, {"out": true, "wake": 1.0, "block": true, "hit": 0.4}, {"out": true, "wake": 1.0, "cut": {"n": 0, "t": 0.18, "dur": 0.4, "hit": true}},
		{"out": true, "wake": 1.0, "land_t": 0.1, "slams": [{"p": Vector2.ZERO, "t": 0.2, "a": 1.0}]}],
	"bull": [{"run": {"t": 0.1, "dir": Vector2.RIGHT, "hits": [], "on": null}}, {"run": {"t": 0.6, "dir": Vector2.RIGHT, "hits": [], "on": null}}, {"run": {"t": 0.6, "dir": Vector2.DOWN, "hits": [], "on": null}},
		{"run": {"t": 0.6, "dir": Vector2.LEFT, "hits": [], "on": null}}],
	"vector": [{"flash": 0.6}, {"streaks": [{"a": Vector2(-55, 0), "b": Vector2.ZERO, "t": 0.06, "face": 0.0, "pose": "aim"}]}, {"decoy": true}, {"bursts": [{"p": Vector2(0, -10), "t": 0.12}]}],
	"kestrel": [{"born": 1.0, "at": Vector3(12, 0, 52), "fly_to": Vector3(1, 0.5, 0), "flap": 0.6, "bank": 0.3}, {"born": 1.0, "at": Vector3(0, 0, 52), "fly_to": Vector3(0.2, 1, 0), "flap": 1.6},
		{"born": 1.0, "at": Vector3(28, 0, 40), "fly_to": Vector3(0.7, 0.2, -0.8), "tuck": 1.0}, {"foe": {"marked": 4.0}, "born": 1.0, "at": Vector3(-10, 0, 56), "fly_to": Vector3(-1, 0.2, 0), "flap": 4.7}],
	"revenant": [{"hook": {"p": Vector2(48, 24), "mode": "out"}}, {"hook": {"p": Vector2(52, 0), "mode": "drag"}}, {"up_t": 0.35}, {"up_t": 0.75}],
	"talon": [{"fly": {"t": 0.1, "p": Vector2.ZERO, "dir": Vector2(0.82, 0.57), "far": 0.0}}, {"fly": {"t": 0.3, "p": Vector2(52, 10), "dir": Vector2.RIGHT, "far": 60.0}},
		{"pins": [{"e": {"dead": true}, "p": Vector2(40, 0), "a": 0.3, "t": 1.0, "floor": false, "heavy": false}]}, {"pins": [{"e": {"dead": true}, "p": Vector2(40, 0), "a": 0.3, "t": 1.0, "floor": true, "heavy": false}]}],
	"carapace": [{"brood": [0.2, 0.0]}, {"brood": [2.0, 0.0]}, {"brood": [2.0, 10.0]}, {"brood": [8.75, 0.0]}],
	"greatworm": [{"dive": {"t": 0.4, "dir": Vector2(1, 0.4), "mode": "under"}}, {"dive": {"t": 0.4, "dir": Vector2(0, 1), "mode": "under"}}, {"tail_t": 0.2, "maws": [{"p": Vector2.ZERO, "t": 0.2}]}, {"tail_t": 0.7, "maws": [{"p": Vector2.ZERO, "t": 0.75}]}],
	"oni": [{"rage": 8.0, "wake": 1.0, "roar": 0.2}, {"rage": 6.0, "wake": 1.0, "roar": 3.0}, {"rage": 6.0, "wake": 1.0, "roar": 3.0, "cut": {"n": 0, "t": 0.13, "dur": 0.27, "hit": true}, "swipes": [{"t": 0.05, "side": 1.0, "a": 0.6}]},
		{"rage": 6.0, "wake": 1.0, "roar": 3.0, "leap": {"t": 0.12, "dir": Vector2.RIGHT}}],
}

class Stage extends RefCounted:
	var t := 1.3
	var dead := false
	var enemies: Array = []
	var aim := Vector2.RIGHT
	var player := {"p": Vector2.ZERO, "face": 0.0, "walk": 6.0, "moving": false, "roll": 0.0}
	var acts = self
	var might
	var g
	func ground_lift(_p): return 0.0
	func player_bob(_p): return might.lift()
	func face(a): return a
	func pose(): return ""

func _initialize():
	var a := OS.get_cmdline_user_args()
	var sets := (a[1] if a.size() > 1 else ",".join(SHOW.keys())).split(",")
	var zoom := float(a[2]) if a.size() > 2 else 5.0
	var per = Personal.new(null)
	await process_frame
	root.size = Vector2i(int(4 * W * zoom), int(sets.size() * H * zoom))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.075, 0.09, 0.12)
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	var l = Voxel.new(null)
	l.view_tan = 1.6
	var sq := cos(atan(l.view_tan))
	l.scale = Vector2(zoom, zoom * sq)
	l.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
		for i in range(sets.size()):
			for k in range(4):
				var st := Stage.new()
				st.g = {"personal": per}
				st.player.p = Vector2((k + 0.45) * W, ((i + 1) * H - 28.0) / sq)
				st.aim = Vector2.from_angle(deg_to_rad(35.0))
				st.player.face = st.aim.angle()
				var pw = Powers.new(st)
				st.might = pw
				pw.g = st.g
				pw.key = sets[i]
				pw.kit = Powers.KITS[sets[i]].new(pw)
				var state: Dictionary = SHOW[sets[i]][k].duplicate(true)
				if state.has("foe"):
					st.enemies = [{"p": st.player.p, "dead": false}.merged(state.foe)]
					state.erase("foe")
				var decoy: bool = state.has("decoy")
				state.erase("decoy")
				for q in ["at"]:
					if state.has(q):
						state[q] += Vector3(st.player.p.x, st.player.p.y, 0)
				if sets[i] == "carapace":
					var b: Array = state.brood
					state.brood = range(6).map(func(n): return {"p": Vector2.from_angle(n * 1.05) * (26.0 if b[1] == 0.0 else 8.0), "z": b[1] + (n % 3) * 7.0 if b[1] > 0.0 or b[0] < 0.3 else 0.0, "a": n * 1.05 + (PI if b[1] > 0.0 else 0.0), "t": b[0], "walk": n * 0.05, "slot": n})
				if sets[i] == "greatworm":
					pw.kit.track = range(8).map(func(n): return st.player.p - (state.dive.dir as Vector2).normalized() * 9.0 * (n + 1)) if state.has("dive") else []
				if sets[i] == "revenant":
					kit_at(pw.kit, st)
				for q in state:
					if state[q] is Array:
						for x in state[q]:
							for w in ["p", "a", "b"]:
								if x.get(w) is Vector2:
									x[w] += st.player.p
					elif state[q] is Dictionary and state[q].get("p") is Vector2:
						state[q].p += st.player.p
						if sets[i] == "talon":
							st.aim = state[q].dir
							st.player.face = st.aim.angle()
					elif state[q] is Dictionary and state[q].get("dir") is Vector2:
						st.aim = state[q].dir
						st.player.face = st.aim.angle()
						st.player.moving = true
					pw.kit.set(q, state[q])
				pw.kit._ease({"rh": Vector3(9, 11, 16), "lh": Vector3(9, -11, 16)}, 9.0)
				if sets[i] in ["colossus", "bull", "oni"]:
					pw.kit._ease(_hands(sets[i], k, pw.kit), 9.0)
				var pose: String = pw.pose()
				if not pw.under():
					per.draw(v, st.player.p, st.player.face, pw.lift(), st.player.p.y + 0.1, pose if pose != "" else "aim", {"torso": sets[i], "legs": sets[i], "helmet": sets[i], "pack": "", "head": "round", "hair": "crop", "guns": [{"key": "rifle"}], "gun": 0})
				pw.draw(v)
				if decoy:
					pw.kit.draw_decoy(v, {"p": st.player.p + Vector2(-42, -8), "t": 1.0, "hit": 0.0, "face": 0.4})
	root.add_child(l)
	for i in range(3):
		await process_frame
	l.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()

func _hands(key: String, k: int, kit) -> Dictionary:
	if key == "colossus":
		return [kit.REST, kit.UP, {"rh": Vector3(25, 3, 20), "lh": Vector3(6, -10, 19)}, kit.DOWN][k]
	if key == "oni":
		return [kit.REST, kit.REST, {"rh": Vector3(20, 0, 17), "lh": Vector3(7, -13, 13)}, kit.BACK][k]
	return kit.HANDS

func kit_at(kit, st):
	kit.up_at = st.player.p
