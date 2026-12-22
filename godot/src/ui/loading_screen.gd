extends CanvasLayer
## Animated start-up screen. It picks up where the engine's static boot splash
## leaves off (same picture), brings it to life (the Vharr capital's beam
## pulses, sparks fly off the Concord hull it hits, the star glints) and shows real progress while the loader
## warms shaders and streams the first planet's art. The world stays hidden
## until nothing is left to load, is drawn once underneath, then the screen
## fades out, so the first frames of play are already smooth.

const SPLASH := "res://assets/brand/splash.png"
const REF := Vector2(1920, 1080)          # splash picture coordinates
const POINTS := "res://assets/brand/splash.json"   # written by tools/brand.py
var EMITTER := Vector2(1237, 408)         # where the beam leaves the Vharr capital
var IMPACT := Vector2(525, 569)           # where it hits the Concord capital
var STAR := Vector2(1331, 128)            # the glint after the logo
const BLOCKS := 64                        # voxels along the progress bar
const MAX_WAIT := 12.0                    # never hold the player longer than this (x2.5 in the browser)
const TIPS := ["Charging the weapons", "Compiling shaders", "Charting the galaxy", "Plotting jump routes"]

var g
var t := 0.0
var fade := 0.0               # 0 while loading, then rises to 1
var total := 1
var hold := -1.0              # screenshots: stay up at this much progress
var shown_world := 0          # frames drawn with the world visible underneath
var view: Control
var tex: Texture2D
var sparks: Array = []
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	layer = 120
	name = "LoadingScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	tex = load(SPLASH)
	_load_points()
	view = Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP     # swallow clicks while loading
	view.draw.connect(_draw_view)
	add_child(view)
	rng.seed = 5

## The splash's animated spots move whenever the art is re-rendered, so read
## them from the file the brand tool writes next to the picture.
func _load_points():
	if not FileAccess.file_exists(POINTS):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(POINTS))
	if typeof(d) != TYPE_DICTIONARY:
		return
	for k in ["emitter", "impact", "star"]:
		var v = d.get(k)
		if v is Array and v.size() == 2:
			var p := Vector2(float(v[0]), float(v[1]))
			match k:
				"emitter": EMITTER = p
				"impact": IMPACT = p
				"star": STAR = p

func _ready():
	g.visible = false
	if g.loader:
		g.loader.boost += 1
		total = maxi(1, g.loader.pending())

func done() -> bool:
	return fade >= 1.0

func _process(dt: float):
	t += dt
	if hold >= 0.0:
		_animate(dt)
		return
	var ld = g.loader
	var loading: bool = ld != null and ld.busy() and t < MAX_WAIT * (2.5 if OS.has_feature("web") else 1.0)
	if ld:
		total = maxi(total, ld.pending())
	if not loading and fade == 0.0:
		# draw the world underneath for a couple of frames: anything still not
		# loaded loads now, behind the screen, not in the first frames of play
		if not g.visible:
			g.visible = true
		shown_world += 1
		if shown_world < 3 or t < 0.6:
			_animate(dt)
			return
	if not loading:
		fade = minf(1.0, fade + dt / 0.45)
		if fade >= 1.0:
			if ld:
				ld.boost = maxi(0, ld.boost - 1)
			if g.perf:
				g.perf.note("loading screen done")
			queue_free()
			return
	_animate(dt)

func _animate(dt: float):
	# ore sparks thrown off the impact
	if fade < 1.0 and rng.randf() < 0.7:
		var a := rng.randf_range(PI * 0.55, PI * 1.45)
		sparks.append({"p": IMPACT, "v": Vector2.from_angle(a) * rng.randf_range(80, 260), "life": rng.randf_range(0.4, 0.9),
			"c": Color("#ff5a4a") if rng.randf() < 0.6 else Color("#ffd0a0")})
	for s in sparks:
		s.life = float(s.life) - dt
		s.p = s.p + s.v * dt
		s.v = s.v * 0.97 + Vector2(0, 40) * dt
	sparks = sparks.filter(func(s): return float(s.life) > 0.0)
	view.queue_redraw()

func progress() -> float:
	if hold >= 0.0:
		return hold
	var ld = g.loader
	if ld == null:
		return 1.0
	var p := clampf(1.0 - float(ld.pending()) / float(total), 0.0, 1.0) * 0.9 + (0.1 if g.visible else 0.0)
	# in the browser the page's download bar fills the first 75% in the same place
	return 0.75 + 0.25 * p if OS.has_feature("web") else p

func _draw_view():
	var size := view.size
	var a := 1.0 - fade
	# cover-fit the splash so it matches the boot splash exactly
	var sc := maxf(size.x / REF.x, size.y / REF.y)
	var off := (size - REF * sc) * 0.5
	var to := func(p: Vector2) -> Vector2: return off + p * sc
	view.draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.055, 0.086, a))
	if tex:
		view.draw_texture_rect(tex, Rect2(off, REF * sc), false, Color(1, 1, 1, a))
	# the beam pulses
	var pulse := 0.6 + 0.4 * sin(t * 18.0) * sin(t * 7.3)
	view.draw_line(to.call(EMITTER), to.call(IMPACT), Color(1.0, 0.25, 0.28, 0.55 * pulse * a), maxf(2.0, 7.0 * sc))
	view.draw_line(to.call(EMITTER), to.call(IMPACT), Color(1.0, 0.85, 0.85, 0.8 * pulse * a), maxf(1.0, 2.5 * sc))
	var glow: Vector2 = to.call(IMPACT)
	view.draw_circle(glow, 38.0 * sc * (0.8 + 0.3 * pulse), Color(1.0, 0.45, 0.2, 0.14 * a))
	view.draw_circle(glow, 16.0 * sc * (0.8 + 0.4 * pulse), Color(1.0, 0.85, 0.6, 0.22 * a))
	for s in sparks:
		var k := clampf(float(s.life) / 0.9, 0.0, 1.0)
		var p: Vector2 = to.call(s.p)
		view.draw_rect(Rect2(p - Vector2(2, 2) * sc * 2.0, Vector2(4, 4) * sc * 2.0), Color(s.c, k * a))
	# the star glints
	var tw := pow(0.5 + 0.5 * sin(t * 2.6), 6.0)
	var sp: Vector2 = to.call(STAR)
	var arm := (30.0 + 50.0 * tw) * sc
	view.draw_line(sp - Vector2(arm, 0), sp + Vector2(arm, 0), Color(1, 1, 1, 0.7 * tw * a), maxf(1.0, 3.0 * sc))
	view.draw_line(sp - Vector2(0, arm), sp + Vector2(0, arm), Color(1, 1, 1, 0.7 * tw * a), maxf(1.0, 3.0 * sc))
	# progress: a trough along the bottom rule of the splash that fills with
	# voxel blocks, each lit from the top left; the newest one still glows
	var bar := Rect2(to.call(Vector2(76, 1000)), Vector2(1768, 26) * sc)
	view.draw_rect(bar.grow(3.0 * sc), Color(0.16, 0.19, 0.24, 0.95 * a))
	view.draw_rect(bar, Color(0.03, 0.045, 0.07, 0.95 * a))
	view.draw_rect(Rect2(bar.position, Vector2(bar.size.x, 4.0 * sc)), Color(0, 0, 0, 0.55 * a))
	var step := bar.size.x / BLOCKS
	var full := progress() * BLOCKS
	for i in range(BLOCKS):
		var k := clampf(full - i, 0.0, 1.0)
		if k <= 0.0:
			break
		var hot := clampf(1.0 - (full - i - 1.0) / 5.0, 0.0, 1.0) * (0.75 + 0.25 * sin(t * 6.0))
		var c := Color("#ff8c1f") if i % 8 < 6 else Color("#c9620f")
		c = c.lerp(Color("#ffe2a8"), hot * 0.6)
		_block(Rect2(bar.position + Vector2(i * step + 1.5 * sc, 3.0 * sc), Vector2(step - 3.0 * sc, bar.size.y - 6.0 * sc)), c, 4.0 * sc, k * a)
	if g.ui and g.ui.get("ui_bold"):
		var tip: String = TIPS[int(t / 1.4) % TIPS.size()] if g.loader and g.loader.busy() else "Ready"
		var dots := ".".repeat(1 + int(t * 3.0) % 3)
		view.draw_string(g.ui.ui_bold, bar.position + Vector2(0, -10 * sc - 6), tip.to_upper() + (dots if tip != "Ready" else ""),
			HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(26 * sc)), Color(0.75, 0.82, 0.9, 0.9 * a))

## One voxel of the progress bar: a lit top and left edge, a dark right and foot.
func _block(r: Rect2, c: Color, e: float, a: float):
	view.draw_rect(r, Color(c, a))
	view.draw_rect(Rect2(r.position + Vector2(0, r.size.y - e), Vector2(r.size.x, e)), Color(c.darkened(0.5), a))
	view.draw_rect(Rect2(r.position + Vector2(r.size.x - e, 0), Vector2(e, r.size.y)), Color(c.darkened(0.35), a))
	view.draw_rect(Rect2(r.position, Vector2(e, r.size.y - e)), Color(c.lightened(0.2), a))
	view.draw_rect(Rect2(r.position, Vector2(r.size.x - e, e)), Color(c.lightened(0.5), a))
