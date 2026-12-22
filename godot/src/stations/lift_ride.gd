extends RefCounted
## The ride itself, between a lift's doors shutting on you and opening again:
## you stand on the open platform while the shaft goes by, storey after storey,
## with other lifts running in the shafts either side. A transition like the
## airlock (airlock_seq.gd): draw(ci, k, tr), the next place is swapped in at
## k 0.5 and the ride simply carries on for as long as it takes to load.
## tr.opts: lift_up (which way), lift_kit (lift_car.gd KIT), lift_from.
## Models: art/voxel/pipeline/hangars.py (vx_lf_<kit>_shaft_*, _car).

const Voxel := preload("res://src/art/voxel.gd")
const LiftCar := preload("res://src/stations/lift_car.gd")
const Style := preload("res://src/ui/ui_style.gd")

const DEG := 54.0               # seen flatter than on foot, so the wall stands tall
const STOREY := 48.0            # a storey of the shaft (voxels)
const TOP := 340.0              # cruising speed (voxels a second)
const WIDE := 128.0             # a shaft's width
const REST := Vector2(1600, 900)

var duration := 2.7
var g
var stage: Stage

func _init(game):
	g = game

func draw(ci: Control, k: float, tr: Dictionary):
	if stage == null or not is_instance_valid(stage):
		stage = Stage.new(self)
		ci.add_child(stage)
	if not tr.has("lift_y"):
		tr["lift_y"] = 0.0
		tr["lift_at"] = 0.0
		if g.get("personal") != null:
			g.personal.apply_tints(stage.vox)
	var now := float(tr.get("t", 0.0)) + float(tr.get("hold", 0.0))
	var dt := clampf(now - float(tr.lift_at), 0.0, 0.1)
	tr["lift_at"] = now
	tr["lift_y"] = float(tr.lift_y) + speed(k) * TOP * dt
	stage.show_ride(k, tr)

## 0 standing .. 1 cruising.
static func speed(k: float) -> float:
	return smoothstep(0.04, 0.3, k) * (1.0 - smoothstep(0.62, 0.9, k))

## How much of the picture is there: it fades in from the car's dark doorway
## and out to the doors on the new floor.
static func shown(k: float) -> float:
	return smoothstep(0.03, 0.12, k) * (1.0 - smoothstep(0.86, 0.93, k))

## The black over the old room and the new one.
static func dark(k: float) -> float:
	return smoothstep(0.0, 0.04, k) * (1.0 - smoothstep(0.94, 1.0, k))

class Stage extends Control:
	var ride
	var vox
	var over: Control
	var glass: StyleBox
	var fall: GradientTexture2D
	var k := 0.0
	var tr := {}
	var seen := 0

	func _init(r):
		ride = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		vox = Voxel.new(null)
		vox.show_behind_parent = false
		vox.draw_fn = draw_shaft
		vox.material.set_shader_parameter("sun_dir", Vector3(-0.2, 0.7, 0.7))
		vox.material.set_shader_parameter("sun_power", 0.07)
		vox.material.set_shader_parameter("bands", 14.0)
		vox.material.set_shader_parameter("amb_col", Color(0.13, 0.145, 0.19))
		add_child(vox)
		glass = Style.panel()
		var gr := Gradient.new()
		gr.set_color(0, Color(0.01, 0.015, 0.03, 0.0))
		gr.set_color(1, Color(0.01, 0.015, 0.03, 0.88))
		gr.add_point(0.35, Color(0.01, 0.015, 0.03, 0.0))
		fall = GradientTexture2D.new()          # the shaft falls away into the dark
		fall.gradient = gr
		fall.fill = GradientTexture2D.FILL_RADIAL
		fall.fill_from = Vector2(0.5, 0.52)
		fall.fill_to = Vector2(1.05, 0.52)
		over = Control.new()
		over.set_anchors_preset(Control.PRESET_FULL_RECT)
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.draw.connect(draw_over)
		add_child(over)

	func show_ride(kk: float, t: Dictionary):
		k = kk
		tr = t
		seen = Engine.get_process_frames()
		visible = true
		var vs := get_viewport_rect().size
		var z := maxf(vs.y / REST.y, vs.x / REST.x * 0.8) * 6.4
		vox.scale = Vector2(z, z * cos(deg_to_rad(DEG)))
		vox.view_tan = tan(deg_to_rad(DEG))
		# the platform settles as it takes off and stops
		vox.position = vs * Vector2(0.5, 0.66)
		vox.modulate = Color(1, 1, 1, ride.shown(k))
		queue_redraw()
		vox.queue_redraw()
		over.queue_redraw()

	func _process(_dt):
		if visible and Engine.get_process_frames() > seen + 1:
			visible = false

	func _draw():
		draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.008, 0.014, 0.024, ride.dark(k)))

	func draw_shaft(v):
		if tr.is_empty() or ride.shown(k) <= 0.0:
			return
		var o: Dictionary = tr.get("opts", {})
		var kit := str(o.get("lift_kit", "yard"))
		var m := "vx_lf_%s_" % kit
		var up := 1.0 if bool(o.get("lift_up", true)) else -1.0
		var y := float(tr.lift_y) * up              # how far you have gone
		var glow: Color = LiftCar.GLOW.get(kit, LiftCar.GLOW.yard)
		var black := Color(0, 0, 0, 1)
		var dim := 0.5 if kit == "white" else 1.0
		v.material.set_shader_parameter("amb_col", Color(0.13, 0.145, 0.19) * (0.75 if kit == "white" else 1.0))
		# the back wall: three shafts wide, storeys rising or falling past you
		var off := fposmod(y, STOREY)
		for side in [-1, 0, 1]:
			for i in range(-6, 7):
				var h := i * STOREY - off
				var x: float = side * WIDE
				v.put(m + "shaft_0", Vector2(x - 32.0, -34.0), 0.0, 1.0, black, h, -900.0 + i)
				v.put(m + "shaft_1", Vector2(x + 32.0, -34.0), 0.0, 1.0, black, h, -900.0 + i)
		# lifts in the shafts either side, on their own errands
		var tm := float(tr.lift_at)
		for side in [-1.0, 1.0]:
			var h2 := fposmod(side * 90.0 - y + tm * 120.0 * side * -up + 260.0, 900.0) - 450.0
			v.put(m + "car", Vector2(side * WIDE, 0.0), 0.0, 1.0, black, h2, h2)
			v.add_light(Vector2(side * WIDE, 0.0), h2 + 26.0, 70.0, glow, 0.4 * dim)
		# your platform, and you on it
		var bob: float = sin(tm * 9.0) * 0.4 * ride.speed(k)
		v.put(m + "car", Vector2.ZERO, 0.0, 1.0, black, bob, 0.0)
		if ride.g != null and ride.g.get("personal") != null:
			ride.g.personal.draw(v, Vector2(0, 3), PI * 0.5, 6.0 + bob, 4.0, "idle")
		else:
			v.put("vx_chr_player_idle", Vector2(0, 3), PI * 0.5, 1.0, black, 6.0 + bob, 4.0)
		v.add_light(Vector2(0, 14), 46.0, 110.0, Color(1.0, 0.93, 0.8), 0.85 * dim)
		v.add_light(Vector2(0, -10), 8.0, 70.0, glow, 0.5 * dim)
		# each storey's lit beam sweeps its light over the wall and over you
		for i in range(-1, 3):
			v.add_light(Vector2(0, -20), i * STOREY - off + 3.0, 64.0, glow, 0.3 * dim)

	## The floor strip: where you came from, where you're going, and you.
	func draw_over():
		var a: float = ride.shown(k)
		if a <= 0.0 or tr.is_empty() or ride.g == null:
			return
		var ui = ride.g.ui
		var vs := get_viewport_rect().size
		var o: Dictionary = tr.get("opts", {})
		var up := bool(o.get("lift_up", true))
		var to := str(tr.get("label", ""))
		var from := str(o.get("lift_from", ""))
		var caps: Font = ui.ui_caps if ui.get("ui_caps") != null else ThemeDB.fallback_font
		var bold: Font = ui.ui_bold
		var w := maxf(300.0, bold.get_string_size(to, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 110.0)
		var r := Rect2(Vector2(vs.x * 0.5 - w - 330.0 * vs.x / REST.x, vs.y * 0.5 - 95.0), Vector2(w, 190.0))
		if r.position.x < 8.0:
			r.position = Vector2((vs.x - w) * 0.5, 24.0)      # a narrow screen: along the top
		over.modulate = Color(1, 1, 1, a)
		over.draw_texture_rect(fall, Rect2(Vector2.ZERO, vs), false)
		over.draw_style_box(glass, r)
		var x := r.position.x + 38.0
		var ends := [r.position.y + 48.0, r.end.y - 48.0]
		var y0: float = ends[1] if up else ends[0]
		var y1: float = ends[0] if up else ends[1]
		var p := smoothstep(0.05, 0.9, k)
		over.draw_line(Vector2(x, y0), Vector2(x, y1), Color(Style.STEEL_LIGHT, 0.6), 2.0)
		over.draw_line(Vector2(x, y0), Vector2(x, lerpf(y0, y1, p)), Style.CYAN, 4.0)
		over.draw_circle(Vector2(x, y0), 6.0, Style.CYAN)
		over.draw_circle(Vector2(x, y1), 9.0, Style.GUN_DEEP)
		over.draw_arc(Vector2(x, y1), 9.0, 0.0, TAU, 28, Style.ACCENT, 2.0, true)
		var c := Vector2(x, lerpf(y0, y1, p))
		over.draw_circle(c, 13.0, Color(Style.CYAN, 0.25))
		var d := -1.0 if up else 1.0
		over.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -5 * d), c + Vector2(8, -5 * d), c + Vector2(0, 7 * d)]), Style.WHITE)
		var tx := x + 30.0
		over.draw_string(caps, Vector2(tx, y1 - 10.0), "GOING UP" if up else "GOING DOWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.CYAN)
		over.draw_string(bold, Vector2(tx, y1 + 14.0), to, HORIZONTAL_ALIGNMENT_LEFT, r.end.x - tx - 14.0, 24, Style.WHITE)
		if from != "":
			over.draw_string(caps, Vector2(tx, y0 + 5.0), from, HORIZONTAL_ALIGNMENT_LEFT, r.end.x - tx - 14.0, 14, Style.DIM)
