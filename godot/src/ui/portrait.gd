extends RefCounted
## A picture of anybody, head and shoulders, taken from their own model: the
## people you play cards with, your crew at the table, whoever calls you from a
## fleet, a criminal base or the casino. The stories' own people have theirs
## ready made (onfoot/cast.gd portrait(), the same angle and light).
##
##   Portrait.of(c)            c: a crew_look.gd person. A Texture2D, clear behind them
##   Portrait.person("slake")  one of WHO below as such a person, {} for a stranger
##
## Taken once each and kept; the last KEEP of them.

const Voxel := preload("res://src/art/voxel.gd")
const Look := preload("res://src/onfoot/crew_look.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")

const PX := 192
const TILT := 66.0               # from straight down: near eye level
const ZOOM := 9.4
const FACE := 1.2                # turned a little to one side
const KEEP := 40

## People who call you and have no page in cast.gd: out, cloth, seed, head as in
## folk.gd make(), or lk, a head put together (personal.gd HEADS); or a model.
## The three bosses look here as they do behind their tables.
const WHO := {
	"slake": {"name": "Mother Slake", "out": "chef", "seed": 11, "cloth": 5, "head": "7"},
	"cutler": {"name": "Greta Cutler", "out": "engineer", "seed": 4, "cloth": 13, "head": "12"},
	"fairweather": {"name": "Lucan Fairweather", "out": "blazer", "seed": 21, "cloth": 9, "head": "18"},
	"desk": {"name": "Front desk", "out": "attendant", "cloth": 18, "lk": {"head": "slim", "lid": "lashes", "nose": "button", "hair": "bun", "mouth": "smile", "jewel": "stud", "skin": 6, "hair_col": 0}},
	"harbour_vharr": {"name": "Harbour voice", "model": "vx_vh_officer", "frame": Vector2(50.0, 2.2)},
}
## Who answers on a fleet's motherships and war bases, a different one on each.
const OFFICERS := {
	"concord": [{"out": "officer", "cloth": 7, "head": "peak0"}, {"out": "officer", "cloth": 7, "head": "peak1"}, {"out": "officer", "cloth": 7, "head": "peak2"}, {"out": "officer", "cloth": 7, "head": "peak3"}],
	"rust": [{"out": "engineer", "cloth": 1, "lk": {"head": "broad", "hair": "viking", "beard": "forked", "brow": "heavy", "mouth": "smirk", "skin": 2, "hair_col": 6}},
		{"out": "overalls", "cloth": 0, "lk": {"head": "slim", "lid": "lashes", "hair": "undercut", "brow": "stern", "extra": "goggles", "skin": 5, "hair_col": 1}},
		{"out": "engineer", "cloth": 1, "lk": {"head": "broad", "hair": "bald", "beard": "full", "brow": "heavy", "mark": "scar", "skin": 8, "hair_col": 7}},
		{"out": "overalls", "cloth": 0, "lk": {"head": "round", "lid": "lashes", "hair": "braids", "mouth": "smile", "mark": "freckles", "skin": 1, "hair_col": 3}}],
}

static var _root: Node
static var _pics := {}           # who -> SubViewport

## A person as crew_look.gd draws them, from a row like those above.
static func make(d: Dictionary) -> Dictionary:
	var nm := str(d.get("name", ""))
	var c := Gen.base(nm, "human", "gunner", 1, [], Gen.rng_of("face:" + nm + str(d.get("out", ""))))
	c.cloth = int(d.get("cloth", 0))
	c.seed = int(d.get("seed", c.seed))
	if d.has("model"):
		c.model = str(d.model)
		c.frame = d.frame
		return c
	c.folk = Folk.make(str(d.out), int(c.seed), int(c.cloth))
	if d.has("head"):
		c.folk.head = str(d.head)
	c.lk = (d.get("lk", {}) as Dictionary).duplicate()
	return c

## By key or by name.
static func person(who: String) -> Dictionary:
	for k in WHO:
		if k == who or str(WHO[k].name) == who:
			return make(WHO[k])
	return {}

static func officer(fac: String, ship: String) -> Dictionary:
	if not OFFICERS.has(fac):
		return person("harbour_vharr")
	var l: Array = OFFICERS[fac]
	return make((l[absi(hash(ship)) % l.size()] as Dictionary).merged({"name": ship}))

## You, dressed as you are, without a helmet.
static func you(g) -> Texture2D:
	var lk: Dictionary = g.personal.look().merged({"helmet": ""}, true)
	return of({"name": "you", "seed": hash(lk) & 0xffffff, "cloth": 0, "bot": "", "you": g.personal, "lk": lk})

static func of(c: Dictionary) -> Texture2D:
	if c.is_empty() or not Engine.get_main_loop() is SceneTree:
		return null
	var key := "%s:%d:%d" % [c.name, int(c.seed), int(c.cloth)]
	if _pics.has(key) and is_instance_valid(_pics[key]):
		return _pics[key].get_texture()
	if _root == null or not is_instance_valid(_root):
		_root = Node.new()
		_root.name = "Portraits"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_root)
		_pics.clear()
	if _pics.size() >= KEEP:
		var old: String = _pics.keys()[0]
		_pics[old].queue_free()
		_pics.erase(old)
	var at := _frame(c)
	var vp := SubViewport.new()
	vp.size = Vector2i(PX, PX)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var l = Voxel.new(null)
	var z := ZOOM / at.y
	l.view_tan = tan(deg_to_rad(TILT))
	l.show_behind_parent = false
	l.scale = Vector2(z, z * cos(deg_to_rad(TILT)))
	l.position = Vector2(0, PX * 0.5 + at.x * sin(deg_to_rad(TILT)) * z)
	l.draw_fn = func(v):
		var p := Vector2(PX * 0.5 / z, 0)
		v.lights.clear()
		v.add_light(p + Vector2(10, 30), 44.0, 150.0, Color(1.0, 0.95, 0.88), 2.0 if c.has("model") else 1.15)      # black shell needs more
		v.add_light(p + Vector2(-26, 26), 30.0, 130.0, Color(0.75, 0.85, 1.0), 0.9)
		if c.has("you"):
			c.you.draw(v, p, FACE, 0.0, 1.0, "idle", c.lk)
		else:
			Look.draw(v, c, p, FACE, 0.0, 1.0)
	if c.has("you"):
		c.you.apply_tints(l)
	vp.add_child(l)
	_root.add_child(vp)
	_pics[key] = vp
	return vp.get_texture()

## How high their face is, and how much wider the picture is taken.
static func _frame(c: Dictionary) -> Vector2:
	if c.has("frame"):
		return c.frame
	if Look.is_bot(c):
		return Vector2(11.0, 1.1)
	return Vector2(24.0, 1.0)
