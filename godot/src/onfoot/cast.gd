extends RefCounted
## The named people of the stories, each with one look of their own wherever
## they turn up: on a deck, on the radio, on a decision card, in Home > People.
## Models: art/voxel/pipeline/cast.py (who wears what). A new face needs an
## entry there and here, and its picture: godot/tools/cast_sheet.gd portraits.
##
##   Cast.key_of("Dagny Brack")                      # "brack"; "" for a stranger
##   Cast.draw(v, "brack", p, face, z, order, t, near)
##   Cast.portrait("brack")                          # their picture, or null

const Folk := preload("res://src/onfoot/folk.gd")
const Oruun := preload("res://src/stations/oruun.gd")
const Wardrobe := preload("res://src/art/wardrobe.gd")

## key: {skin (wardrobe.gd SKIN)} for people of folk.gd; {oruun: true};
## {model}: one of the Vharr (vharr_foot.py); talk: the model they speak with; head, wide:
## how high their face is and how much wider their picture is taken. size: against a grown human.
## names: how the stories write someone who is not in PEOPLE.
const WHO := {
	"talbot": {"skin": 3, "names": ["Archivist Yun Talbot"]}, "holt": {"skin": 1, "names": ["Fleet Admiral Saskia Holt", "Admiral Holt"]},
	"haldane": {"skin": 0, "names": ["Warmaster Bryn Haldane", "Warmaster Haldane"]}, "kell": {"skin": 7, "names": ["Forgemistress Ada Kell", "Forgemistress Kell"]},
	"brack": {"skin": 2, "names": ["Dagny Brack"]}, "brandt": {"skin": 9, "names": ["Sergeant Brandt"]},
	"okafor": {"skin": 9, "names": ["Commissioner Lune Okafor"]}, "roake": {"skin": 1, "names": ["Sela Roake"]}, "teague": {"skin": 2, "names": ["Halvard Teague"]},
	"sorrel": {"skin": 1, "names": ["Archivist Benedek Sorrel"]}, "vosk": {"skin": 4, "names": ["High Banner Grenna Vosk"]}, "marr": {"skin": 0, "names": ["Ysolde Marr"]},
	"crowe": {"skin": 3, "names": ["Vesna Crowe"]}, "lamplighter": {"skin": 0, "names": ["The Lamplighter"]}, "merriweather": {"skin": 6, "names": ["Elder Joss Merriweather"]},
	"tarrant": {"skin": 2, "names": ["Guildmaster Hobb Tarrant"]}, "tobin": {"skin": 5, "names": ["Tobin Reeve"]}, "corran": {"skin": 3, "names": ["Gil Corran"]},
	"halloran": {"skin": 1, "names": ["Superintendent Vance Halloran"]}, "fenn": {"skin": 8, "names": ["Idris Fenn"]}, "shaw": {"skin": 2, "names": ["Brannick Shaw"]},
	"voll": {"skin": 0, "names": ["Hanne Voll"]}, "lund": {"skin": 4, "names": ["Posy Lund"]}, "penrose": {"skin": 1, "names": ["Ida Penrose"]}, "sloane": {"skin": 7, "names": ["Dr. Winifred Sloane"]}, "morrow": {"skin": 6, "names": ["Dace Morrow"]},
	"abara": {"skin": 9, "names": ["Speaker Nell Abara"]}, "quayle": {"skin": 2, "names": ["Hester Quayle"]}, "pip": {"skin": 2, "size": 0.72, "names": ["Pip Quayle"]},
	"averill": {"skin": 5, "names": ["Hedda Averill"]},
	"solune": {"oruun": true, "names": ["Envoy Solune"]}, "ilu": {"oruun": true, "size": 0.72, "names": ["Ilu"]},
	"auren": {"oruun": true, "names": ["Singer Auren"]}, "marune": {"oruun": true, "names": ["Marune"]},
	"imbry": {"thessil": "elder", "head": 27.0, "wide": 1.18, "names": ["Envoy Imbry"]},      # head: thessil.gd HEADS
	"brindle": {"thessil": "grower", "role": "grower", "head": 27.0, "wide": 1.18, "names": ["Gardener Brindle"]}, "osier": {"thessil": "grower2", "role": "grower", "head": 27.0, "wide": 1.18, "names": ["Osier"]},
	# robe: in the dress of a role of oruun.gd's, with a head of its own there
	"osha": {"robe": ["warden", "warden"], "names": ["Lampkeeper Osha"]}, "oreth": {"robe": ["kin", "mauve"], "names": ["Cook Oreth"]},
	"oreth_child": {"robe": ["kin", "young"], "names": ["Oreth's youngest"]},
	"sketh": {"model": "vx_vh_sketh", "head": 54.0, "wide": 2.8, "names": ["Brood-Marshal Sketh"]}, "voice": {"model": "vx_vh_voice", "talk": "vx_vh_voice_a", "head": 62.0, "wide": 2.7, "names": ["The Thousandth Voice"]},
}

const PIC := "res://assets/cast/%s.png"
const BOSS := 1.2                # how big they stand when you fight them

static var _keys := {}           # a name -> its key
static var _pics := {}

static func has(key: String) -> bool:
	return WHO.has(key)

## Who this name belongs to, "" for anyone without a look of their own (the
## one who takes over an admiral's post keeps a drawn face). Knows the full
## name, the short forms the stories use and title + surname.
static func key_of(name: String) -> String:
	if _keys.is_empty():
		for k in WHO:
			for n in WHO[k].names:
				_keys[str(n)] = k
				var w := str(n).split(" ")
				if w.size() == 3:
					_keys[w[0] + " " + w[2]] = k
	return str(_keys.get(name.trim_prefix("Captain "), ""))

## Their picture (square, clear behind them), or null.
static func portrait(key: String) -> Texture2D:
	if not WHO.has(key):
		return null
	if not _pics.has(key):
		_pics[key] = null
		if ResourceLoader.exists(PIC % key):
			var im: Image = (load(PIC % key) as Texture2D).get_image()
			im.generate_mipmaps()            # the cards show it far smaller than it is
			_pics[key] = ImageTexture.create_from_image(im)
	return _pics[key]

## Someone as folk.gd or oruun.gd draws them.
static func person(key: String) -> Dictionary:
	var w: Dictionary = WHO[key]
	if w.has("thessil"):
		return {"race": "thessil", "role": str(w.get("role", "healer")), "head": str(w.thessil), "seed": absi(hash(key)) % 100000}
	if w.has("robe"):
		return {"role": str(w.robe[0]), "head": str(w.robe[1]), "seed": absi(hash(key)) % 100000}
	if w.has("oruun"):
		return {"role": key, "head": key, "seed": absi(hash(key)) % 100000}
	return {"job": "c_" + key, "cloth": 0, "skin": int(w.get("skin", 0)), "head": "c_" + key, "seed": absi(hash(key)) % 100000}

## big: on top of their own size, for the ones on a dais.
static func draw(v, key: String, p: Vector2, face: float, z: float, order: float, arms := "", turn := 0.0, big := 1.0):
	var w: Dictionary = WHO[key]
	var k := float(w.get("size", 1.0)) * big
	if w.has("model"):
		k /= big                     # (they tower over the dais as they are)
		v.put(str(w.talk) if w.has("talk") and arms.begins_with("talk") else str(w.model), p, face, k, Color(0, 0, 0, 1), z, order)
		return
	if w.has("thessil") or w.has("robe"):
		load("res://src/stations/oruun.gd").put(v, person(key), "idle", p, face, z, order, 0.0, arms if arms != "" else "idle", turn)
		return
	v.begin_group()                  # what they carry on their back is taller than they are
	if w.has("oruun"):
		if Folk.STAND_IN.has(arms):
			arms = Folk.STAND_IN[arms]
		var robe := "vx_chr_oruun_%s_%s" % [key, arms if arms != "" else "idle"]
		v.put(robe if v.has_sprite(robe) else "vx_chr_oruun_%s_idle" % key, p, face, k, Color(0, 0, 0, 1), z, order)
		v.put("vx_chr_oruun_head_" + key, p, face + turn, k, Color(0, 0, 0, 1), z, order + 0.002)
	else:
		var who := person(key)
		who.size = k
		Folk.stand(v, who, p, face, "idle", z, order, true, arms, turn)
	v.end_group()

## Someone waiting for you to walk up: they talk with their hands and turn to
## you when you are close. k: how a keeper or a stop stands there.
static func meet(v, key: String, p: Vector2, z: float, order: float, you: Vector2, t: float, big := 1.0):
	var near := you.distance_to(p) < 90.0
	draw(v, key, p, (you - p).angle() if near else PI * 0.5, z, order, Folk.doing(person(key), "talk" if near else "idle", t), 0.0, big)

## The key of a captain or a boss you fight on foot, "" when it is nobody we know.
static func foe(e: Dictionary) -> String:
	if not e.has("cast"):
		var key := key_of(str(e.get("name", ""))) if e.get("boss", false) else ""
		e.cast = key if key != "" and not WHO[key].has("oruun") and not WHO[key].has("thessil") and not WHO[key].has("robe") and not WHO[key].has("model") else ""
	return str(e.cast)

## An enemy with a look of their own, gun in hand; on their knees with their
## hands up once they have given in. True if drawn.
static func fight(v, e: Dictionary, z: float) -> bool:
	var key := foe(e)
	if key == "":
		return false
	if not e.has("folk"):
		e.folk = person(key)
		e.folk.size = BOSS
	var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2)
	var down: bool = e.get("surrendered", false) and not e.has("pact")      # (one you let go walks away)
	e.folk.gun = "" if e.get("surrendered", false) else str(e.get("gun", "rifle"))
	v.begin_group()
	Folk.draw(v, e.folk, p, float(e.face), z, (e.p as Vector2).y + 0.1, float(e.walk), bool(e.moving) and not down, "up" if down else "", "kneel" if down else "", 0.0, 0.6 * float(e.hit))
	v.end_group()
	return true

## On their knees in irons.
static func bound(v, key: String, p: Vector2, face: float, z: float, order: float):
	var who := person(key)
	who.size = BOSS
	v.begin_group()
	Folk.stand(v, who, p, face, "kneel", z, order, true, "bound")
	v.end_group()
