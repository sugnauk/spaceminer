extends RefCounted
## People on what you sell: in the back rooms of the criminal bases
## (stations/back_room.gd) and in a dealer's lane (planets/street_dealer.gd).
## Some are far gone. The rest want one, by name, and pay over the odds for a
## single dose out of your hold; then you see it take. Who has had theirs is
## kept by black_trade.gd (feed(), fed()). One without a drug (k "") is crew,
## hanging about.

const Folk := preload("res://src/onfoot/folk.gd")
const Wardrobe := preload("res://src/art/wardrobe.gd")
const REACH := 32.0
const RUSH := 2.6               # s it takes to hit them
const ASK := {
	"starsalt": "Hands won't stay still",
	"driftmoss": "Wants it all to stop hurting",
	"burnrush": "Has been up two days, wants a third",
	"spawnglass": "Wants to see them again",
}

var s                           # the scene
var g
var place := ""                 # whose list they are on, "den:kitchens" or "city:12"
var list: Array = []            # {k, pose, p, face, folk, key, t}

func _init(scene, where: String):
	s = scene
	g = s.g
	place = where

func add(k: String, pose: String, p: Vector2, face: float):
	var i := list.size()
	# only these two have somebody lying down among their poses (folk.py)
	var job: String = ["jacket", "hoodie"][i % 2] if pose in ["down", "sit", "kneel"] or k == "" else ["racer", "bomber", "hoodie"][i % 3]
	list.append({"k": k, "pose": pose, "p": p, "face": face, "folk": Folk.make(job, 300 + i * 17 + absi(hash(place)) % 97), "key": "%s:%d" % [place, i], "t": 99.0})

func lift(p: Vector2) -> float:
	return s.base_z(p) if s.has_method("base_z") else s.ground_lift(p)

func is_high(u: Dictionary) -> bool:
	return str(u.k) != "" and g.btrade.fed(str(u.key))

func wanting() -> Array:
	return list.filter(func(u): return str(u.k) != "" and not is_high(u))

## Whoever you stand beside who wants something ({} for nobody).
func near() -> Dictionary:
	var best := {}
	var far := REACH
	for u in wanting():
		var d: float = (u.p as Vector2).distance_to(s.player.p)
		if d < far:
			far = d
			best = u
	return best

func ask(u: Dictionary) -> String:
	var nm := str(g.btrade.goods()[u.k].name)
	if g.btrade.spare(str(u.k)) <= 0:
		return "%s. You have no %s" % [ASK[u.k], nm]
	return "%s. One %s for %s CR" % [ASK[u.k], nm, g.fmt(g.btrade.user_price(str(u.k)))]

func sell(u: Dictionary) -> bool:
	var got: float = g.btrade.feed(str(u.key), str(u.k))
	if got <= 0.0:
		g.notify("You have no %s aboard" % str(g.btrade.goods()[u.k].name), Color("#ffb347"))
		return false
	u.t = 0.0
	g.audio.play("gun_gulp", Vector2.ZERO, -5.0)
	g.notify("One %s: +%s CR" % [str(g.btrade.goods()[u.k].name), g.fmt(got)], Color("#ffd27a"))
	return true

func step(dt: float):
	for u in list:
		u.t = float(u.t) + dt

## beat: 0 to 1 through the music where they are, or -1 where there is none.
func draw(v, t: float, beat := -1.0):
	for i in range(list.size()):
		var u: Dictionary = list[i]
		var p: Vector2 = u.p
		if not s.visible_at(p, 70.0):
			continue
		var f: Dictionary = u.folk
		var z := lift(p)
		var a := float(u.face)
		if str(u.k) == "":
			Folk.draw(v, f, p, a, z, p.y + 0.1, 0.0, false, Folk.doing(f, "talk" if i % 2 else "idle", t))
			continue
		var c: Color = Color(str(g.boosts.ITEMS[str(u.k)].col))
		var pose := str(u.pose)
		if not is_high(u):              # shivering, and watching you
			var d: Vector2 = s.player.p - p
			if d.length() < 110.0:
				a = d.angle()
			p.x += 0.7 * sin(t * 31.0 + i) * float(sin(t * 1.7 + i * 2.0) > 0.0)
			if pose in ["sit", "down"]:
				Folk.stand(v, f, p, a, "sit" if pose == "sit" else "kneel", z + (3.0 if pose == "sit" else 0.0), p.y + 8.0)
			else:
				Folk.draw(v, f, p, a, z, p.y + 0.1, 0.0, false, "rub%d" % (int(t * 5.0 + i) % 2) if str(f.job) == "hoodie" else "fold")
			continue
		var take := clampf(float(u.t) / RUSH, 0.0, 1.0)      # it hits them: a flare, then the glow stays
		if take < 0.35:
			Folk.draw(v, f, p, a, z, p.y + 0.1, 0.0, false, "eat0" if str(f.job) in ["hoodie", "jacket"] else "")
		elif pose == "ease":
			Folk.stand(v, f, p, a + 0.25 * sin(t * 0.9 + i), "idle", z + 1.2 * float(beat >= 0.0 and beat < 0.22), p.y + 0.1, false, "ease%d" % (int(t * 3.8 + i) % 3))
		elif pose == "down":
			v.put("vx_folk_%s_down" % f.job, p, a, 1.0, Wardrobe.cloth(int(f.cloth)), z + 7.0, p.y + 16.0)
		else:
			Folk.stand(v, f, p, a + 0.12 * sin(t * 0.7 + i), pose, z + (3.0 if pose == "sit" else 0.0), p.y + 8.0)
		v.add_light(p + Vector2(0, 8), z + 22.0, 40.0 + 60.0 * sin(PI * take), c, 0.9 + 0.3 * sin(t * 1.3 + i * 2.0) + 2.2 * sin(PI * take))
