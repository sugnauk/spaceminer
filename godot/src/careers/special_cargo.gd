extends RefCounted
## Loads that need looking after on the way (g.special): three more twists of a
## cargo contract (merchant.gd), each asking for a way of flying.
##
##   hot    unstable ore: it blows up in your hold when its time is out, and a
##          knock on the hull takes time off it
##   live   live animals: hard turns and hits frighten them. Frightened ones
##          suffer, and hurt ones pay less
##   core   reactor cores: they heat up while you boost and cool down when you
##          don't. Too hot, and they have to go out of the airlock
##
## On the contract: care (0..1, how near trouble it is) and harm (0..1, pay lost).
## Their crates: art/cargo_fx.gd kind(), models art/voxel/pipeline/cargo.py.
## On screen: ui/care_card.gd.

const CargoFx := preload("res://src/art/cargo_fx.gd")

const KINDS := {
	"hot": {"name": "Unstable ore", "goods": ["bulkore"], "col": "#c98cff", "meter": "TIME", "tip": "Don't get hit: every knock costs time",
		"bad": "It is about to blow", "text": "UNSTABLE: blows up in your hold if it takes too long"},
	"live": {"name": "Live animals", "goods": ["biomass", "food"], "col": "#ffd27a", "meter": "FEAR", "tip": "Turn gently: hard turns frighten them",
		"bad": "They are hurting themselves: ease off", "text": "LIVE ANIMALS: hard turns frighten them, and hurt ones pay less"},
	"core": {"name": "Reactor cores", "goods": ["parts", "coolant"], "col": "#5ce8ff", "meter": "HEAT", "tip": "Don't boost for long: they heat up",
		"bad": "Stop boosting, or they go out of the airlock", "text": "REACTOR CORES: they heat up while you boost"},
}
const OFTEN := 0.6                    # of the loads that can be special
const HOT_T := 300.0                  # s, and per jump
const HOT_HOP := 180.0
const HOT_KNOCK := 90.0               # s a whole hull's worth of damage takes off
const BLAST := 0.25                   # of the hull (shields first)
const CALM := 190.0                   # how hard a turn animals don't mind (speed x turn rate)
const FEAR := 0.0016
const SETTLE := 0.05                  # fear gone in a second
const SORE := 0.65                    # above this they hurt themselves
const HURT := 0.045
const LEAST := 0.35                   # of the pay, however badly they travelled
const HEAT := 0.11
const COOL := 0.05
const LEAK := 0.12
const BAD := Color("#ff5468")

var g
var face := 0.0
var hull := -1.0
var told := {}                        # job id -> warned already
var tick := 0.0

func _init(game):
	g = game

static func is_kind(tw: String) -> bool:
	return KINDS.has(tw)

## The special twist this load could be, or "".
func roll(k: String, rng: RandomNumberGenerator) -> String:
	for tw in KINDS:
		if k in KINDS[tw].goods and rng.randf() < OFTEN:
			return tw
	return ""

func carried() -> Array:
	return (g.merchant.st().jobs as Array).filter(func(j): return KINDS.has(str(j.get("twist", ""))))

func limit(j: Dictionary) -> float:
	return HOT_T + HOT_HOP * int(j.get("hops", 1))

func time_left(j: Dictionary) -> float:
	return limit(j) - (float(g.S.play_time) - float(j.t0)) - float(j.get("knock", 0.0))

func pay_k(j: Dictionary) -> float:
	return clampf(1.0 - float(j.get("harm", 0.0)), LEAST, 1.0)

func step(dt: float):
	tick -= dt
	if tick <= 0.0:
		tick = 0.5
		CargoFx.special = {}
		for j in carried():
			CargoFx.special["job:%s" % str(j.id)] = str(j.twist)
	var now := float(g.S.facing)
	var spin := absf(wrapf(now - face, -PI, PI)) / maxf(dt, 0.001)
	face = now
	var hp: float = g.combat.flag_hp()
	var knock := clampf((hull - hp) / maxf(1.0, g.combat.flag_max()), 0.0, 1.0) if hull >= 0.0 else 0.0
	hull = hp
	if CargoFx.special.is_empty():
		return
	var flying: bool = not g.scenes.in_mode() and not g.merchant.docked() and not g.lightspeed.busy() and not g.gates.busy() and not g.combat.flag_down()
	for j in carried():
		var c := float(j.get("care", 0.0))
		match str(j.twist):
			"hot":
				j.knock = float(j.get("knock", 0.0)) + knock * HOT_KNOCK
				c = clampf(1.0 - time_left(j) / limit(j), 0.0, 1.0)
			"live":
				var pull := spin * Vector2(g.S.velocity).length() if flying and not g.ship.cruising() else 0.0
				c += clampf(pull - CALM, 0.0, 400.0) * FEAR * dt + knock * 1.5 - SETTLE * dt
				if c > SORE and flying:
					j.harm = minf(1.0 - LEAST, float(j.get("harm", 0.0)) + HURT * dt)
			"core":
				c += (HEAT if flying and g.ship.boost else -COOL) * dt + knock * 0.8
		j.care = clampf(c, 0.0, 1.0)
		_warn(j)
		if str(j.twist) == "core" and c >= 1.0:
			_dump(j)

func _warn(j: Dictionary):
	var id := int(j.id)
	var line := 0.85 if str(j.twist) == "hot" else 0.7
	if float(j.care) < line - 0.2:
		told.erase(id)
	elif float(j.care) > line and not told.has(id):
		told[id] = true
		if not g.smoke:
			g.notify("%s: %s" % [KINDS[j.twist].name, KINDS[j.twist].bad], BAD)
			g.audio.play("overheat", Vector2.ZERO, -4.0)

## Unstable ore whose time is out (merchant.step_jobs).
func blow(j: Dictionary):
	g.merchant.fail(j, "the unstable ore blew up in your hold")
	if g.scenes.in_mode() or g.merchant.docked() or g.combat.flag_down():
		return          # the dock crew got it off in time
	g.damage.spread.slips.add("cargo", 1.0)
	g.combat.hit_player(g.combat.flag_max() * BLAST, "", g.S.player - Vector2.from_angle(float(g.S.facing)) * 20.0)

func _dump(j: Dictionary):
	g.merchant.fail(j, "the reactor cores overheated and went out of the airlock")
	g.damage.spread.slips.add("cargo", 1.0)
	g.combat.hit_player(g.combat.flag_max() * LEAK, "", g.S.player - Vector2.from_angle(float(g.S.facing)) * 20.0)
