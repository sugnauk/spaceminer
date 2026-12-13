extends "res://src/racing/race_view.gd"
## Drone racing in real 3D. Same race, rules, HUD and input as the classic
## view (race_view.gd, which this extends), but the course is a real 3D scene:
## the racing drones and asteroids are voxel meshes baked from the game's own
## voxel models (tools/race_meshes.gd), lit by the system's sun, with a lit
## planet and ring in the distance. It renders into a low-resolution viewport
## scaled up with nearest filtering, so it keeps the chunky pixel look and
## stays light enough for the web build.
##
## Everything here is preloaded by this script, so the scene layer's
## background load pulls it in behind the uplink static, and it is all freed
## with this node on exit.

## Mesh files, loaded per race (not preloaded, so nothing outlives the race:
## a preload would stay cached with the script). race_entry.gd starts them
## loading on a background thread when the uplink begins.
const MESH_FILES := {
	"vx_race_drone": "res://assets/race3d/race_drone.mesh",
	"vx_race_rust": "res://assets/race3d/race_rust.mesh",
	"vx_race_vharr": "res://assets/race3d/race_vharr.mesh",
	"vx_race_concord": "res://assets/race3d/race_concord.mesh",
}
const ROCK_FILES := ["res://assets/race3d/rock_00.mesh", "res://assets/race3d/rock_01.mesh", "res://assets/race3d/rock_02.mesh",
	"res://assets/race3d/rock_03.mesh", "res://assets/race3d/rock_04.mesh", "res://assets/race3d/rock_05.mesh"]
const ROCK_R := 54.7           # world radius of a baked rock mesh at scale 1
const PIXEL := 2               # render at 1/PIXEL resolution, upscaled with nearest filtering
const SUN_DIR := Vector3(-0.55, 0.45, 0.7)   # toward the sun

var MESHES := {}
var ROCKS: Array = []
var container: SubViewportContainer
var vp: SubViewport
var world: Node3D
var cam: Camera3D
var lit_mat: StandardMaterial3D
var glow_mat: StandardMaterial3D
var rock_mm: Array = []        # MultiMeshInstance3D per rock mesh
var rock_ids: Array = []       # [variant, index in its multimesh] per sim rock
var hoop_nodes: Array = []     # MeshInstance3D per hoop
var hoop_mats: Array = []
var hoop_state: Array = []
var drones: Array = []         # [{node, who, flames: [MeshInstance3D], you}]
var gate_lights: Array = []
var light_mats: Array = []

## Start loading the race meshes in the background (called as the uplink starts).
static func prefetch():
	for p in MESH_FILES.values() + ROCK_FILES:
		ResourceLoader.load_threaded_request(p)

static func fetch(p: String) -> Resource:
	if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return ResourceLoader.load_threaded_get(p)
	return load(p)

func build():
	sky_planet = false
	for k in MESH_FILES:
		MESHES[k] = fetch(MESH_FILES[k])
	for p in ROCK_FILES:
		ROCKS.append(fetch(p))
	sim = RaceSim.new(7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in range(260):
		stars.append([Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(),
			rng.randf_range(0.3, 1.0), rng.randi_range(0, 9)])
	for i in range(70):
		dust.append(Vector3(rng.randf_range(-160, 160), rng.randf_range(-110, 110), rng.randf_range(20, 700)))
	sky = SkyPass.new(self)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	container = SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = PIXEL
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	build_world()
	hud = Hud.new(self)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)

func build_world():
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.4, 0.62)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.945, 0.84)
	sun.light_energy = 1.35
	world.add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -SUN_DIR, Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(1.0, 0.55, 0.3)
	fill.light_energy = 0.25
	world.add_child(fill)
	fill.look_at_from_position(Vector3.ZERO, SUN_DIR * Vector3(1, -1, -1), Vector3.UP)
	cam = Camera3D.new()
	cam.near = 2.0
	cam.far = 60000.0
	world.add_child(cam)
	cam.current = true
	# shared voxel materials: lit faces take the palette colour, emissive ones glow
	lit_mat = StandardMaterial3D.new()
	lit_mat.vertex_color_use_as_albedo = true
	lit_mat.vertex_color_is_srgb = true
	lit_mat.roughness = 0.85
	glow_mat = StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.vertex_color_is_srgb = true
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for m in MESHES.values() + ROCKS:
		for i in range(m.get_surface_count()):
			m.surface_set_material(i, glow_mat if m.surface_get_name(i) == "glow" else lit_mat)
	build_rocks()
	build_hoops()
	build_gate()
	build_drones()
	build_planet()

func build_rocks():
	var per: Array = []
	for k in range(ROCKS.size()):
		per.append([])
	for i in range(sim.rocks.size()):
		var v := int(sim.rocks[i].k) % ROCKS.size()
		rock_ids.append([v, per[v].size()])
		per[v].append(i)
	for k in range(ROCKS.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ROCKS[k]
		mm.instance_count = per[k].size()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		world.add_child(mi)
		rock_mm.append(mi)
	update_rocks()

func rock_xf(r: Dictionary) -> Transform3D:
	var a: float = float(r.a0) + float(r.spin) * sim.t
	var b := Basis(Vector3(0.3, 1.0, 0.2).normalized(), a) * Basis(Vector3.RIGHT, float(r.a0) * 0.7)
	return Transform3D(b.scaled(Vector3.ONE * float(r.r) / ROCK_R), r.p)

func update_rocks():
	for i in range(sim.rocks.size()):
		var id: Array = rock_ids[i]
		rock_mm[id[0]].multimesh.set_instance_transform(id[1], rock_xf(sim.rocks[i]))

func track_basis(s: float) -> Basis:
	var fr: Basis = sim.frame(s)
	return Basis(fr.x, fr.y, -fr.z)

func build_hoops():
	for h in sim.hoops:
		var t := TorusMesh.new()
		t.inner_radius = float(h.r) - 1.6
		t.outer_radius = float(h.r) + 1.6
		t.rings = 24
		t.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("#f39a2b")
		var mi := MeshInstance3D.new()
		mi.mesh = t
		mi.material_override = m
		world.add_child(mi)
		# a torus lies in its XZ plane: turn it to face along the track
		var b := track_basis(float(h.s)) * Basis(Vector3.RIGHT, PI / 2.0)
		mi.transform = Transform3D(b, sim.at(float(h.s), float(h.u), float(h.v)))
		# four beacon lamps
		for q in range(4):
			var lamp := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 1.8
			sm.height = 3.6
			sm.radial_segments = 6
			sm.rings = 3
			lamp.mesh = sm
			lamp.material_override = m
			mi.add_child(lamp)
			lamp.position = Vector3(cos(q * PI / 2.0), 0, sin(q * PI / 2.0)) * float(h.r)
		hoop_nodes.append(mi)
		hoop_mats.append(m)
		hoop_state.append("")

func build_gate():
	var R := RaceSim.CORRIDOR + 6.0
	var b := track_basis(0.0) * Basis(Vector3.RIGHT, PI / 2.0)
	var pos: Vector3 = sim.at(0.0, 0.0, 0.0)
	for k in range(16):
		# chequered ring: 16 alternating arc segments
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.0 * PI * R / 16.0 + 1.0, 5.0, 5.0)
		seg.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.92, 0.93, 0.95) if k % 2 == 0 else Color(0.08, 0.08, 0.1)
		seg.material_override = m
		world.add_child(seg)
		var a := (k + 0.5) / 16.0 * TAU
		var local := Vector3(cos(a), 0, sin(a)) * R
		seg.transform = Transform3D(b * Basis(Vector3.UP, -a + PI / 2.0), pos + b * local)
	# countdown lamps across the top
	var up: Vector3 = sim.frame(0.0).y
	var rt: Vector3 = sim.frame(0.0).x
	for i in range(4):
		var lamp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 4.0
		sm.height = 8.0
		lamp.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lamp.material_override = m
		world.add_child(lamp)
		lamp.position = pos + up * (R + 14.0) + rt * (i - 1.5) * 11.0
		gate_lights.append(lamp)
		light_mats.append(m)

func build_drones():
	var all: Array = [sim.drone]
	all.append_array(sim.rivals)
	for who in all:
		var you: bool = who == sim.drone
		var name: String = "vx_race_drone" if you else str(who.sprite)
		var root := Node3D.new()
		world.add_child(root)
		var body := MeshInstance3D.new()
		body.mesh = MESHES[name]
		body.scale = Vector3.ONE * DRONE_SCALE
		root.add_child(body)
		var col: Color = Color(0.45, 0.75, 1.0) if you else who.glow
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = col.lightened(0.4)
		var flames: Array = []
		for sd in [-1.0, 1.0]:
			var fl := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.1
			cm.bottom_radius = 0.2
			cm.height = 1.0
			cm.radial_segments = 6
			cm.rings = 1
			fl.mesh = cm
			fl.material_override = fm
			root.add_child(fl)
			fl.set_meta("side", sd)
			flames.append(fl)
		if you:
			var lamp := OmniLight3D.new()
			lamp.light_color = col
			lamp.light_energy = 1.2
			lamp.omni_range = 40.0
			root.add_child(lamp)
			lamp.position = Vector3(0, 2, 16)
		drones.append({"node": root, "who": who, "flames": flames, "you": you})

## A lit planet with a ring, far off the course: a real sphere, so the sun
## gives it a proper day side and terminator.
func build_planet():
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.12, 0.2, 0.36))
	ramp.set_color(1, Color(0.62, 0.7, 0.62))
	ramp.add_point(0.45, Color(0.2, 0.34, 0.52))
	ramp.add_point(0.55, Color(0.42, 0.5, 0.36))
	ramp.add_point(0.75, Color(0.55, 0.5, 0.4))
	tex.color_ramp = ramp
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = tex
	pm.roughness = 1.0
	var sphere := SphereMesh.new()
	sphere.radius = 9000.0
	sphere.height = 18000.0
	sphere.radial_segments = 48
	sphere.rings = 24
	var planet := MeshInstance3D.new()
	planet.mesh = sphere
	planet.material_override = pm
	world.add_child(planet)
	planet.position = Vector3(0.55, -0.12, 1.0).normalized() * 40000.0
	planet.rotation = Vector3(0.3, 0.0, 0.2)
	# atmosphere rim
	var atm := MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = 9400.0
	am.height = 18800.0
	am.radial_segments = 48
	am.rings = 24
	atm.mesh = am
	var amat := StandardMaterial3D.new()
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.albedo_color = Color(0.45, 0.65, 1.0, 0.18)
	amat.cull_mode = BaseMaterial3D.CULL_FRONT
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	atm.material_override = amat
	planet.add_child(atm)
	# ring: a thin flattened torus, lit by the same sun
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 12000.0
	tm.outer_radius = 17000.0
	tm.rings = 64
	tm.ring_segments = 4
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.02, 1.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.78, 0.68, 0.52, 0.55)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = rmat
	planet.add_child(ring)

func _exit_tree():
	super._exit_tree()
	MESHES.clear()
	ROCKS.clear()
	rock_mm.clear()
	hoop_mats.clear()
	light_mats.clear()
	drones.clear()

# ------------------------------------------------------------------- frame

func update_camera(dt: float):
	super.update_camera(dt)
	centre = size * 0.5
	if cam == null:
		return
	cam.fov = rad_to_deg(2.0 * atan(size.y * 0.5 / maxf(focal, 1.0)))
	cam.global_transform = Transform3D(Basis(cam_basis.x, cam_basis.y, -cam_basis.z), cam_pos)

func build_frame():
	update_rocks()
	for i in range(sim.hoops.size()):
		var h: Dictionary = sim.hoops[i]
		var st := "passed" if h.get("passed", false) else ("missed" if h.get("missed", false) else ("next" if is_next_hoop(h) and sim.state == "race" else ""))
		var m: StandardMaterial3D = hoop_mats[i]
		if st == "next":
			m.albedo_color = Color("#56d8ff") * (0.8 + 0.25 * sin(sim.t * 8.0))
		elif st != hoop_state[i]:
			m.albedo_color = {"passed": Color("#8fe07a"), "missed": Color("#ff6b4a"), "": Color("#f39a2b")}[st]
		hoop_state[i] = st
	var lit := int(sim.t) if sim.state == "countdown" else 4
	for i in range(4):
		var on: bool = i < lit if i < 3 else sim.state != "countdown"
		var lc := Color("#8fe07a") if i == 3 else Color("#ff4a3d")
		light_mats[i].albedo_color = lc if on else Color(0.15, 0.12, 0.12)
	for d in drones:
		var who: Dictionary = d.who
		var node: Node3D = d.node
		if d.you and sim.state == "crashed":
			node.visible = false
			continue
		var s := float(who.s)
		var steer := float(who.get("steer", 0.0))
		var climb := float(who.get("vv", 0.0)) / RaceSim.STEER
		# bank into turns and pitch with the climb
		var b := track_basis(s) * Basis(Vector3.FORWARD, -steer * 0.6) * Basis(Vector3.RIGHT, climb * 0.35) * Basis(Vector3.UP, -steer * 0.15)
		node.transform = Transform3D(b, sim.at(s, float(who.u), float(who.v)))
		var boosting: bool = who.get("boosting", false)
		var length := (9.0 if boosting else 4.0) * (0.85 + randf() * 0.3)
		for fl in d.flames:
			var sd: float = fl.get_meta("side")
			fl.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(1.0, length, 1.0)),
				Vector3(sd * 5.6 * 1.5 * DRONE_SCALE, 0.9, 13.0 * 1.5 * DRONE_SCALE + length * 0.5))
