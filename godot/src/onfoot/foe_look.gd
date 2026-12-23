extends RefCounted
## How an on-foot enemy looks: which model its crew, type and rank wear
## (art/voxel/pipeline/enemies.py LOOKS: keep in step), the gun in its hands
## and the pose for what it's doing. Looks only: stats are in ground.gd
## FOES and derelict.gd ROLES, and nothing here rolls the site's dice.

const Cloth := preload("res://src/onfoot/cloth.gd")
const Carry := preload("res://src/onfoot/carry.gd")
const Gait := preload("res://src/onfoot/gait.gd")

## crew -> look -> the gun it carries ("" for claws). "" is the plain
## trooper (vx_chr_<crew>), the rest are vx_foe_<crew>_<look>. Heavies hold
## a sidearm beside their shield.
const LOOKS := {
	"bandit": {"": "smg", "b": "shroud", "heavy": "machpistol", "sniper": "gravedigger", "boss": "rifle"},
	"rust": {"": "shotgun", "b": "rivetdog", "heavy": "pistol", "sniper": "dmr", "boss": "lmg"},
	"guard": {"": "rampart", "b": "rifle", "heavy": "oathkeeper", "sniper": "longbow", "boss": "rampart"},
	"husk": {"": "", "b": "", "heavy": "", "boss": ""},
	"wrecker": {"": "stubhorn", "b": "smg", "heavy": "machpistol", "boss": "rivetdog"},      # and foe_wreckers.gd
	"machine": {},                       # drawn by foe_robots.gd
}

## The crew a model name belongs to ("vx_chr_rust" -> "rust").
static func crew_of(model: String) -> String:
	return model.trim_prefix("vx_chr_")

## The look this enemy wears: its rank first, then its type, and every
## other plain trooper is the crew's second one.
static func look_of(e: Dictionary, crew: String) -> String:
	var looks: Dictionary = LOOKS.get(crew, {})
	var want := "boss" if e.get("boss", false) or e.get("captain", false) else str(e.get("role", ""))
	if want == "" and int(e.get("n", 0)) % 2 == 1:
		want = "b"
	return want if looks.has(want) else ""

static func base(crew: String, look: String) -> String:
	return "vx_chr_" + crew if look == "" else "vx_foe_%s_%s" % [crew, look]

## The pose, with the gun up in a fight (walking or not).
static func pose(e: Dictionary, look: String) -> String:
	var walk := Gait.pose(float(e.walk), bool(e.moving))
	if str(e.state) != "fight":
		return walk
	if look == "heavy" or look == "claws":
		return "aim" if walk == "idle" else ("aim_" + walk if look == "heavy" else walk)
	return "rifle" if walk == "idle" else "rifle_" + walk

## Body and gun. sc: how big it stands; tn: the hit flash.
static func draw(v, e: Dictionary, crew: String, sc: float, tn: Color, lift: float, order: float):
	var look := look_of(e, crew)
	var gun := str(LOOKS.get(crew, {}).get(look, ""))
	var face := float(e.face)
	# rocked by a hit, and the gun jumping in their hands (gun_feel.gd)
	var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2)
	if float(e.get("scared", 0.0)) > 0.0:
		lift -= 4.0                         # head down (foe_tactics.gd)
	var ps := pose(e, "claws" if gun == "" else look)
	var who := "foe_" + crew + ("" if look == "" else "_" + look)
	v.put(Cloth.bare(v, base(crew, look) + "_" + ps, who), p, face, sc, tn, lift, order)
	if e.has("gun"):
		gun = str(e.gun)                    # their own (site_finale.gd)
	var up := str(e.state) == "fight"
	var legs := ps.trim_prefix("rifle_").trim_prefix("aim_")
	var guns: Array = [{"key": gun}] if gun != "" else []
	Cloth.wear(v, e, who, p, face, sc, tn, lift, order, legs, Cloth.held("", 0 if up else Carry.slung(v, guns, -1)))
	Carry.put_guns(v, p, face, lift, order, guns, 0 if up else -1, who, "", legs, "", sc, tn, float(e.get("kick", 0.0)))
