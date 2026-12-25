extends CanvasLayer
## Animated start-up screen. One of the pictures in assets/brand/web is shown,
## a different one each start, with its glowing spots pulsing and specks drifting
## by, over real progress while the loader warms shaders and streams the first
## planet's art. On the web the page picks the picture and shows it while the
## game downloads; this screen carries on with the same one. The world stays
## hidden until nothing is left to load, is drawn once underneath, then the
## screen fades out, so the first frames of play are already smooth.

const SCREENS := "res://assets/brand/splash.json"   # written by tools/brand.py
const PICTURE := "res://assets/brand/web/splash-%s.jpg"
const SEEN := "user://splash.txt"         # the last screen shown
const REF := Vector2(1920, 1080)          # splash picture coordinates
const BLOCKS := 40                        # voxels along the progress bar
const MAX_WAIT := 12.0                    # never hold the player longer than this (x2.5 in the browser)
const TIPS := ["Charging the weapons", "Compiling shaders", "Charting the galaxy", "Plotting jump routes"]

var screens: Dictionary
var pick := ""                # which screen is up
var def: Dictionary
var g
var t := 0.0
var fade := 0.0               # 0 while loading, then rises to 1
var total := 1
var hold := -1.0              # screenshots: stay up at this much progress
var shown_world := 0          # frames drawn with the world visible underneath
var view: Control
var tex: Texture2D
var motes: Array = []
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	layer = 120
	name = "LoadingScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	screens = JSON.parse_string(FileAccess.get_file_as_string(SCREENS))
	show_screen(_choose())
	view = Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP     # swallow clicks while loading
	view.draw.connect(_draw_view)
	add_child(view)

## The page's own pick on the web, otherwise any but the last one shown.
func _choose() -> String:
	if OS.has_feature("web"):
		var web := str(JavaScriptBridge.eval("window.bbSplash || ''", true))
		if screens.has(web):
			return web
	var names: Array = screens.keys()
	var last := FileAccess.get_file_as_string(SEEN) if FileAccess.file_exists(SEEN) else ""
	names.erase(last)
	var n: String = names[rng.randi() % names.size()]
	var f := FileAccess.open(SEEN, FileAccess.WRITE)
	if f:
		f.store_string(n)
	return n

func show_screen(n: String):
	pick = n
	def = screens[n]
	tex = load(PICTURE % n)
	motes.clear()
	for i in range(46):
		motes.append({"p": Vector2(rng.randf() * REF.x, rng.randf() * REF.y), "z": rng.randf_range(0.35, 1.0), "ph": rng.randf() * TAU})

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
		# (not once you are in a room: space would show through behind it)
		if not g.visible and not g.exchange.inside() and not g.scenes.in_mode():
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
	var drift := Vector2(float(def.drift[0]), float(def.drift[1]))
	for m in motes:
		m.p = (m.p + drift * float(m.z) * dt + Vector2(sin(t * 1.3 + float(m.ph)) * 6.0 * dt, 0)).posmodv(REF)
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

## Where the picture and the bar go in a window of this size. The web page
## (web/shell.html) lays them out the same way. The picture fills the window from
## the top down, so the title always shows, and the bar keeps its distance from
## the window's foot. A picture with "sides" always shows its whole height.
func layout(size: Vector2) -> Dictionary:
	var sc := size.y / REF.y if def.get("sides", false) else maxf(size.x / REF.x, size.y / REF.y)
	var centred: bool = float(def.bar[0]) * 2.0 + float(def.bar[2]) == REF.x
	var off := Vector2((size.x - REF.x * sc) * 0.5 if centred else 0.0, 0.0)
	var x := maxf(off.x + float(def.bar[0]) * sc, 24.0 * sc)
	var w := minf(float(def.bar[2]) * sc, size.x - 2.0 * x)
	return {"sc": sc, "off": off, "bar": Rect2(x, size.y - (REF.y - float(def.bar[1])) * sc, w, 18.0 * sc)}

func _draw_view():
	var size := view.size
	var a := 1.0 - fade
	var fit := layout(size)
	var sc: float = fit.sc
	var off: Vector2 = fit.off
	var to := func(p: Vector2) -> Vector2: return off + p * sc
	# the engine's own boot picture is dark, so the desktop fades in from it
	var up := 1.0 if hold >= 0.0 or OS.has_feature("web") else clampf(t / 0.35, 0.0, 1.0)
	view.draw_rect(Rect2(Vector2.ZERO, size), Color(0.027, 0.043, 0.082, a))
	view.draw_texture_rect(tex, Rect2(off, REF * sc), false, Color(up, up, up, a))
	if off.x > 0.0:
		for x in [off.x - REF.x * sc, off.x + REF.x * sc]:
			view.draw_texture_rect(tex, Rect2(Vector2(x, off.y), Vector2(-REF.x, REF.y) * sc), false, Color(up, up, up, a))
	# whatever burns in the picture flickers
	var pulse := 0.6 + 0.25 * sin(t * 3.1) + 0.15 * sin(t * 11.0) * sin(t * 4.7)
	var gc := Color(str(def.glow_col))
	for p in def.glow:
		var c: Vector2 = to.call(Vector2(float(p[0]), float(p[1])))
		for i in range(6):
			view.draw_circle(c, float(def.glow_r) * sc * (1.0 - i * 0.16) * (0.85 + 0.2 * pulse), Color(gc, 0.045 * pulse * a * up))
	var mc := Color(str(def.motes))
	for m in motes:
		var px := roundf(5.0 * float(m.z)) * sc
		view.draw_rect(Rect2(to.call(m.p), Vector2(px, px)), Color(mc, (0.25 + 0.35 * sin(t * 2.0 + float(m.ph))) * float(m.z) * a * up))
	# progress: a row of voxel blocks that light up in the picture's colour, the
	# newest still glowing. The web page draws the same row while it downloads.
	var bar: Rect2 = fit.bar
	view.draw_rect(bar.grow(4.0 * sc), Color(0.03, 0.043, 0.07, 0.9 * a * up))
	var step := bar.size.x / BLOCKS
	var full := progress() * BLOCKS
	for i in range(BLOCKS):
		var k := clampf(full - i, 0.0, 1.0)
		var hot := clampf(1.0 - (full - i - 1.0) / 4.0, 0.0, 1.0) * (0.75 + 0.25 * sin(t * 6.0)) * k
		var c := Color(str(def.dark)).lerp(Color(str(def.col)), k).lerp(Color.WHITE, hot * 0.45)
		_block(Rect2(bar.position + Vector2(i * step, 0), Vector2(step - 4.5 * sc, bar.size.y)), c, 3.0 * sc, a * up, 0.15 + 0.35 * k)
	if g.ui and g.ui.get("ui_bold"):
		var tip: String = TIPS[int(t / 1.4) % TIPS.size()] if g.loader and g.loader.busy() else "Ready"
		var dots := ".".repeat(1 + int(t * 3.0) % 3)
		var at := bar.position + Vector2(0, -16 * sc)
		var line := tip.to_upper() + (dots if tip != "Ready" else "")
		var fs := maxi(10, int(26 * sc))
		view.draw_string(g.ui.ui_bold, at + Vector2(1, 2), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6 * a * up))
		view.draw_string(g.ui.ui_bold, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 0.96, 1.0, a * up))

## One voxel of the progress bar: a lit top edge and a dark foot.
func _block(r: Rect2, c: Color, e: float, a: float, lit: float):
	view.draw_rect(r, Color(c, a))
	view.draw_rect(Rect2(r.position + Vector2(0, r.size.y - e), Vector2(r.size.x, e)), Color(c.darkened(0.5), a))
	view.draw_rect(Rect2(r.position, Vector2(r.size.x, e)), Color(c.lightened(lit), a))
