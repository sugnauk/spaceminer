extends SceneTree
## Giant beasts posed on plain lit ground, straight from the model files (no
## import needed), with you beside them for scale. Run under xvfb-run:
##   godot --path godot -s res://tools/giant_sheet.gd -- out.png worm [pose,pose...] [zoom] [cell w x h] [columns]
## worm poses: rear, mouth, shut, arch, stun, broken, parts
## hill poses: gold, plates, spine, tip, over, stand, walk, charge, sleep, split, stun, roar, broken, parts, each
## kraken poses (kind krak): rise, lie, haul, back, broken, up, rear, slam, sweep,
## throw, stump, dead, parts, props
## ray poses: glide, up, down, bank, dive, feed, coil, lash, crash, dead, broken,
## bolt, parts, props. moon poses (the Moon worm): lunge, open, shut, up, coil,
## broken, parts, crystal, moon
## eel poses (the Ring eel): cold, hot, bend, jaws, parts
## moth poses (the Sun moth): wide, guard, dart, high, torn, blind, parts (a butterfly)
## eater poses (the Ship eater): hang, lean, beat, full, broken, parts;
## field and wrecks are what art/voxel/pipeline/grave_outside.py makes its pictures of
## drinker poses (the Moon drinker): sit, full, low, shut, whirl, broken, empty, parts
## chain poses (the Chain): ring, lit, broken, parts
## squat poses (the Squatter): walk, hide, bare, field, wrecks (its yard from space: ram_outside.py squat)
## ram poses (the Old Ram): swim, turn, charge, call, cracked, broken, parts, field, wrecks (its ground from space, with it and without: ram_outside.py)
## levi poses (the Nebula leviathan): swim, roar, breach, broken, turn, parts, heart
## stilt poses: stand, walk, spear, stuck, sleep, grab, held, crawl, crash, broken,
## parts, props
## crab poses: stand, walk, erupt, smash, guard, sleep, broken, dead, parts. Poses take
## the way it faces after a colon, in degrees (0 right, 90 towards you): charge:60

const Voxel = preload("res://src/art/voxel.gd")
const Worm = preload("res://src/planets/giants/worm_body.gd")
const Hill = preload("res://src/planets/giants/hill_body.gd")
const Kraken = preload("res://src/planets/giants/kraken_body.gd")
const Ray = preload("res://src/planets/giants/ray_body.gd")
const Limbs = preload("res://src/art/limbs.gd")
const Moon = preload("res://src/galaxy/deep/moon_body.gd")
const Moth = preload("res://src/galaxy/deep/moth_body.gd")
const Eater = preload("res://src/galaxy/deep/eater_body.gd")
const Drinker = preload("res://src/galaxy/deep/drinker_body.gd")
const Chain = preload("res://src/galaxy/deep/chain_body.gd")
const Ram = preload("res://src/galaxy/deep/ram_body.gd")
const Squat = preload("res://src/galaxy/deep/squat_body.gd")
const Levi = preload("res://src/galaxy/deep/levi_body.gd")
const Eel = preload("res://src/galaxy/deep/eel_body.gd")
const Crab = preload("res://src/planets/giants/crab_body.gd")
const Stilt = preload("res://src/planets/giants/stilt_body.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const TILT := 42.0
var out := "/tmp/giant.png"
var kind := "worm"
var poses: PackedStringArray = ["rear"]
var zoom := 2.2
var cell := Vector2(440, 440)
var cols := 1
var step := 0.0                    # how far the cell drawn is into a movement
var layer
var vp: SubViewport

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if a.size() > 1:
		kind = a[1]
	if a.size() > 2:
		poses = a[2].split(",")
	if a.size() > 3:
		zoom = float(a[3])
	if a.size() > 4:
		cell = Vector2(float(a[4].get_slice("x", 0)), float(a[4].get_slice("x", 1)))
	if a.size() > 5:
		cols = int(a[5])
	vp = SubViewport.new()
	vp.size = Vector2i(Vector2(cell.x * cols, cell.y * ceilf(poses.size() / float(cols))) * zoom)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#b79b69") if kind == "worm" else Color("#9fb8ca") if kind == "krak" else Color("#10162a") if kind == "moon" else Color("#2a2748") if kind == "levi" else Color("#5a2415") if kind == "moth" else Color("#101c2e") if kind == "eater" else Color("#3a3d48") if kind == "drinker" else Color("#0f2027") if kind == "ram" else Color("#1a1210") if kind == "squat" else Color("#120c26") if kind == "chain" else Color("#22385a") if kind == "eel" else Color("#6d6862") if kind == "ray" else Color("#4b7038") if kind == "stilt" else Color("#6b6360") if kind == "crab" else Color("#8f8040")
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	var w := Node2D.new()
	w.scale = Vector2(zoom, zoom * cos(deg_to_rad(TILT)))
	vp.add_child(w)
	w.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(TILT))
	layer.show_behind_parent = false
	layer.draw_fn = _sheet
	w.add_child(layer)
	var dir := ProjectSettings.globalize_path("res://assets/voxel/")
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png") and (f.begins_with("vx_dp_worm_" if kind == "moon" else "vx_dp_levi_" if kind == "levi" else "vx_dp_eel_" if kind == "eel" else "vx_dp_moth_" if kind == "moth" else "vx_dp_eater_" if kind == "eater" else "vx_dp_drinker_" if kind == "drinker" else "vx_dp_ram_" if kind == "ram" else "vx_dp_squat_" if kind == "squat" else "vx_dp_chain_" if kind == "chain" else "vx_gb_" + kind) or kind in ["ram", "squat"] and (f.begins_with("vx_ww_") or f.begins_with("vx_wreck_chunk")) or kind == "eater" and (f.begins_with("vx_ww_") or f == "vx_ship_halberd.png") or f.begins_with("vx_fx_bolt_") or f in ["vx_fl_acacia.png", "vx_ter_tree_0.png", "vx_chr_legs_marine_idle.png", "vx_chr_torso_marine.png", "vx_chr_helmet_marine.png"]):
			layer.adopt(f.get_basename(), ImageTexture.create_from_image(Image.load_from_file(dir + f)))
	layer.material.set_shader_parameter("palette", ImageTexture.create_from_image(Image.load_from_file(dir + "palette.png")))
	layer.set_tint(57, Color("#3b4049"))
	layer.set_tint(58, Color("#e0b48e"), Personal.skin_shade(Color("#e0b48e")))
	layer.set_tint(60, Color("#e0631c"))
	layer.set_tint(61, Color("#e0631c"))
	_run.call_deferred()

func _you(v, p: Vector2, face: float):
	for q in [["vx_chr_legs_marine_idle", 61], ["vx_chr_torso_marine", 61], ["vx_chr_helmet_marine", 60]]:
		v.put(q[0], p, face, 1.0, Color(q[1] / 255.0, 0, 0, 1), 0.0, p.y + q[1] * 0.0001)

func _moon(v, o: Vector2, pose: String, face: float):
	var d := Vector3(cos(deg_to_rad(face)), sin(deg_to_rad(face)), 0)
	var side := Vector3(-d.y, d.x, 0)
	var at := Vector3(o.x, o.y, 0) + d * 120.0
	var pts: Array = [at]
	var opt := {"open": 0.0, "crown": 0.1}
	match pose:
		"open":
			opt = {"open": 1.0, "crown": 0.95, "sore": {5: true, 6: true, 12: true}}
			pts += [at - d * 150 + side * 20, at - d * 330 + side * 110, at - d * 560 + side * 120, at - d * 800 - side * 30, at - d * 1100 - side * 60]
		"up":
			opt = {"open": 0.7, "crown": 0.8, "look": (d + Vector3(0, 0.2, 0.6)).normalized()}
			pts += [at - d * 130 - Vector3(0, 0, 70), at - d * 300 - Vector3(0, 0, 150), at - d * 560 + side * 90 - Vector3(0, 0, 190), at - d * 900 + side * 40 - Vector3(0, 0, 190)]
		"coil":
			opt.sore = {8: true, 14: true, 20: true}
			for i in range(1, 30):
				var a := i * 0.36
				pts.append(at + side * 0 + Vector3(cos(-a) * 230 - 230, sin(-a) * 230, -i * 6.0))
		"broken":
			opt.broken = {3: true, 4: true, 7: true, 8: true}
			pts += [at - d * 200 + side * 30, at - d * 600 - side * 60, at - d * 1100 + side * 40]
		"parts", "crystal", "moon":
			var list: Array = ["ring_a", "ring_b", "ring_c", "ring_d", "ring_o", "ring_p", "ring_x", "head", "tail", "horn_0", "horn_1", "horn_2", "fin_0", "fin_1", "fin_2", "fang_0", "fang_1"] if pose == "parts" else ["crys_0", "crys_1", "crys_2", "crys_3", "crys_0_d", "crys_1_d", "crys_2_d", "crys_3_d", "rock_0", "rock_1", "rock_2", "rock_3"] if pose == "crystal" else ["moon"]
			for i in range(list.size()):
				var up := Vector3(1, 0, 0) if (list[i] as String).begins_with("crys") else Vector3.ZERO
				var w := Limbs.aim(Vector3(0.15, 0.1, 1).normalized(), Vector3(-1, 0, 0)) if up.x > 0 else Limbs.aim(d)
				v.put_limb("vx_dp_worm_" + list[i], Vector3(o.x - cell.x * 0.4 + (i % 6 + 0.4) * cell.x * 0.15, o.y - cell.y * 0.38 + (i / 6) * cell.y * 0.42, 0), w, Vector3.ZERO, 0.75 if pose != "moon" else 3.0)
			return
		_:
			pts += [at - d * 200 + side * 30, at - d * 500 + side * 80, at - d * 800 - side * 20, at - d * 1200 - side * 100]
	v.add_light(o + Vector2(d.x, d.y) * 260, 90.0, 420.0, Color(1.0, 0.35, 0.55), 0.8)
	Moon.draw(v, Worm.even(Worm.curve(pts, 12), 20.0, 2600.0), opt)

func _levi(v, o: Vector2, pose: String, face: float):
	var d := Vector3(cos(deg_to_rad(face)), sin(deg_to_rad(face)), 0)
	var side := Vector3(-d.y, d.x, 0)
	var at := Vector3(o.x, o.y, 0) + d * 130.0
	var opt := {"t": 0.7, "open": 0.1, "spread": 0.7, "flap": 0.6}
	var pts: Array = [at, at - d * 160.0]
	match pose:
		"swim":
			pts += [at - d * 420 + side * 130, at - d * 800 - side * 90, at - d * 1200 + side * 60, at - d * 1700]
		"roar":
			opt.merge({"open": 1.0, "spread": 1.0, "sore": {2: true, 3: true, 7: true, 8: true}}, true)
			pts += [at - d * 380 + side * 60, at - d * 660 + side * 260, at - d * 800 + side * 700, at - d * 700 + side * 1200]
		"breach":
			opt.merge({"open": 0.8, "spread": 1.0, "look": (d - Vector3(0, 0, 0.6)).normalized()}, true)
			pts = [at + Vector3(0, 0, 120), at - d * 150 + Vector3(0, 0, 200), at - d * 420 + Vector3(0, 0, 150), at - d * 560 + Vector3(0, 0, -100), at - d * 600 + Vector3(0, 0, -900)]
		"broken":
			opt.merge({"open": 0.5, "antlers": [false, true], "broken": {3: true, 4: true, 5: true, 9: true, 10: true}}, true)
			pts += [at - d * 400 + side * 90, at - d * 900 - side * 200, at - d * 1500]
		"turn":
			pts += [at - d * 300 + side * 40, at - d * 520 + side * 260, at - d * 420 + side * 560, at - d * 60 + side * 700, at + d * 300 + side * 600, at + d * 500 + side * 200, at + d * 480 - side * 300]
		"parts", "heart":
			var list: Array = ["ring_a", "ring_b", "ring_o", "ring_x", "skull", "jaw", "tail", "antler_l", "antler_r_x", "fin_l", "sail_0", "sail_t", "fluke", "feel", "bead", "eel_h", "eel_b", "eel_t"] if pose == "parts" else ["heart", "claw", "puff_0", "puff_1", "puff_2"]
			for i in range(list.size()):
				v.put_limb("vx_dp_levi_" + list[i], Vector3(o.x - cell.x * 0.4 + (i % 6 + 0.4) * cell.x * 0.15, o.y - cell.y * 0.3 + (i / 6) * cell.y * 0.3, 0), Limbs.aim(d), Vector3.ZERO, 0.75)
			return
	Levi.draw(v, Worm.even(Worm.curve(pts, 12), 20.0, 2900.0), opt)

func _eel(v, o: Vector2, pose: String, face: float):
	var d := Vector3(cos(deg_to_rad(face)), sin(deg_to_rad(face)), 0)
	var side := Vector3(-d.y, d.x, 0)
	var at := Vector3(o.x, o.y, 0) + d * cell.x * 0.32
	var skin := PackedStringArray()
	for i in range(Eel.LONG):
		skin.append("c" if pose == "cold" else "o" if pose != "bend" and i % 5 in [2, 3] else "x" if pose == "bend" and i % 7 == 3 else "p" if i < 24 else "c")
	var opt := {"t": 0.7, "open": 0.05 if pose == "cold" else 0.8 if pose == "jaws" else 0.4, "flare": 0.0 if pose == "cold" else 1.0, "skin": skin}
	var pts: Array = [at, at - d * 160.0, at - d * 420 + side * 70, at - d * 800 - side * 60, at - d * 1200 + side * 50, at - d * 1700, at - d * 2300 + side * 40]
	match pose:
		"bend":
			pts = [at, at - d * 160.0, at - d * 420 + side * 160, at - d * 760 - side * 160, at - d * 1100 + side * 130, at - d * 1500 - side * 100, at - d * 2200]
		"parts":
			var list := ["ring_c0", "ring_c1", "ring_p0", "ring_o0", "ring_o1", "ring_x", "neck", "gill_l", "skull", "jaw", "tail_h", "tail_c", "sail_h0", "sail_h1", "sail_c0", "vane_l_h", "vane_r_c", "berg_0", "berg_1", "berg_2", "berg_3", "berg_4", "berg_5", "chip_0"]
			for i in range(list.size()):
				v.put_limb("vx_dp_eel_" + list[i], Vector3(o.x - cell.x * 0.44 + (i % 6 + 0.4) * cell.x * 0.15, o.y - cell.y * 0.3 + (i / 6) * cell.y * 0.24, 0), Limbs.aim(d), Vector3.ZERO, 0.9)
			return
	Eel.draw(v, Worm.even(Worm.curve(pts, 12), 20.0, 2900.0), opt)

func _eater(v, o: Vector2, pose: String):
	var field := pose == "field"
	if pose in ["field", "wrecks"]:
		var i := 0
		for w in [["war_stern_p0", -760, 420, 1.9], ["haul_mid", -330, 660, 1.7], ["war_bow", 330, 640, 2.1], ["war_mid_p1", 800, 380, 1.8], ["haul_stern_p0", 800, -330, 1.4], ["haul_bow_p0", -830, -260, 1.5], ["war_bow", -420, -640, 1.4], ["fast_tail_p0", 400, -680, 1.4]]:
			i += 1
			Eater.hulk(v, {"m": "vx_ww_" + str(w[0]), "s": w[3], "turn": i * 2.1, "roll": i * 1.7}, Vector3(o.x + float(w[1]), o.y - 130 + float(w[2]), 0 if int(w[2]) > 0 else -120))
		if pose == "wrecks":
			return
		v.add_light(o + Vector2(0, -60), 160.0, 900.0, Color(1.0, 0.24, 0.14), 1.0)
		pose = "hang"
	if pose == "parts":
		var list := ["bell_b", "bell_f", "lobe_0", "lobe_x", "hub", "long_a", "long_b", "mouth_0", "mouth_1", "thin", "hair_0", "knot", "knot_x", "grip", "glob", "rag_0"]
		for i in range(list.size()):
			v.glass = list[i].begins_with("bell")
			v.put_limb("vx_dp_eater_" + list[i], Vector3(o.x - cell.x * 0.42 + (i % 4 + 0.5) * cell.x * 0.21, o.y - cell.y * 0.4 + (i / 4) * cell.y * 0.27, 0), Basis(), Vector3.ZERO, 0.6)
			v.glass = false
		return
	var full := pose == "full"
	var ax := Eater.axis({"lean": 0.5}.get(pose, 0.1), 0.5 if full else 0.0)
	var q := {"p": Vector3(o.x, o.y - 60, 40), "way": Eater.frame(ax), "scale": 1.5, "t": 1.0, "sq": 1.0 if pose == "beat" else 0.0, "ship": 0.0, "fat": 1.0 if full else 0.0}
	var lag := Vector3(0.2, 0.1, 0) if pose == "lean" else Vector3.ZERO
	q.lag = lag
	q.lobes = [{"on": pose != "broken", "gild": 0.7 if full else 0.0}, {"on": true, "gild": 0.7 if full else 0.0}]
	Eater.hang(q, lag)
	q.arms = []
	var tips := [Vector3(-470, 270, 10), Vector3(470, 270, 10), Vector3(-720, 20, 0), Vector3(720, 20, 0), Vector3(-560, -230, -50), Vector3(560, -230, -50)]
	for i in range(6):
		var w := {"m": ["vx_ww_war_bow", "vx_ww_haul_mid", "vx_ww_war_stern_p0", "vx_ww_war_mid_p0"][i % 4], "s": 0.95, "r": 74.0, "turn": i * 1.3, "roll": i * 2.0}
		q.arms.append({"line": Eater.arm(q, i, Vector3(o.x, o.y - 60, 0) + tips[i]), "dead": pose == "broken" and i % 2 == 0, "hulk": w if i < 4 else {}, "gild": 0.6 if i < 2 and not full and not field else 0.0})
	Eater.draw(v, q)

func _ram(v, o: Vector2, pose: String, face: float):
	if pose == "parts":
		var list := ["head", "ram_0", "ram_1", "ram_2", "jaw", "fin", "fluke", "seg_0", "seg_3", "vein_0", "vein_1", "vein_2", "vein_0_x", "spear", "float", "bit_0", "rag_0", "cord", "rock_0", "rock_1"]
		for i in range(list.size()):
			v.put_limb("vx_dp_ram_" + list[i], Vector3(o.x - cell.x * 0.42 + (i % 5 + 0.5) * cell.x * 0.17, o.y - cell.y * 0.34 + (i / 5) * cell.y * 0.27, 0), Limbs.aim(Vector3(0.3, 0.9, 0)) if i < 5 else Basis(), Vector3.ZERO, 0.8)
		return
	if pose in ["field", "wrecks"]:
		face = 24.0
		for q in [["vx_ww_haul_bow_p0", Vector2(-520, 330), 1.4, 0.4], ["vx_ww_war_mid_p1", Vector2(560, -360), 1.4, 1.9], ["vx_ww_old_p1", Vector2(-640, -260), 1.5, 2.6], ["vx_ww_barge_tug", Vector2(300, 430), 1.3, 5.2], ["vx_ww_haul_stern_p0", Vector2(690, 260), 1.2, 3.5]]:
			Eater.hulk(v, {"m": q[0], "s": q[2], "turn": q[3], "roll": float(q[3]) * 2.0}, Vector3(o.x + q[1].x, o.y + q[1].y, -160.0))
		for q in [Vector2(-180, -400), Vector2(720, 40), Vector2(-760, 90), Vector2(20, 460)]:
			v.put_limb("vx_dp_ram_float", Vector3(o.x + q.x, o.y + q.y, -60), Limbs.aim(Vector3(0.3, 0.2, 1.0)), Vector3(0, 0, 14), 1.4)
		if pose == "wrecks":
			return
	var d := Vector3(cos(deg_to_rad(face)), sin(deg_to_rad(face)), 0)
	var side := Vector3(-d.y, d.x, 0)
	var line := PackedVector3Array()
	for i in range(60):
		var u := i * 20.0
		var bend := 260.0 * pow(u / 1100.0, 2.0) if pose == "turn" else 0.0
		line.append(Vector3(o.x, o.y, 0) + d * (420.0 - u) + side * bend + Vector3(0, 0, 40.0 * pow(u / 1100.0, 2.0) * sin(u * 0.004 + 1.0)))
	var f := Ram.frames(line, 20.0, Vector2(0.12, 0.05) if pose == "turn" else Vector2.ZERO)
	var veins: Array = range(6).map(func(i): return {"on": not (pose == "cracked" and i % 3 == 0 or pose == "broken" and i % 3 < 2), "gild": 0.6 if pose == "cracked" and i % 3 == 1 else 0.0})
	var lines: Array = []
	for k in range(Ram.LINES):
		var a := Ram.ring(f, k)
		var L := PackedVector3Array([a])
		for i in range(1, 12):
			L.append(a - d * 26.0 * i + side * (18.0 * sin(i * 0.6 + k) + (k - 1) * 9.0 * i) - Vector3(0, 0, 3.0 * i))
		lines.append(L)
	Ram.draw(v, f, {"jaw": 1.0 if pose == "call" else 0.15 if pose == "charge" else 0.0, "ram": 1 if pose == "cracked" else 2 if pose == "broken" else 0, "veins": veins, "fins": [0.2, 0.2], "sweep": 0.7 if pose == "charge" else 0.1, "tail": 0.3, "lines": lines})

func _squat(v, o: Vector2, pose: String, face: float):
	if pose in ["field", "wrecks"]:
		face = 32.0
		for x in range(-2, 3):
			for y in range(-3, 2):
				if absi(x) + absi(y + 1) > 3:
					continue
				if (x * 7 + y * 3) % 5 in [0, 1] and x < 2 and y < 1:
					v.put("vx_dp_squat_deck_%d" % (absi(x + y) % 2), o + Vector2(x + 0.5, y + 0.5) * 300.0, PI / 2 * absi(x), 1.0, Color(0, 0, 0, 1), -174.0, -3.4e6)
				v.put("vx_dp_squat_node", o + Vector2(x, y) * 300.0, 0.0, 1.0, Color(0, 0, 0, 1), -174.0, -2.5e6)
				if (x * 5 + y * 3) % 7 != 0 and x < 2 and absi(x + 1) + absi(y + 1) < 4:
					v.put("vx_dp_squat_beam", o + Vector2(x + 0.5, y) * 300.0, 0.0, 1.0, Color(0, 0, 0, 1), -172.0, -3.0e6)
				if (x * 3 + y * 5) % 8 != 0 and y < 1 and absi(x) + absi(y + 2) < 4:
					v.put("vx_dp_squat_beam", o + Vector2(x, y + 0.5) * 300.0, PI / 2, 1.0, Color(0, 0, 0, 1), -172.0, -3.0e6)
		for q in [["vx_ww_haul_bow_p0", Vector2(-480, 230), 1.4, 0.4], ["vx_ww_war_mid_p1", Vector2(470, -480), 1.4, 1.9], ["vx_ww_old_p1", Vector2(-420, -640), 1.5, 2.6], ["vx_ww_haul_stern_p0", Vector2(620, 60), 1.2, 3.5]]:
			Eater.hulk(v, {"m": q[0], "s": q[2], "turn": q[3], "roll": 0.0}, Vector3(o.x + q[1].x, o.y + q[1].y, -110.0))
		if pose == "wrecks":
			return
	var yaw := deg_to_rad(face)
	var f := Vector3(cos(yaw), sin(yaw), 0)
	var w := Limbs.aim(f)
	var out := 1.0 if pose != "hide" else 0.0
	var mouth := Vector3(o.x, o.y, -20)
	var at := mouth + f * (Squat.NECK if pose != "hide" else Squat.IN) * Squat.U - Vector3(0, 0, 6)
	var p := func(q: Vector3) -> Vector3: return at + w.x * q.x + w.y * q.y + w.z * q.z
	var feet: Array = range(4).map(func(i):
		var h := Squat.home(Vector2(at.x, at.y), yaw, i)
		return Vector3(h.x, h.y, -150) if out > 0.0 else p.call(Vector3(142.0 - 10.0 * (i % 2), (-22.0 if i < 2 else 22.0) * (1.0 + 0.9 * (i % 2)), -26.0) * Squat.U * Vector3(1, -1, 1)))
	var claws := [[p.call(Vector3(258, 205, -14)), w * Vector3(1, -0.30, -0.04).normalized(), w.z, 0.75], [p.call(Vector3(250, -168, -26)), w * Vector3(1, 0.34, -0.08).normalized(), w.z, 0.65]]
	if pose == "hide":
		claws = [[p.call(Vector3(236, 122, -14)), w * Vector3(0.06, -1, 0).normalized(), w.x, 0.0], [p.call(Vector3(196, -92, -30)), w * Vector3(0.75, 0.65, -0.1).normalized(), w.z, 0.0]]
	Squat.draw(v, {"at": at, "way": w, "hull": [mouth, w] if pose != "bare" else [], "in": pose == "hide", "tail": Squat.tail(at, w, 0.5, 0.0) if pose == "bare" else [], "feet": feet, "claws": claws,
		"spots": [1, 0, 0, 1, 1, 1], "swell": 1.0 - 0.6 * out, "hot": [0, 0, 0, 0, 0, 0], "feel": [Squat.feeler(at, w, 1.0, 0.4), Squat.feeler(at, w, -1.0, -0.3)], "shut": 1.0 - out})

func _chain(v, o: Vector2, pose: String):
	if pose == "parts":
		var list := ["bell", "gut", "gut_hot", "gut_x", "sting_0", "sting_1", "sting_x", "tuft_0", "tuft_1", "pearl", "head_f", "head_b", "heart", "heart_x", "collar", "rag_0"]
		for i in range(list.size()):
			v.glass = list[i] in ["bell", "head_f", "head_b"]
			v.put_limb("vx_dp_chain_" + list[i], Vector3(o.x - cell.x * 0.42 + (i % 4 + 0.5) * cell.x * 0.21, o.y - cell.y * 0.4 + (i / 4) * cell.y * 0.27, 0), Basis(), Vector3.ZERO, 0.6)
			v.glass = false
		return
	var line := Chain.lie({"c": o + Vector2(20, -20), "rx": 860.0, "ry": 900.0, "a0": 2.05, "way": -1.0, "gap": 0.95, "curl": 1500.0, "t": 1.0})
	var h := {"p": Vector3(o.x - 300, o.y + 560, 60), "face": Vector3(0.80, -0.50, 0.25).normalized(), "open": 0.6}
	Chain.lead(line, h.p, h.face, 1.0)
	var q := {"line": line, "way": -1.0, "t": 1.0, "reach": 1.25, "head": h, "bright": {}, "glow": {}}
	for i in range(0, Chain.BELLS, 4):
		q.bright[i] = true
	if pose == "lit":
		q.gild = {8: 0.6, 24: 0.6}
	if pose == "broken":
		q.dead = {7: true, 8: true, 9: true}
	v.add_light(Vector2(h.p.x, h.p.y) + Vector2(120, -90), 90.0, 420.0, Chain.PINK, 1.0)
	for i in range(3, 40, 4):
		var b := Chain.bell(line, i, -1.0, 1.0)
		v.add_light(Vector2(b.x, b.y), 60.0, 330.0, Chain.VIOLET, 0.7)
	Chain.draw(v, q)

func _drinker(v, o: Vector2, pose: String):
	if pose == "parts":
		var list := ["dome_b", "dome_f", "melt", "hub", "plate_0", "plate_1", "arm_a", "arm_b", "stump", "bulge", "tent", "curl_0", "glob", "spout_0", "spout_1", "slab_0", "slab_1", "slab_2", "shard_0", "shard_1"]
		for i in range(list.size()):
			v.glass = list[i].begins_with("dome")
			v.put_limb("vx_dp_drinker_" + list[i], Vector3(o.x - cell.x * 0.42 + (i % 5 + 0.5) * cell.x * 0.17, o.y - cell.y * 0.38 + (i / 5) * cell.y * 0.25, 0), Basis(), Vector3.ZERO, 0.6)
			v.glass = false
		return
	var q := {"p": Vector3(o.x, o.y + 130, 450), "way": Eater.frame(Drinker.axis(0.0, 0.0)), "scale": 1.35, "t": 1.0, "fill": {"full": 1.0, "low": 0.1, "empty": 0.0}.get(pose, 0.55), "whirl": 1.0 if pose == "whirl" else 0.0, "glow": 0.6 if pose == "full" else 0.0, "empty": pose == "empty"}
	q.crown = range(Drinker.PLATES).map(func(i): return null if pose == "broken" and i % 3 == 0 else {"shut": -1.0, "whirl": 1.0, "full": 0.8}.get(pose, 0.0))
	q.arms = []
	for i in range(6):
		var a: float = Drinker.ROOTS[i]
		q.arms.append({"line": Drinker.arm(q, i, Vector3(o.x + cos(a) * 120.0, o.y + 130 + sin(a) * 90.0, -130)), "dead": pose == "broken" and i < 2, "gild": 0.6 if i < 2 and pose == "sit" else 0.0, "gulps": [0.3, 0.75] if i % 2 == 0 else [0.5]})
	v.add_light(o + Vector2(0, 130), -60.0, 420.0, Color(1.0, 0.55, 0.15), 1.0)
	Drinker.draw(v, q)

func _moth(v, o: Vector2, pose: String, face: float):
	if pose == "parts":
		var list := ["fore", "hind", "fore_x", "hind_x", "eye_f", "eye_h", "dim_f", "dim_h", "slit", "head", "lamp", "chest", "ring", "tuft", "horn", "leg", "claw", "shred_0", "shred_1", "shred_2", "scale_0", "bf_wings", "bf_body"]
		for i in range(list.size()):
			v.put_limb("vx_dp_moth_" + list[i], Vector3(o.x - cell.x * 0.44 + (i % 6 + 0.4) * cell.x * 0.16, o.y - cell.y * 0.4 + (i / 6) * cell.y * 0.27, 0), Basis(), Vector3.ZERO, 0.6)
		return
	var d := Vector3(cos(deg_to_rad(face)), sin(deg_to_rad(face)), 0)
	var way := Limbs.aim(d, Vector3(0, 0.35, 1).normalized())
	var fore: Dictionary = {"wide": {"lift": 0.18, "fan": 0.10}, "guard": {"lift": -0.1, "fan": -0.75, "curl": -0.4}, "dart": {"lift": 0.3, "fan": -1.0}, "high": {"lift": 1.15, "curl": 0.3}, "torn": {"lift": 0.35}, "blind": {"lift": 0.05}}[pose]
	var hind := fore.duplicate()
	hind.lift = float(hind.lift) * 0.7
	hind.fan = float(hind.get("fan", 0.0)) * 0.3
	var eyes: Array = {"torn": [-1.0, 1.0, 1.0, 1.0, 1.0, 1.0], "blind": [-1.0, -1.0, -1.0, -1.0, 1.0, 1.0], "guard": [0.0, 0.0, 0.0, 0.0, 0.3, 0.3]}.get(pose, [1.0, 1.0, 1.0, 1.0, 1.0, 1.0])
	v.add_light(o + Vector2(d.x, d.y) * 150, 90.0, 320.0, Color(1.0, 0.5, 0.2), 0.7)
	Moth.draw(v, {"p": Vector3(o.x, o.y - 40, 20), "way": way, "look": Limbs.aim(d, Vector3(0, 0.1, 1).normalized()), "t": 0.6, "eyes": eyes, "see": Vector3(o.x + 60, o.y + 300, 0),
		"wings": {"fore": [Moth.wing(fore), Moth.wing(fore)], "hind": [Moth.wing(hind), Moth.wing(hind)]}})

func _worm(v, o: Vector2, pose: String):
	var at := func(x, y, z): return Vector3(o.x + x * 1.45, o.y + y * 1.45, z * 1.45)
	var flat := func(_p): return 0.0
	var opt := {"ground": flat, "head": Vector2(0.45, 0.9).normalized(), "n": 40, "open": 0.0}
	var pts: Array = []
	match pose:
		"mouth", "rear", "shut", "broken":
			pts = [at.call(40, 70, 190), at.call(14, 30, 205), at.call(-10, -20, 170), at.call(-20, -40, 90), at.call(-14, -34, 0), at.call(0, -20, -70)]
			opt.look = Vector3(0.4, 0.85, -0.25).normalized() if pose != "mouth" else Vector3(0.12, 0.95, 0.25).normalized()
			opt.open = 0.0 if pose == "shut" else 1.0 if pose == "mouth" else 0.75
			if pose == "broken":
				opt.broken = {1: true, 2: true, 6: true, 7: true}
				opt.jaws = [true, false, true, false]
		"arch":
			pts = [at.call(170, 60, -40), at.call(120, 40, 40), at.call(40, 10, 95), at.call(-50, -20, 80), at.call(-120, -40, 0), at.call(-150, -50, -60)]
			opt.head = Vector2(1, 0.3).normalized()
			opt.mouth = false
		"stun":
			pts = [at.call(90, 80, 40), at.call(50, 60, 44), at.call(-30, 40, 42), at.call(-90, -10, 40), at.call(-120, -70, 30), at.call(-130, -110, -40)]
			opt.head = Vector2(1, 0.4).normalized()
			opt.look = Vector3(0.9, 0.42, -0.12).normalized()
			opt.stretch = 1.55
			opt.open = 0.35
	Worm.draw(v, Worm.curve(pts), opt)

func _hill(v, o: Vector2, pose: String, yaw: float):
	var flat := func(_p): return 0.0
	if pose == "parts":
		var i := 0
		for n in ["shell_f", "shell_m", "shell_r", "shell_m_x", "ground_m", "ground_f", "ground_m_x", "chest", "rump", "core", "thigh", "shin", "shin_f", "shin_x", "foot", "neck", "tail", "tuft", "head", "head_s", "jaw", "mask", "mask_x", "horn", "horn_x", "fin_0", "boulder_0", "boulder_1"]:
			var p := o + Vector2(-440 + (i % 6) * 175, -330 + (i / 6) * 230)
			v.put_limb("vx_gb_hill_" + n, Vector3(p.x, p.y, 40), Basis(Vector3(0, 0, 1), 0.6), Vector3(0, 0, 0))
			i += 1
		return
	var q := {"at": Vector3(o.x, o.y, 0), "way": Hill.axes(yaw), "lift": Hill.STAND, "ground": flat, "order": o.y, "stones": [true, true, true, true, true], "trees": [true, true, true, true, true],
		"sway": 0.0}
	var f := Vector3(cos(yaw), sin(yaw), 0)
	var side := Vector3(-f.y, f.x, 0)
	q.feet = range(4).map(func(k): return Hill.home(q, k, flat))
	q.turn = [yaw + 0.12, yaw - 0.12, yaw + 0.2, yaw - 0.2]
	q.head = Hill.point(q, Vector3(122, 0, 58))
	q.look = f + Vector3(0, 0, -0.35)
	match pose:
		"walk":
			q.feet[0] += f * 60.0
			q.feet[3] += f * 50.0
			q.feet[1] -= f * 45.0
			q.feet[2] -= f * 40.0
			q.way = Hill.axes(yaw, 0.0, 0.04)
			q.head = Hill.point(q, Vector3(124, 8, 52))
			q.look = f + side * 0.3 + Vector3(0, 0, -0.3)
		"charge":
			q.lift = Hill.STAND - 9.0
			q.way = Hill.axes(yaw, -0.09)
			q.feet[0] += f * 85.0
			q.feet[1] += f * 40.0 + Vector3(0, 0, 25)
			q.feet[2] -= f * 70.0
			q.feet[3] -= f * 20.0
			q.head = Hill.point(q, Vector3(126, 0, 34))
			q.look = f + Vector3(0, 0, -0.62)
			q.open = 0.25
		"sleep":
			q.lift = Hill.LIE
			q.legs = false
			q.head = Hill.point(q, Vector3(116, 14, 0)) * Vector3(1, 1, 0) + Vector3(0, 0, 16)
			q.look = f + side * 0.35 + Vector3(0, 0, -0.1)
			q.shut = true
		"split":
			q.split = 1.0
			q.head = Hill.point(q, Vector3(120, 0, 66))
			q.open = 0.6
		"stun":
			q.lift = 6.0
			q.way = Hill.axes(yaw, -0.06, 0.08)
			q.head = Hill.point(q, Vector3(122, 10, 6))
			q.look = f + side * 0.3 + Vector3(0, 0, -0.18)
			q.roll = 0.3
			q.open = 0.35
		"roar":
			q.way = Hill.axes(yaw, 0.1)
			q.head = Hill.point(q, Vector3(120, 0, 74))
			q.look = f + Vector3(0, 0, 0.12)
			q.open = 1.0
		"broken":
			q.lost = {"brow": true, "horns": true, "knees": true, "shell": true}
			q.stones = [false, true, false, false, true]
			q.trees = [true, false, false, true, false]
		"gold":
			q.gild = {"brow": 0.6, "plate0": 0.6, "plate1": 0.6, "plate2": 0.6}
			q.trees = [false, false, false, false, false]
		"plates":
			q.lost = {"shell_f": true}
			q.trees = [false, false, false, false, false]
		"spine":
			q.split = 1.0
			q.gild = {"spine": 0.6}
			q.trees = [false, false, false, false, false]
		"tip", "over":
			q.trees = [false, false, false, false, false]
			Hill.turn_over(q, 0.45 if pose == "tip" else 1.0, 1.0, [0.2, 0.9, 0.7, 0.1])
			q.head = Hill.point(q, Vector3(120, 0, 40))
			q.look = f + Vector3(0, 0, 0.1)
			q.roll = PI * (0.45 if pose == "tip" else 1.0)
	if pose != "sleep":
		q.tail = Hill.hang(q, 0.5)
	else:
		for b in Hill.banks(o, yaw):
			v.put(b[0], b[1], b[2], b[3], Color(0, 0, 0, 1), 0.0, b[1].y)
	Hill.draw(v, q)

func _parts(v, o: Vector2):
	var i := 0
	for n in ["ring_a", "ring_b", "ring_c", "ring_d", "blade_0", "blade_1", "blade_2", "blade_3", "blade_4", "frill", "frill_b", "frill_c", "tusk", "tusk_x", "scythe", "scythe_x"]:
		var p := o + Vector2(-240 + (i % 4) * 165, -230 + (i / 4) * 185)
		v.put_limb("vx_gb_worm_" + n, Vector3(p.x, p.y, 60), Basis(Vector3(0, 0, 1), 0.7), Vector3(0, 0, 25))
		i += 1

func _krak(v, o: Vector2, pose: String, yaw: float):
	var flat := func(_p): return 0.0
	if pose in ["parts", "props"]:
		var i := 0
		var names := ["arm_a", "arm_b", "arm_c", "arm_tip", "arm_x", "skull", "eye", "eye_x", "lid", "brow", "beak_u", "beak_l", "mantle_0", "mantle_1", "mantle_2", "mantle_3", "mantle_0_x", "mantle_3_x", "fin", "fin_x"]
		if pose == "props":
			names = ["floe_0", "floe_1", "floe_0_c", "floe_0_r", "rig", "carcass", "dome", "lip", "winch", "winch_x", "hook", "chunk", "raft_0", "raft_1", "shard_0", "shard_1", "spray_0", "spray_1", "spray_2", "spray_3", "spray_4", "blot", "cloud_1", "cloud_3"]
		for n in names:
			var p := o + Vector2(-440 + (i % 5) * 220, -390 + (i / 5) * 230)
			if pose == "props":
				v.put("vx_gb_krak_" + n, p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
			else:
				v.put_limb("vx_gb_krak_" + n, Vector3(p.x, p.y, 40), Basis(Vector3(0, 0, 1), 0.7), Vector3(0, 0, 0))
			i += 1
		return
	var f := Vector3(cos(yaw), sin(yaw), 0)
	var side := Vector3(-f.y, f.x, 0)
	var at := Vector3(o.x, o.y, 0)
	var arms := {"up": ["up"], "rear": ["rear"], "slam": ["flat"], "throw": ["hold"], "sweep": ["flat"], "stump": ["up"], "grip": ["grip"]}
	if arms.has(pose):
		var q := {"bear": yaw, "pitch": Kraken.pose(arms[pose][0]), "wave": 0.0 if pose == "slam" else 0.6, "t": 1.0, "ground": flat, "rest": 1.0 if pose == "slam" else 0.5 if pose == "sweep" else 0.0, "to": 0.4 if pose == "stump" else 1.0}
		if pose == "sweep":
			q.turn = [-0.9, -0.5, 0.2, 0.6]
		Kraken.draw_arm(v, Kraken.arm(at + Vector3(0, 0, -30), q), {"ground": flat, "cut": pose == "stump"})
		return
	var q := {"head": at + f * 60.0 + Vector3(0, 0, 110), "look": f + Vector3(0, 0, -0.35), "ground": flat, "order": o.y, "aim": at + f * 500.0, "flap": 0.1,
		"body": [at - f * 75.0 + Vector3(0, 0, 40), at - f * 110.0 - Vector3(0, 0, 90), at - f * 120.0 - Vector3(0, 0, 250)]}
	var line := [at - f * 120.0 + side * 10 + Vector3(0, 0, 48), at - f * 230.0 + side * 40.0 + Vector3(0, 0, 40), at - f * 380.0 + side * 110.0 + Vector3(0, 0, 30)]
	match pose:
		"lie", "back", "broken", "dead":
			q.head = at + f * 60.0 + Vector3(0, 0, 44)
			q.look = f + Vector3(0, 0, -0.05)
			q.body = line
			q.open = 0.3
			if pose == "broken":
				q.lost = {"crown": true, "fins": true, "eye": true}
			if pose == "dead":
				q.lost = {"crown": true}
				q.shut = 0.8
				q.roll = 0.35
				q.glow = 0.0
		"haul":
			q.head = at + f * 60.0 + Vector3(0, 0, 80)
			q.look = f + Vector3(0, 0, -0.1)
			q.body = line
			q.open = 1.0
		"rise":
			q.open = 0.8
	q.arms = Kraken.feelers(q, 1.0, 0.2 if pose == "rise" else 0.7)
	Kraken.draw(v, q)

func _ray(v, o: Vector2, pose: String, yaw: float):
	var form := pose.get_slice("-", 0) if pose.contains("-") else "storm"      # stone-up
	pose = pose.get_slice("-", 1) if pose.contains("-") else pose
	var flat := func(_p): return 0.0
	if pose in ["parts", "props"]:
		var i := 0
		var names := ["jaw", "eye", "eye_x", "horn", "horn_x", "tail_a", "tail_b", "tail_x", "blade", "bust", "rod"]
		if pose == "props":
			names = ["st_plate_0", "st_plate_1", "st_plate_2", "st_plate_3", "st_eye", "st_eye_x", "st_blade", "st_tail_a", "st_tail_b", "st_tail_x", "st_bust"] if form == "stone" else ["sp_eye", "sp_eye_x", "sp_blade", "sp_tail_a", "sp_tail_x", "sp_bust", "sp_star"] if form == "spotted" else ["spire_0", "spire_1", "spire_0_h", "spire_1_h", "spire_0_c", "spire_1_c", "spire_0_r", "spire_1_r", "rod", "rod_x", "wreck", "roost", "scar", "scorch_0", "scorch_1", "scorch_2", "shard_0", "shard_1", "shard_2", "shard_3"]
		for n in names:
			var p := o + Vector2(-440 + (i % 5) * 220, -390 + (i / 5) * 230)
			if pose == "props":
				v.put("vx_gb_ray_" + n, p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
			else:
				v.put_limb("vx_gb_ray_" + n, Vector3(p.x, p.y, 40), Basis(Vector3(0, 0, 1), 0.7), Vector3(0, 0, 0))
			i += 1
		return
	var h := 60.0
	var q := {"form": form, "yaw": yaw, "pitch": 0.0, "roll": 0.0, "ground": flat, "order": o.y, "t": 1.0, "beat": 1.0, "veins": [[1, 1, 1], [1, 1, 1]], "grip": 0.3, "open": 0.3,
		"wings": [Ray.wing({"lift": 0.08}), Ray.wing({"lift": 0.08})], "tail": {"turn": 0.3, "lift": 0.1, "t": 1.0, "wave": 0.4}}
	match pose:
		"up":
			q.wings = [Ray.wing({"lift": 0.55, "curl": 0.5, "sweep": -10}), Ray.wing({"lift": 0.55, "curl": 0.5, "sweep": -10})]
		"down":
			h = 110.0
			q.wings = [Ray.wing({"lift": -0.35, "curl": -0.4, "sweep": -14}), Ray.wing({"lift": -0.35, "curl": -0.4, "sweep": -14})]
		"bank":
			h = 120.0
			q.roll = -0.55
			q.wings = [Ray.wing({"lift": 0.2, "curl": 0.4}), Ray.wing({"lift": 0.0, "curl": 0.3})]
			q.tail.turn = 0.9
		"dive":
			h = 130.0
			q.pitch = -0.5
			q.wings = [Ray.wing({"lift": 0.35, "curl": 0.3, "sweep": -50}), Ray.wing({"lift": 0.35, "curl": 0.3, "sweep": -50})]
		"feed":
			h = 75.0
			q.pitch = -0.35
			q.open = 1.0
			q.grip = 0.9
			q.wings = [Ray.wing({"lift": 0.35, "curl": 0.7, "sweep": -8}), Ray.wing({"lift": 0.35, "curl": 0.7, "sweep": -8})]
			q.tail.lift = 0.5
		"coil":
			q.tail = {"turn": 1.0, "late": 1.6, "lift": 0.7, "t": 1.0, "wave": 0.1}
			q.roll = 0.25
		"sting", "stab":
			h = 80.0
			q.tail = {"turn": 0.0, "lift": 0.0, "t": 1.0, "wave": 0.2, "aimed": 1.0, "aim": Vector3(o.x, o.y, 0) + Basis(Vector3(0, 0, 1), yaw) * Vector3(-330, 40, 190 if pose == "sting" else 4)}
			q.gild = {"tail": 0.6}
		"gold":
			q.gild = {"back": 0.6}
		"bare":
			q.lost = {"back": true}
		"lash":
			q.tail = {"turn": -1.6, "late": 0.2, "lift": -0.3, "t": 1.0, "wave": 0.1}
			q.roll = -0.2
		"crash", "dead":
			h = 16.0 * 1.5
			q.lie = flat
			q.roll = 0.10
			q.pitch = -0.06
			q.wings = [Ray.wing({"lift": -0.30, "curl": -0.2, "sweep": -22}), Ray.wing({"lift": -0.16, "curl": 0.5, "sweep": 8})]
			q.tail = {"turn": 0.7, "late": 0.4, "lift": -0.4, "t": 1.0, "wave": 0.2}
			q.veins = [[0, 0, 0], [0.6, 1, 0.6]]
			if pose == "dead":
				q.veins = [[0, 0, 0], [0, 0, 0]]
				q.shut = 1.0
				q.glow = 0.0
		"broken":
			q.lost = {"tail": true, "horns": true}
			q.tail.to = 0.55
			q.veins = [[1, 0, 1], [0, 1, 1]]
		"bolt":
			h = 150.0
			q.charge = 0.7
	q.p = Vector3(o.x, o.y, h)
	Ray.settle(q)
	if form == "cloud":                                    # each cell a moment later
		q.veil = {"rise": [9.0, 0.0, 0.0, -14.0], "fall": [9.0, 0.0, 0.0, 16.0], "turn": [9.0, 0.0, 18.0, 0.0]}.get(pose, [12.0, 0.0, 0.0, 0.0])
		q.veil[1] = step
		q.t = 1.0 + step * 0.35
		q.wings.map(func(w): w.merge({"amp": 0.30, "beat": step * 0.8}, true))
	Ray.draw(v, q)
	if pose == "bolt":
		for s in range(2):
			for k in [0.35, 0.95]:
				var a := Ray.vein(q, s, 1, k)
				Ray.bolt(v, a, Vector3(a.x, a.y, 0), s * 10 + int(k * 10), 0.7)

func _sheet(v):
	var sy := cos(deg_to_rad(TILT))
	for i in range(poses.size()):
		var c := cell / Vector2(1, sy)
		var o := Vector2(i % cols, i / cols) * c + c * Vector2(0.5, 0.62)
		if kind == "moon":
			_moon(v, o, poses[i].get_slice(":", 0), float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 20.0)
		elif kind == "eel":
			_eel(v, o, poses[i].get_slice(":", 0), float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 0.0)
		elif kind == "eater":
			_eater(v, o, poses[i])
		elif kind == "drinker":
			_drinker(v, o, poses[i])
		elif kind == "ram":
			_ram(v, o, poses[i].get_slice(":", 0), float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 0.0)
		elif kind == "squat":
			_squat(v, o, poses[i].get_slice(":", 0), float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 0.0)
		elif kind == "chain":
			_chain(v, o, poses[i])
		elif kind == "moth":
			_moth(v, o, poses[i].get_slice(":", 0), float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 90.0)
		elif kind == "levi":
			_levi(v, o, poses[i].get_slice(":", 0), float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 60.0)
		elif kind == "hill":
			_hill(v, o, poses[i].get_slice(":", 0), deg_to_rad(float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 60.0))
		elif kind == "krak":
			_krak(v, o, poses[i].get_slice(":", 0), deg_to_rad(float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 60.0))
		elif kind == "ray":
			step = i * 0.9
			_ray(v, o, poses[i].get_slice(":", 0), deg_to_rad(float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 60.0))
		elif kind == "crab":
			_crab(v, o, poses[i].get_slice(":", 0), deg_to_rad(float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 60.0))
		elif kind == "stilt":
			_stilt(v, o, poses[i].get_slice(":", 0), deg_to_rad(float(poses[i].get_slice(":", 1)) if poses[i].contains(":") else 60.0))
		elif poses[i] == "parts":
			_parts(v, o)
		else:
			_worm(v, o, poses[i])
		if poses[i] in ["field", "wrecks"]:
			continue
		_you(v, o + (Vector2(190, 210) if kind != "worm" else Vector2(190, 215)), -2.0)

func _crab(v, o: Vector2, pose: String, yaw: float):
	if pose == "parts":
		var list := ["shell", "belly", "core", "face", "plate", "stalk", "stalk_s", "cone_0", "cone_1", "cone_2", "cone_3", "cone_4", "cone_0_x", "thigh_0", "thigh_1", "shin_0", "shin_1", "toe_0", "toe_1", "arm", "wrist", "hand_0", "hand_0_x", "hand_1", "hand_1_x", "finger_0", "finger_1"]
		for i in range(list.size()):
			var p := o + Vector2((i % 6 - 2.5) * 215.0, (i / 6 - 2.4) * 230.0)
			v.put_limb("vx_gb_crab_" + list[i], Vector3(p.x, p.y, 0), Basis(Vector3(0, 0, 1), yaw), Vector3.ZERO, 1.0, 0.0, p.y)
		return
	var b := {"at": Vector3(o.x, o.y, Crab.STAND * Crab.VOX), "way": Crab.axes(yaw), "feet": [], "ground": func(_p): return 0.0, "order": o.y, "mouth": 0.15, "lost": {}, "petal": [0.0, 0.0, 0.0, 0.0, 0.0], "core": 0.3,
		"claw": [[Vector3(92, 92, 8), Vector3(0.75, -0.65, -0.12), 0.25, 0.6], [Vector3(96, -90, 4), Vector3(0.85, 0.52, -0.12), 0.2, 0.45]], "eyes": [Vector2(0.1, 0.0), Vector2(-0.1, 0.1)]}
	var f := Vector3(cos(yaw), sin(yaw), 0)
	var r := Vector3(-f.y, f.x, 0)
	for i in range(8):
		var h := Crab.home(o, yaw, i)
		b.feet.append(Vector3(h.x, h.y, 0))
	match pose:
		"walk":
			for i in [0, 3, 4, 7]:
				b.feet[i] += r * 34.0 + Vector3(0, 0, 34)
			for i in [1, 2, 5, 6]:
				b.feet[i] -= r * 26.0
			b.way = Crab.axes(yaw, 0.0, 0.05)
		"erupt":
			b.petal = [0.75, 0.95, 0.85, 1.0, 0.8]
			b.core = 1.0
			b.mouth = 0.9
			b.at.z = 36.0 * Crab.VOX
			b.claw = [[Vector3(80, 108, 0), Vector3(0.6, 0.75, -0.2), 0.1, 0.9], [Vector3(84, -106, 0), Vector3(0.6, -0.7, -0.2), 0.1, 0.8]]
		"smash":
			b.claw[0] = [Vector3(70, 100, 80), Vector3(0.75, -0.30, 0.45), 0.35, 1.0]
			b.way = Crab.axes(yaw, 0.10, -0.06)
			b.mouth = 0.7
		"guard":
			b.claw = [[Vector3(104, 62, 16), Vector3(0.18, -0.95, 0.05), 0.9, 0.0], [Vector3(96, -72, 2), Vector3(0.25, 0.9, 0.0), 0.7, 0.0]]
		"sleep":
			b.at.z = -14.0 * Crab.VOX
			b.shut = true
		"broken":
			b.lost = {"c0": true, "c1": true, "p1": true, "p4": true}
			b.core = 0.8
			b.mouth = 0.6
	Crab.draw(v, b)

func _stilt(v, o: Vector2, pose: String, yaw: float):
	if pose in ["parts", "props"]:
		var list := ["waist", "seg_0", "seg_1", "seg_2", "bough_0", "bough_1", "bough_2", "leaf_0", "leaf_1", "leaf_2", "leaf_3", "neck", "head", "head_x", "head_s", "thigh_0", "thigh_1", "shank_0", "shank_1", "shank_2", "foot_0", "spear_0", "stump", "cap_0", "cap_1", "knot", "knot_x", "toes", "toes_f"] if pose == "parts" \
			else ["tree_0", "tree_0_c", "tree_0_r", "tree_1", "tree_1_c", "log", "knock", "knock_x", "hole", "wreck", "rub", "point", "chip_0", "chip_1", "chip_2", "chip_3", "fly_0", "fly_1", "fly_2"]
		for i in range(list.size()):
			var p := o + Vector2((i % 6 - 2.5) * 175.0, (i / 6 - 1.8) * 210.0)
			v.put("vx_gb_stilt_" + list[i], p, yaw, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		return
	var b := {"at": Vector3(o.x, o.y, Stilt.STAND * Stilt.VOX), "way": Stilt.axes(yaw), "feet": [], "turn": [0, 0, 0, 0, 0, 0, 0, 0], "sunk": [0, 0, 0, 0, 0, 0, 0, 0], "ground": func(_p): return 0.0, "order": o.y, "look": Vector3(cos(yaw), sin(yaw), -0.35), "lost": {}}
	b.lean = range(8).map(func(_i): return Vector3.ZERO)
	for i in range(8):
		var h := Stilt.home(o, yaw, i)
		b.feet.append(Vector3(h.x, h.y, 0))
	var f := Vector3(cos(yaw), sin(yaw), 0)
	var r := Vector3(-f.y, f.x, 0)
	b.head = Stilt.point(b, Vector3(30, 0, 0))
	match pose:
		"walk":
			for i in [0, 3, 4]:
				b.feet[i] += f * 45.0 + Vector3(0, 0, 50)
			for i in [1, 2, 5]:
				b.feet[i] -= f * 40.0
		"spear":
			b.feet[0] += f * 60.0 + Vector3(0, 0, 250)
			b.lean[0] = Vector3(0, 0, 1) + f * 0.5
			b.way = Stilt.axes(yaw, 0.12, 0.05)
		"stuck":
			b.feet[0] += f * 70.0 - Vector3(0, 0, 40)
			b.way = Stilt.axes(yaw, -0.12, 0.08)
			b.head = Stilt.point(b, Vector3(30, 4, -5))
		"sleep", "tree", "half", "opening":
			var u: float = {"half": 0.62, "opening": 0.3}.get(pose, 1.0)
			b.at.z = (lerpf(100.0, 112.0, u) + 13.0 * sin(PI * u)) * Stilt.VOX
			b.tuck = u
			b.trunk = b.way
			b.way = Stilt.axes(yaw, -1.5 * u)
			for i in range(8):
				var a: float = yaw + [0.42, -0.35, 1.15, -1.3, 1.9, -2.05, 2.75, -2.65][i]
				b.feet[i] = (b.feet[i] as Vector3).lerp(Vector3(o.x + cos(a) * 50.0, o.y + sin(a) * 50.0, 0), u)
			b.head = Stilt.point(b, Vector3(lerpf(30.0, 24.5, u), 0, -2))
			b.look = Vector3(f.x * cos(-0.4 - 1.1 * u), f.y * cos(-0.4 - 1.1 * u), sin(-0.4 - 1.1 * u))
			b.shut = u > 0.6
		"grab", "held":
			b.at.z = 70.0 * Stilt.VOX
			b.way = Stilt.axes(yaw, -0.25)
			b.head = Stilt.point(b, Vector3(33, 0, 2))
			b.look = f + Vector3(0, 0, -0.55)
		"crawl":
			b.at.z = 42.0 * Stilt.VOX
			for i in range(8):
				b.feet[i] = Vector3(o.x, o.y, 0) + (b.feet[i] - Vector3(o.x, o.y, 0)) * 1.25
			b.head = Stilt.point(b, Vector3(31, 0, 0))
			b.look = f + r * 0.2 + Vector3(0, 0, -0.1)
			b.lost = {"l0": true, "l3": true, "l5": true}
		"crash":
			b.at.z = 32.0 * 1.5
			b.way = Stilt.axes(yaw, -0.22, 0.16)
			b.head = Stilt.point(b, Vector3(32, 6, 7))
			b.look = f + r * 0.2 + Vector3(0, 0, -0.08)
			b.lost = {"l0": true, "l2": true, "l5": true}
			for i in range(8):
				b.feet[i] = Vector3(o.x, o.y, 0) + (b.feet[i] - Vector3(o.x, o.y, 0)) * 1.3
		"broken":
			b.lost = {"l1": true, "l2": true, "face": true}
			b.bare = 0.5
	Stilt.draw(v, b)

func _run():
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	quit()
