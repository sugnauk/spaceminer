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
## {model}: one model, no gestures. size: against a grown human.
## names: how the stories write someone who is not in PEOPLE.
const WHO := {
	"talbot": {"skin": 3, "names": ["Archivist Yun Talbot"]}, "holt": {"skin": 1, "names": ["Fleet Admiral Saskia Holt", "Admiral Holt"]},
	"haldane": {"skin": 0, "names": ["Warmaster Bryn Haldane", "Warmaster Haldane"]}, "kell": {"skin": 7, "names": ["Forgemistress Ada Kell", "Forgemistress Kell"]},
	"brack": {"skin": 2, "names": ["Dagny Brack"]}, "brandt": {"skin": 9, "names": ["Sergeant Brandt"]},
	"okafor": {"skin": 9, "names": ["Commissioner Lune Okafor"]}, "roake": {"skin": 1, "names": ["Sela Roake"]}, "teague": {"skin": 2, "names": ["Halvard Teague"]},
	"sorrel": {"skin": 1, "names": ["Archivist Benedek Sorrel"]}, "vosk": {"skin": 4, "names": ["High Banner Grenna Vosk"]}, "marr": {"skin": 0, "names": ["Ysolde Marr"]},
	"crowe": {"skin": 3, "names": ["Vesna Crowe"]}, "lamplighter": {"skin": 0, "names": ["The Lamplighter"]}, "merriweather": {"skin": 6, "names": ["Elder Joss Merriweather"]},
	"tarrant": {"skin": 2, "names": ["Guildmaster Hobb Tarrant"]}, "ash": {"skin": 5, "names": ["Tobin Ash"]}, "corran": {"skin": 3, "names": ["Gil Corran"]},
	"halloran": {"skin": 1, "names": ["Superintendent Vance Halloran"]}, "fenn": {"skin": 8, "names": ["Idris Fenn"]}, "shaw": {"skin": 2, "names": ["Brannick Shaw"]},
	"voll": {"skin": 0, "names": ["Hanne Voll"]}, "lund": {"skin": 4, "names": ["Posy Lund"]}, "morrow": {"skin": 6, "names": ["Dace Morrow"]},
	"solune": {"oruun": true, "names": ["Envoy Solune"]}, "ilu": {"oruun": true, "size": 0.72, "names": ["Ilu"]},
	"auren": {"oruun": true, "names": ["Singer Auren"]}, "marune": {"oruun": true, "names": ["Marune"]},
}

static func has(key: String) -> bool:
	return WHO.has(key)

## Someone as folk.gd or oruun.gd draws them.
static func person(key: String) -> Dictionary:
	var w: Dictionary = WHO[key]
	if w.has("oruun"):
		return {"role": key, "head": key, "seed": absi(hash(key)) % 100000}
	return {"job": "c_" + key, "cloth": 0, "skin": int(w.get("skin", 0)), "head": "c_" + key, "seed": absi(hash(key)) % 100000}

static func draw(v, key: String, p: Vector2, face: float, z: float, order: float, arms := "", turn := 0.0):
	var w: Dictionary = WHO[key]
	if w.has("model"):
		v.put(str(w.model), p, face, float(w.get("size", 1.0)), Color(0, 0, 0, 1), z, order)
		return
	v.begin_group()                  # what they carry on their back is taller than they are
	if w.has("oruun"):
		var robe := "vx_chr_oruun_%s_%s" % [key, arms if arms != "" else "idle"]
		var k := float(w.get("size", 1.0))
		v.put(robe if v.has_sprite(robe) else "vx_chr_oruun_%s_idle" % key, p, face, k, Color(0, 0, 0, 1), z, order)
		v.put("vx_chr_oruun_head_" + key, p, face + turn, k, Color(0, 0, 0, 1), z, order + 0.002)
	else:
		Folk.stand(v, person(key), p, face, "idle", z, order, true, arms, turn)
	v.end_group()
