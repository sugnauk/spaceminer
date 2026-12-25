extends RefCounted
## Hunger and thirst (g.needs): two bars, 100 when full, that run down as
## you play, in space and on foot. They stay in the background: nothing
## happens above EASY. Below it healing and the stamina you dodge with come
## back more slowly, down to WORST with a bar empty. They never kill you.
##
## Food and drink fill them (personal.gd FOODS: food, water; apply_food()).
## A cook in your crew slows them (crew.gd perk "need"). Saved in
## S.personal.hunger and .thirst; a save from before them starts full.

const NEEDS := ["hunger", "thirst"]
const LAST := {"hunger": 90.0 * 60.0, "thirst": 60.0 * 60.0}      # s of play from full to empty
const FILLS := {"hunger": "food", "thirst": "water"}
const EASY := 50.0                # nothing is felt above this
const WORST := 0.4                # of your healing and stamina recovery left with a bar empty
const LOW := 25.0                 # the bar turns red, and you're told once
const WORDS := {
	"hunger": ["You're getting hungry: healing and stamina recovery are weaker", "You're starving: eat something"],
	"thirst": ["You're getting thirsty: healing and stamina recovery are weaker", "You're parched: drink something"],
}

var g

func _init(game):
	g = game

func value(k: String) -> float:
	return clampf(float(g.personal.st().get(k, 100.0)), 0.0, 100.0)

func put(k: String, v: float):
	g.personal.st()[k] = clampf(v, 0.0, 100.0)

## How much of a dish would go to waste on a full stomach, turned round:
## what it fills of what you're short of.
func use_of(f: Dictionary) -> float:
	var n := 0.0
	for k in NEEDS:
		n += minf(float(f.get(FILLS[k], 0.0)), 100.0 - value(k))
	return n

func fill(f: Dictionary):
	for k in NEEDS:
		put(k, value(k) + float(f.get(FILLS[k], 0.0)))

## 1 down to WORST: what your healing and stamina recovery are multiplied
## by. The lower bar decides.
func strength() -> float:
	return lerpf(WORST, 1.0, clampf(minf(value("hunger"), value("thirst")) / EASY, 0.0, 1.0))

func step(dt: float):
	for k in NEEDS:
		var was := value(k)
		if was <= 0.0:
			continue
		put(k, was - 100.0 * dt / float(LAST[k]) * (1.0 - g.personal.perk("need")))
		var now := value(k)
		if was > LOW and now <= LOW:
			g.notify(WORDS[k][0], Color("#ffb347"))
		elif now <= 0.0:
			g.notify(WORDS[k][1], Color("#ff5a4a"))
