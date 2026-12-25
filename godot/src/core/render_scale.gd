extends Node
## Web render resolution. On high-DPI screens the browser canvas holds two or
## three times the pixels of the page, and every one runs the voxel shaders.
## The web shell (web/shell.html) caps devicePixelRatio through
## window.bbRender; this node picks the cap:
##   full  - native resolution
##   fast  - one canvas pixel per page pixel (the browser scales it up)
##   auto  - starts at native and steps down (1.5x, then 1x) while frames
##           run long in play, so slow machines settle near 60fps by
##           themselves; it never steps back up during a session
## On a phone the shell itself stops at 2 pixels per page pixel (1.5, then 1,
## after the browser took the graphics away), unless the setting is full.
## Desktop builds ignore all of this.

const SLOW_MS := 19.0        # average frame above this (about 52fps) is slow
const WINDOW := 2.0          # seconds of play averaged per check
const SETTLE := 3.0          # seconds to wait after a change or a hitch

var g
var web := OS.has_feature("web")
var acc := 0.0
var n := 0
var wait := SETTLE
var steps := 0               # auto: how many times it has stepped down

func _init(game):
	g = game
	name = "RenderScale"

func _ready():
	apply()

func bridge() -> JavaScriptObject:
	if not web:
		return null
	return JavaScriptBridge.get_interface("bbRender")

func mode() -> String:
	return str(g.settings.get("render", "auto"))

## Current canvas pixels per page pixel (1.0 on desktop).
func ratio() -> float:
	var b = bridge()
	return float(b.ratio()) if b else 1.0

func native() -> float:
	var b = bridge()
	return float(b.native()) if b else 1.0

func set_cap(c: float):
	var b = bridge()
	if b:
		b.cap(c, mode())

## Applies the setting (called at start and from Settings).
func apply():
	steps = 0
	wait = SETTLE
	acc = 0.0
	n = 0
	match mode():
		"fast":
			set_cap(1.0)
		_:
			set_cap(0.0)   # no cap

func _process(dt: float):
	if not web or mode() != "auto" or ratio() <= 1.01:
		return
	# only judge real play: not loading, menus, mode scenes or jumps
	var playing: bool = not is_instance_valid(g.loading) and not g.paused and not (g.ui and (g.ui.blocking() or (g.ui.front and g.ui.front.title_active()))) \
		and g.scenes and not g.scenes.in_mode() and not g.scenes.busy()
	if not playing or dt > 0.25:
		wait = SETTLE
		acc = 0.0
		n = 0
		return
	if wait > 0.0:
		wait -= dt
		return
	acc += dt
	n += 1
	if acc < WINDOW:
		return
	var avg := acc / n * 1000.0
	acc = 0.0
	n = 0
	if avg > SLOW_MS:
		var cur := ratio()
		var next := 1.5 if cur > 1.6 else 1.0
		set_cap(next)
		steps += 1
		wait = SETTLE
		print("render scale: %.0f ms frames, %.2fx -> %.2fx" % [avg, cur, next])
