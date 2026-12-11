extends Node2D
## The current planet in world space, centred under the asteroid ring.
## It sits below the ring plane: it drifts with the camera at PARALLAX, so
## it moves slower than the rocks and reads as further away. Ring dust is
## drawn in the ring plane itself and thins out as the ring is cleared.
## Draws behind the world (show_behind_parent on the game node).

const P = preload("res://src/procgen.gd")
const PLANET_SHADER := preload("res://shaders/planet.gdshader")
const RING_SHADER := preload("res://shaders/ring.gdshader")
const PX := 2.0
const BODY := 0.88          # planet radius / planet quad half-size
const SIZE := 0.4           # planet radius as a fraction of the belt radius
const PARALLAX := 0.18      # fraction of camera motion the planet follows

var g
var planet_rect: ColorRect
var ring_rect: ColorRect
var orbit: Node2D           # habitat / industrial rings around the planet
var planet_i := -1
var radius := 460.0

## Shader settings per planet type: kind, palette keys, extras.
const KINDS := {"temperate": 0, "ocean": 0, "volcanic": 1, "frozen": 2, "gas": 3, "toxic": 3,
	"crystalline": 4, "metallic": 4, "anomalous": 5, "desert": 6, "rogue": 7, "magnetic": 7}

func _init(game):
	g = game
	show_behind_parent = true
	planet_rect = ColorRect.new()
	planet_rect.material = ShaderMaterial.new()
	planet_rect.material.shader = PLANET_SHADER
	planet_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(planet_rect)
	orbit = Node2D.new()
	orbit.draw.connect(_draw_orbit)
	add_child(orbit)
	ring_rect = ColorRect.new()
	ring_rect.material = ShaderMaterial.new()
	ring_rect.material.shader = RING_SHADER
	ring_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring_rect)

func centre() -> Vector2:
	var cam: Vector2 = g.camera.position if g.camera else Vector2.ZERO
	return cam * PARALLAX * motion()

func motion() -> float:
	return 0.5 if g.settings.get("motion", false) else 1.0

func set_planet(i: int):
	planet_i = i
	var p: Dictionary = g.db.planets[i]
	var R := float(p.radius)
	radius = roundf(R * SIZE / PX) * PX
	var half := roundf(radius / BODY / PX) * PX
	planet_rect.size = Vector2(half, half) * 2.0
	var m: ShaderMaterial = planet_rect.material
	m.set_shader_parameter("res", half * 2.0 / PX)
	m.set_shader_parameter("body", radius / half)
	m.set_shader_parameter("seed", float(int(p.seed) % 97) * 1.37)
	m.set_shader_parameter("spin", 0.004 + float(int(p.seed) % 5) * 0.001)
	var kind: String = p.type
	var pal: Dictionary = P.PLANET_PALETTES.get(kind, P.PLANET_PALETTES["temperate"])
	var tint := Color(p.color)
	var cols: Array = []
	var hi := Color(pal.get("rim", "#ffffff"))
	var cloud := Color(pal.get("cloud", "#ffffff"))
	var cloud_amt := 0.0
	var sea := 0.5
	var edge := 0.0
	match kind:
		"temperate", "ocean":
			cols = [pal.deep, pal.sea, pal.shore] + pal.land + [pal.ice]
			sea = 0.5 if kind == "temperate" else 0.57
			cloud_amt = 0.42
		"volcanic":
			cols = pal.crust + [pal.lava[0], pal.lava[2]]
			hi = Color(pal.lava[1])
			cloud_amt = 0.18
		"frozen":
			cols = pal.ice + [pal.crack]
			cloud_amt = 0.2
		"gas":
			cols = pal.bands.duplicate()
			hi = Color(pal.storm)
		"toxic":
			cols = pal.bands.duplicate()
			hi = Color(pal.bands[4])
			cloud_amt = 0.3
		"crystalline":
			cols = pal.facets.duplicate()
			hi = Color(pal.glow[0])
			edge = 1.0
		"metallic":
			cols = pal.plates.duplicate()
		"anomalous":
			cols = pal.swirl.duplicate()
			hi = Color(pal.glow[1])
		"desert":
			cols = pal.dunes.duplicate()
			cloud_amt = 0.12
		_:
			cols = pal.crust + pal.aurora.slice(0, 2)
			hi = Color(pal.aurora[0])
	var packed := PackedColorArray()
	for c in cols:
		packed.append(Color(c).lerp(tint, 0.12))
	while packed.size() < 8:
		packed.append(packed[packed.size() - 1])
	m.set_shader_parameter("pal", packed)
	m.set_shader_parameter("kind", int(KINDS.get(kind, 0)))
	m.set_shader_parameter("hi", hi)
	m.set_shader_parameter("cloud", cloud)
	m.set_shader_parameter("rim", Color(pal.get("rim", "#9fd0ff")))
	m.set_shader_parameter("cloud_amt", cloud_amt)
	m.set_shader_parameter("sea", sea)
	m.set_shader_parameter("edge_glow", edge)
	# ring dust: tinted by the planet's dominant mineral tones
	var rh := roundf(R * 1.12 / PX) * PX
	ring_rect.size = Vector2(rh, rh) * 2.0
	ring_rect.position = -Vector2(rh, rh)
	var rm: ShaderMaterial = ring_rect.material
	rm.set_shader_parameter("R", R)
	rm.set_shader_parameter("half_size", rh)
	rm.set_shader_parameter("seed", float(int(p.seed) % 61))
	var dust := Color("#b9aa94")
	var res: Array = p.get("resources", [])
	if not res.is_empty():
		dust = Color(g.db.res(int(res[0])).color).lerp(Color("#c8bca8"), 0.55)
	rm.set_shader_parameter("tint", dust)

func step():
	var wi := int(g.S.current)
	if wi != planet_i:
		set_planet(wi)
	var c := centre().round()
	planet_rect.position = c - planet_rect.size / 2.0
	var clear: float = g.rocks.clearance(wi)
	var pm: ShaderMaterial = planet_rect.material
	pm.set_shader_parameter("lights", clampf((clear - 0.05) * 1.25, 0.0, 1.0))
	ring_rect.material.set_shader_parameter("clear", clear)
	orbit.queue_redraw()

## Orbital habitat ring (planet cleared) and the industrial ring megastructure,
## both circling the planet at its depth.
func _draw_orbit():
	var c := centre().round()
	var wi := planet_i
	if wi < 0:
		return
	if g.S.worlds[wi].done:
		var n := 48
		var rr := radius * 1.16
		orbit.draw_arc(c, rr, 0, TAU, 96, Color(0.62, 0.7, 0.8, 0.35), 2.0)
		for k in range(n):
			var a: float = k * TAU / n + g.time * 0.015
			var q := (c + Vector2.from_angle(a) * rr).round()
			orbit.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), Color("#9fb3c8"))
			orbit.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 2)), Color("#d6e6ee"))
			if (k + int(g.time * 2)) % 6 == 0:
				orbit.draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), Color("#ffe08a"))
	var ring: Dictionary = g.S.mega.get("industrial_ring", {})
	if not ring.is_empty() and int(ring.planet) == wi:
		var stages: int = g.db.mega_by_key["industrial_ring"].stages.size()
		var frac := float(ring.stage) / stages
		var segs := 64
		var rr2 := radius * 1.28
		for k in range(int(segs * frac)):
			var a := k * TAU / segs
			var q := (c + Vector2.from_angle(a) * rr2).round()
			orbit.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color("#8a7a5a"))
			orbit.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 3)), Color("#d0b080"))
