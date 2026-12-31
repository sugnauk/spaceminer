extends RefCounted
## Plays the flight into a dock or out of it (dock_fly.gd) for the exchange
## (`g.exchange.run`): it fades in over space or over the hangar, stands in
## front while the scene behind it changes, and fades away again, so a docking
## is one shot from space to your pad with no black in between.
##
##   in     exchange_dock.dock() -> into(); once there() and the scene has
##          loaded, exchange_dock swaps it in behind the picture ("blend")
##   out    exchange_dock.launch_done() -> away(); space comes back behind it
##   board  boarding.gd -> aboard(): alongside a crippled warship, then its
##          own way in
##
## Not with reduced motion, not in tests, not before the planet below is ready:
## shows() is false and the plain fades play.

const DockFly := preload("res://src/stations/dock_fly.gd")
const IN_T := 0.35            # s to fade in
const OFF_T := 0.7            # s to fade out
const BAKE_T := 1.6           # leaving on a phone: the longest wait for the planet's pictures

var store_key := "dock_run"
var g
var host                       # exchange_dock.gd
var fly = null
var way := ""                  # "" | "in" | "out" | "board"
var k := 0.0                   # how much of it covers the screen
var going := false             # fading away
var hidden := false            # space is put away behind it
var wait := 0.0
var then := Callable()

func _init(game, h):
	g = game
	host = h

func store_default() -> Dictionary:
	return {"seen": {}}

func on() -> bool:
	return way != ""

## You are being flown: nobody shoots at you, and the ship is not yours to steer.
func holds() -> bool:
	return way != "" and not going

func able() -> bool:
	return not g.smoke and DisplayServer.get_name() != "headless" and g.planet_view != null \
		and not bool(g.settings.get("motion", false))

func baked() -> bool:
	var r = g.planet_view.hd.material.get_shader_parameter("ready")
	return r != null and float(r) > 0.5

func shows(pt: Dictionary) -> bool:
	return able() and way == "" and not pt.is_empty() and (str(pt.kind) == "base" or pt.has("dir")) and baked()

## About to launch: on a phone the planet's pictures were let go while you were docked.
func warm():
	if able():
		g.planet_view.hd.rest(false)

func into(pt: Dictionary):
	_begin("in", pt, {})

## Alongside a warship, then `go`.
func aboard(o: Dictionary, name: String, go: Callable) -> bool:
	var pt: Dictionary = DockFly.ship_port(g, o) if able() and way == "" and not host.busy() else {}
	if not shows(pt):
		return false
	then = go
	_begin("board", pt, {"name": name, "spot": "AIRLOCK"})
	return true

func away():
	way = "out"
	wait = 0.0
	warm()

func _begin(what: String, pt: Dictionary, o: Dictionary):
	way = what
	k = 0.0
	going = false
	var key := str(pt.get("mother", pt.get("lair", pt.kind)))
	var seen: Dictionary = g.stores.section(self).seen
	o.seen = seen.has(key)
	seen[key] = true
	o.out = what == "out"
	fly = DockFly.new()
	fly.modulate.a = 0.0
	host.add_child(fly)
	host.move_child(fly, host.veil.get_index())      # over the scene, under the veil
	fly.setup(g, pt, o)

## Your ship hangs over its bay (or is clear of the dock).
func there() -> bool:
	return fly != null and fly.done

func fade_off():
	going = true

func _hide_space(off: bool):
	if hidden == off:
		return
	hidden = off
	g.scenes._space_visible(not off)

func step(dt: float):
	if way == "":
		return
	if going:
		k = maxf(0.0, k - dt / OFF_T)
		if k <= 0.0:
			_end()
			return
	elif fly != null:
		k = minf(1.0, k + dt / IN_T)
	if fly != null:
		fly.modulate.a = smoothstep(0.0, 1.0, k)
	if going:
		return
	match way:
		"in":
			if k >= 1.0:
				_hide_space(true)
		"board":
			if k >= 1.0 and then.is_valid():
				_hide_space(true)
			if there():
				if then.is_valid():
					var go := then
					then = Callable()
					_hide_space(false)            # the way in hides it itself
					if not go.call():
						fade_off()
				elif g.scenes.in_mode() or not g.scenes.busy():
					_end()
		"out":
			_step_out(dt)

func _step_out(dt: float):
	if fly == null:
		wait += dt
		var pt: Dictionary = host.port_leaving()
		if baked() and not pt.is_empty():
			_begin("out", pt, {})
		elif wait > BAKE_T or pt.is_empty():
			way = ""
			host._begin("", {}, "fade")
		return
	if k >= 1.0 and not hidden:
		host._unmount()                       # you are outside now: the hangar goes, space runs on
		_hide_space(true)
	if there() and hidden:
		_hide_space(false)
		g.S.player = fly.flat_at(1.0)
		g.S.facing = fly.last_way().angle()
		g.S.velocity = fly.last_way() * 120.0
		if g.get("camera") != null:
			g.camera.position = g.S.player
		fade_off()

## The scene is in, or space is back: the last of the picture goes.
func _end():
	if fly != null:
		fly.queue_free()
		fly = null
	if hidden:
		# a scene hides space itself; only the sky and the planet come back
		hidden = false
		if host.node != null:
			if g.bg:
				g.bg.get_parent().visible = true
			g.planet_view.visible = true
		else:
			g.scenes._space_visible(true)
	way = ""
	k = 0.0
	going = false
