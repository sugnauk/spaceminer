extends Control
## The telescope on your base's observation deck (home_base.gd build_obs()):
## a round piece of the real sky (background.gd look_out()), and one after the
## other the worlds that share your star, then the star itself. Left and right
## swing it to the next, up and down go nearer or back. It only shows: nothing
## to find, nothing kept.
##
## A world is a point of light until the telescope rests on it, and comes into
## focus as its globe is baked (planet_hd.gd, one at a time, small).

signal closed

const PlanetHD := preload("res://src/galaxy/planet_hd.gd")
const Look := preload("res://src/broadside/look.gd")
const Notch := preload("res://src/broadside/notch.gd")
const LENS := """shader_type canvas_item;
uniform vec2 px = vec2(100.0);
uniform vec2 mid = vec2(50.0);
uniform float r = 40.0;
void fragment() {
	vec2 d = UV * px - mid;
	float q = length(d) / r;
	float rim = smoothstep(1.0, 1.004, q) * (1.0 - smoothstep(1.035, 1.04, q));
	COLOR = vec4(mix(vec3(0.012, 0.014, 0.022), vec3(0.30, 0.25, 0.17) * (0.75 - 0.5 * d.y / r), rim), max(smoothstep(0.55, 1.0, q) * 0.55, smoothstep(0.995, 1.0, q)));
}"""
const FACE := 256                # atlas texels per cube face, as in the codex
const BODY := 0.88               # planet radius / quad half-size
const SKY := 5.0                 # how wide the whole sky is, in radii of the lens
const STAR := Vector2(0.2, 0.26) # where look_out() has the star
const KIND := {"temperate": "Green world", "ocean": "Ocean world", "volcanic": "Volcanic world", "frozen": "Frozen world", "gas": "Gas giant", "toxic": "Toxic world",
	"crystalline": "Crystal world", "metallic": "Metal world", "anomalous": "Strange world", "desert": "Desert world", "rogue": "Dark world", "magnetic": "Magnetic world"}

var g
var list: Array = []             # {name, sub, at (0..1 of the sky), pi (-1: the star)}
var i := 0
var at := Vector2(0.5, 0.5)      # what the middle of the lens looks at
var near := 0.0                  # 0 wide, 1 close
var closer := false
var focus := 0.0                 # 0..1 how sharp the world is
var t := 0.0
var hd
var sky: Control
var globe: ColorRect
var lens: ColorRect
var bar: HBoxContainer
var title: Label
var sub: Label
var out: Button
var seen := Vector2.ZERO
var mid := Vector2.ZERO
var r := 100.0
var drag := {}                   # finger -> where it went down

func _init(game):
	g = game
	list = sights(g)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Look.skin(g)
	add_to_group("pad_surface")
	add_to_group("full_panel")
	sky = Control.new()
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.draw.connect(_draw_sky)
	add_child(sky)
	hd = PlanetHD.new(FACE)
	add_child(hd)
	globe = ColorRect.new()
	globe.material = hd.material
	globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(globe)
	for q in [["body", BODY], ["tilt", 0.489], ["face_k", 1.0], ["ring_in", 50.0], ["ring_out", 51.0], ["fade", 0.0]]:
		hd.material.set_shader_parameter(q[0], q[1])
	lens = ColorRect.new()
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = LENS                   # before the material has it, or it stays empty
	lens.material = ShaderMaterial.new()
	lens.material.shader = sh
	add_child(lens)
	bar = HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = 190.0
	words.add_theme_constant_override("separation", 0)
	title = Look.caps(g, "", Color.WHITE, 16)
	sub = g.ui.lbl("", 8, g.ui.C_DIM)
	for l in [title, sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(l)
	bar.add_child(_button("<", func(): turn(-1)))
	bar.add_child(words)
	bar.add_child(_button(">", func(): turn(1)))
	bar.add_child(_button("Closer", func(): closer = not closer))
	add_child(bar)
	out = Look.leave(g, close)
	add_child(out)
	at = list[0].at
	_show()

func _button(text: String, cb: Callable) -> Button:
	var b: Button = g.ui.btn(text, cb)
	b.custom_minimum_size = Vector2(44, 44) if g.touch else Vector2(34, 34)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

## What there is to look at from your base: the other worlds of its star, in
## their order from it, and the star.
static func sights(game) -> Array:
	var l: Array = []
	var home: int = game.base.base_wi()
	var si: int = game.db.system_of(home)
	var s: Dictionary = game.db.systems[si]
	for k in range(int(s.count)):
		var pi := int(s.first) + k
		if pi != home:
			var p: Dictionary = game.db.planets[pi]
			var n := l.size()
			l.append({"name": str(p.name), "sub": KIND.get(str(p.type), "World"), "pi": pi,
				"at": Vector2(0.4 + 0.19 * (n / 2 % 3), (0.34 if n % 2 == 0 else 0.68) + 0.05 * sin(pi * 2.3) + 0.04 * (n / 6))})
	l.append({"name": str(s.name), "sub": "Your star", "pi": -1, "at": STAR})
	return l

func _ready():
	Notch.ask(true)
	_place()

func _exit_tree():
	Notch.ask(false)

func _place():
	seen = get_viewport_rect().size
	var inset := Notch.inset(seen)
	bar.size = bar.get_combined_minimum_size()
	var foot := bar.size.y + 14.0 + inset.z
	r = minf((seen.y - foot) * 0.5 - 12.0, seen.x * 0.42)
	mid = Vector2(seen.x * 0.5, (seen.y - foot) * 0.5 + 4.0)
	for c in [sky, lens]:
		c.size = seen
	for q in [["px", seen], ["mid", mid], ["r", r]]:
		lens.material.set_shader_parameter(q[0], q[1])
	bar.position = Vector2((seen.x - bar.size.x) * 0.5, seen.y - foot + 4.0)
	Look.corner(out, seen, inset)

func turn(d: int):
	i = posmod(i + d, list.size())
	g.audio.play("tick", Vector2.ZERO)
	_show()

func _show():
	focus = 0.0
	title.text = str(list[i].name).to_upper()
	sub.text = str(list[i].sub)
	if int(list[i].pi) >= 0:
		hd.show_planet(PlanetHD.describe(g.db.planets[int(list[i].pi)]))
		hd.material.set_shader_parameter("lights", clampf((g.rocks.development(int(list[i].pi)) - 0.05) * 1.25, 0.0, 1.0))
	_blend()

func _process(dt: float):
	if get_viewport_rect().size != seen:
		_place()
	t += dt
	var to: Vector2 = list[i].at
	at = at.lerp(to, 1.0 - exp(-dt * 3.2))
	near = move_toward(near, 1.0 if closer else 0.0, dt * 1.6)
	var up = hd.material.get_shader_parameter("ready")
	var there: bool = at.distance_to(to) < 0.02 and up != null and float(up) > 0.5
	focus = move_toward(focus, 1.0 if there else 0.0, dt * 1.1)
	_blend()
	sky.queue_redraw()

## Where a point of the sky is on the screen; the hand is never quite still.
func _spot(q: Vector2) -> Vector2:
	return mid + (q - at) * SKY * r * lerpf(1.0, 1.25, near) + Vector2(sin(t * 0.7), cos(t * 0.53)) * r * 0.006

func _blend():
	var pi := int(list[i].pi)
	globe.visible = pi >= 0 and focus > 0.0
	if not globe.visible:
		return
	var k := smoothstep(0.0, 1.0, focus)
	var size_: float = lerpf(0.34, 0.5, clampf((float(g.db.planets[pi].radius) - 900.0) / 2200.0, 0.0, 1.0)) * lerpf(1.0, 1.7, smoothstep(0.0, 1.0, near))
	var half := r * size_ * lerpf(1.06, 1.0, k) / BODY
	globe.size = Vector2(half, half) * 2.0
	globe.position = _spot(list[i].at) - Vector2(half, half)
	hd.material.set_shader_parameter("fade", k)

func _draw_sky():
	var w := SKY * r * lerpf(1.0, 1.25, near)
	sky.draw_rect(Rect2(Vector2.ZERO, seen), Color(0.012, 0.018, 0.045))
	g.bg.look_out(sky, Rect2(_spot(Vector2.ZERO), Vector2(w, w)), Vector2(t * 0.4, 0.0), get_process_delta_time())
	for k in range(list.size()):
		var pi := int(list[k].pi)
		if pi < 0:
			continue
		var c := Color(str(g.db.planets[pi].color)).lightened(0.45)
		var on := 1.0 - (focus if k == i else 0.0)
		var p := _spot(list[k].at)
		var s := r * 0.09
		sky.draw_texture_rect(g.bg.star_tex, Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), false, Color(c, on))
	# now and then a ship's lights crossing
	var u := fposmod(t * 0.045, 1.0) / 0.35
	if u < 1.0:
		var p := mid + Vector2(lerpf(-1.1, 1.1, u), 0.42 - 0.2 * u) * r
		sky.draw_line(p, p - Vector2(r * 0.07, -r * 0.006), Color(1.0, 0.8, 0.5, 0.35), 1.5)
		sky.draw_circle(p, 2.0, Color(1.0, 0.85, 0.6))

## A swipe turns it too.
func _input(e: InputEvent):
	if e is InputEventScreenTouch:
		if e.pressed:
			drag[e.index] = e.position
		elif drag.has(e.index):
			var d: Vector2 = e.position - drag[e.index]
			drag.erase(e.index)
			if absf(d.x) > 60.0 and absf(d.x) > absf(d.y) * 1.5:
				turn(-1 if d.x > 0.0 else 1)

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		close()
	elif g.controls.hit(e, "move_left"):
		turn(-1)
	elif g.controls.hit(e, "move_right"):
		turn(1)
	elif g.controls.hit(e, "move_up"):
		closer = true
	elif g.controls.hit(e, "move_down"):
		closer = false
	else:
		return
	get_viewport().set_input_as_handled()

func close():
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()
