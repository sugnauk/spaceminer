extends RefCounted
## Walking aboard your ship on a planet pad. Walk up the ramp and the ship's
## walkable deck (the hangar scene in its `ground` mode, stations/hangar.gd)
## stands over the site, which is held still and drawn round it in step with
## the deck's camera. Walk back down the ramp to step out, or take the pilot
## seat and hold launch to take off. The ramp's own E still stows ore or
## takes off without going in (surface.gd use_ship).

const HANGAR := "res://src/stations/hangar.tscn"
const Dropships := preload("res://src/planets/dropships.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const Air := preload("res://src/art/air.gd")
const WAY_W := 30.0      # half the width of the ramp's foot you walk into
const FOE_R := 420.0     # nobody goes in with an enemy this near the ramp

## Whether your ship can be walked into here and now.
static func can(s) -> bool:
	if s.inside != null or s.ship_len <= 0.0 or s.by_shuttle() or s.pfly != null:
		return false
	if s.dead or s.leaving or s.modal != null or s.driving() or not s.ride.is_empty():
		return false
	if not ShipLayout.has_interior(str(s.g.db.hull(int(s.g.S.hull_id)).key)) or Dropships.hot(s):
		return false
	return not s.enemies.any(func(e): return not e.dead and (e.p as Vector2).distance_to(s.ramp_p) < FOE_R)

## Walking north into the ramp's foot takes you up it. A long ship's ramp can
## end among a city's rails, posts and ledges, so walking into one of those
## right by the ramp takes you aboard too.
static func step_in(s):
	var p: Vector2 = s.player.p
	if p.y >= s.ramp_p.y + 24.0 or p.y < s.ship_solid.position.y or absf(p.x - s.ship_pad.c.x) > WAY_W:
		return
	if s.g.controls.move_vector().y >= -0.5:
		return
	var on := p + Vector2(0, -6)
	if p.y >= s.ramp_p.y - 14.0 and not s.blocked(on, 7.0) and s.step_ok(p, on, 7.0):
		return
	if can(s):
		board(s)

static func board(s):
	if s.g.sites.pack_units() > 0 and s.g.sites.hold_room() > 0:
		var n: int = s.g.sites.stow()
		s.g.notify("Stowed %d units in the hold" % n, Color("#8fe07a"))
	var room = load(HANGAR).instantiate()
	s.inside = room
	s.add_child(room)
	s.g.scenes.board(room)       # touch, pad and dropped things follow the room you are in
	room.setup(s.g, {"aboard": true, "ground": s, "label": "ABOARD"})
	Air.mount(s.g, room)
	s.hud.visible = false
	if s.talk != null:
		s.talk.visible = false
	s.near = null
	s.prompt = ""
	# the camera goes on from where it was, and closes in
	room.zoom_now = s.world.scale.x
	follow(s, 0.0)
	s.g.audio.play("tick", Vector2.ZERO)

## The site round the ship, in step with the deck's camera.
static func follow(s, _dt: float):
	var room = s.inside
	if room == null or room.ship == null or room.cut == null:
		return
	var sc: Vector2 = room.world.scale
	var vt := tan(deg_to_rad(room.view_deg))
	var vs: Vector2 = s.get_viewport_rect().size
	var c0: Vector2 = s.ship_pad.c
	var d: Vector2 = c0 - room.hull_p()
	var dz: float = s.ground_lift(c0) + 3.0 - room.cut.lift
	s.world.scale = sc
	s.world.position = (room.world.position + (Vector2(0, dz * vt) - d) * sc).round()
	s.view_rect = Rect2(-s.world.position / sc, vs / sc)
	s.sky.size = vs
	s.sky.material.set_shader_parameter("horizon", s.world.position.y + (s.ridge_y + 95.0) * sc.y)
	s.vox.view_tan = vt
	s.terrain.update(s.view_rect, sc, vt)
	s.vox.queue_redraw()
	s.shade.queue_redraw()
	s.fx_node.queue_redraw()

## Down the ramp again, onto the pad.
static func leave_ship(s):
	var room = s.inside
	if room == null:
		return
	s.inside = null
	s.g.scenes.unboard()
	s.remove_child(room)
	room.queue_free()
	s.hud.visible = true
	if s.talk != null:
		s.talk.visible = true
	s.player.p = s.ramp_p + Vector2(0, 8)
	s.player.face = PI * 0.5
	s.cam = s.player.p
	s.view_deg = room.view_deg
	s._process(0.0)

## From the pilot seat.
static func take_off(s):
	leave_ship(s)
	s.use_ship()
