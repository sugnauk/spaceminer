extends RefCounted
## Draws somebody of your crew (crew_gen.gd): in their own clothes round the
## table, in their armour at their station. They are the game's own people:
## folk.gd bodies, the player's faces and hair, suits.gd armour, the Oruun and
## the robots.
##
##   Look.draw(v, c, p, face, z, order, o)
## o: walk (distance gone), moving, sit, kneel, arms (a folk.gd arm pose), turn (the
## head's own angle), gear (armour on), helmet (and closed), t (seconds), gun (in
## their hands: a gun_data.gd key), aim (at somebody).

const Folk := preload("res://src/onfoot/folk.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const Cloth := preload("res://src/onfoot/cloth.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const Wardrobe := preload("res://src/art/wardrobe.gd")
const Machines := preload("res://src/art/machines.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")

const BOT_K := {"vx_bot_tink": 0.72, "vx_bot_rollo": 0.72, "vx_bot_glim": 0.72, "vx_rb_mender": 0.3}
const PLAIN_SET := {"helmet": "", "torso": "courier", "legs": "courier"}      # to a fight, for somebody with no armour
static var made := {}            # who -> what drawing them needs that a save can't hold

static func _key(c: Dictionary) -> String:
	return "%s:%d" % [c.name, int(c.seed)]

## Their folk.gd person, with the put-together head on it.
static func who(c: Dictionary) -> Dictionary:
	var k := _key(c)
	if not made.has(k):
		if made.size() > 80:
			made.clear()
		var f: Dictionary = Gen.plain(c.folk)
		f["seed"] = int(f.get("seed", c.seed))
		var lk: Dictionary = Gen.plain(c.lk)
		if not lk.is_empty():
			lk["skin_tint"] = Wardrobe.skin(int(lk.get("skin", 0)))
			lk["hair_tint"] = Wardrobe.hair(int(lk.get("hair_col", 0)))
			lk["helmet_tint"] = Wardrobe.cloth(int(c.cloth))
			f["top"] = func(v, p, face, z, order): Personal.draw_head(v, p, face, z, order, lk, true)
		made[k] = f
	return made[k]

static func is_bot(c: Dictionary) -> bool:
	return str(c.get("bot", "")) != ""

## Nothing but armour: a robot that is a suit.
static func shell(c: Dictionary) -> bool:
	return str(c.kind) == "robot" and not is_bot(c)

static func draw(v, c: Dictionary, p: Vector2, face: float, z: float, order: float, o := {}):
	var moving := bool(o.get("moving", false))
	var walk := float(o.get("walk", 0.0))
	var sit := bool(o.get("sit", false))
	if c.has("model"):                 # one of a kind (crew_tales_own.gd PEOPLE)
		var m := str(c.model)
		var a: bool = o.get("talk", false) and v.has_sprite(m + "_a") and fmod(float(o.get("t", 0.0)), 5.0) < 2.4
		v.put(m + ("_a" if a else ""), p, face, 1.0, Color(0, 0, 0, 1), z, order)
		return
	if is_bot(c):
		_bot(v, c, p, face, z, order, moving, walk, bool(o.get("work", false)), float(o.get("t", 0.0)))
		return
	var ps := "sit" if sit else (Gait.pose(walk, true) if moving else "idle")
	var gun := str(o.get("gun", ""))
	if gun != "":
		_armed(v, c, p, face, ps, z + (Gait.bounce(walk, true) if moving else 0.0), order, gun, bool(o.get("aim", false)), walk, moving)
		return
	if shell(c) or (bool(o.get("gear", false)) and not (c.set as Dictionary).is_empty()):
		_armour(v, c, p, face, ps, z + (Gait.bounce(walk, true) if moving else 0.0), order, bool(o.get("helmet", true)) or shell(c), float(o.get("turn", 0.0)))
		return
	Folk.draw(v, who(c), p, face, z, order, walk, moving, str(o.get("arms", "")), "sit" if sit else ("kneel" if bool(o.get("kneel", false)) else ""), float(o.get("turn", 0.0)))

static func _armour(v, c: Dictionary, p: Vector2, face: float, ps: String, z: float, order: float, closed: bool, turn: float, hold := "", plate := {}):
	var w := who(c)
	var tn := Wardrobe.cloth(int(c.cloth))
	var top := z - (Folk.DROP if ps == "sit" else 0.0)
	var on: Dictionary = c.set if plate.is_empty() else plate
	var tor := str(on.torso)
	var body := ps if hold == "" else (hold if ps == "idle" else hold + "_" + ps)
	v.begin_group()
	v.put("vx_chr_body_" + body, p, face, 1.0, tn, z, order)
	v.put("vx_chr_legs_%s_%s" % [on.legs, ps], p, face, 1.0, tn, z, order + 0.0005)
	Cloth.torso(v, w, tor, p, face, tn, top, order, ps, Cloth.FREE, z)
	v.put("vx_chr_arms_%s_%s" % [tor, ps if hold == "" else hold], p, face, 1.0, tn, z, order + 0.0012)
	var hel := str(on.get("helmet", ""))
	if closed and hel != "":
		Cloth.topped(v, w, "vx_chr_helmet_" + hel, "helm_" + hel, p, face, tn, top, order + 0.003)
	elif w.get("top") is Callable:
		w.top.call(v, p, face + turn, top, order)
	else:
		v.put("vx_folk_head_" + str(w.head), p, face + turn, 1.0, Wardrobe.skin(int(w.skin)), top, order + 0.002)
	v.end_group()

## Gun in hand, on a job with you: in their armour, or their own people's clothes.
static func _armed(v, c: Dictionary, p: Vector2, face: float, ps: String, z: float, order: float, gun: String, aim: bool, walk: float, moving: bool):
	var plate: Dictionary = c.set
	if plate.is_empty() and str(c.kind) in ["oruun", "thessil"]:
		var w: Dictionary = who(c).duplicate()
		if not v.has_sprite("vx_folk_%s_a_rifle" % str(w.job)):
			w.job = "dockhand"
		w.gun = gun
		Folk.draw(v, w, p, face, z, order, walk, moving)
		return
	var hold := "aim" if aim or gun == "pistol" else "rifle"
	_armour(v, c, p, face, ps, z, order, true, 0.0, hold, plate if not plate.is_empty() else PLAIN_SET)
	v.put("vx_chr_gun_" + gun, p, face, 1.0, Color(0, 0, 0, 1), z, order + (0.0036 if sin(face) > -0.3 else 0.00145))

static func _bot(v, c: Dictionary, p: Vector2, face: float, z: float, order: float, moving: bool, walk: float, work: bool, t: float):
	var m := str(c.bot)
	if m.begins_with("vx_rb_"):
		v.put(m + ("_w%d" % posmod(int(walk / 11.0), 4) if moving else ""), p, face, 1.0, Color(0, 0, 0, 1), z, order)
		return
	var hov := 5.0 + sin(t * 2.2 + float(c.seed)) * 1.2 if m == "vx_bot_glim" else 0.0
	v.put(Machines.bot_pose(m, "walk" if moving else ("work" if work else ""), t + float(int(c.seed) % 50), walk / 0.82), p, face, float(BOT_K.get(m, 1.0)), Color(0, 0, 0, 1), z + hov, order)
