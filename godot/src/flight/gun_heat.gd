extends RefCounted
## Guns heat up as they fire, yours and theirs. Reached as g.gheat. Nothing is
## saved.
##
##  * Yours: every round adds heat (ship_guns.fire() calls shot()). Hold the
##    trigger for HOT_T and they overheat: no fire until they have vented down
##    to READY. Let go sooner and they cool in between; better cooling on the
##    ship does it faster. The mining laser's heat (ship.power) is its own,
##    the HEAT gauge shows whichever is higher (frac()).
##  * Theirs: a ship that has fired for FOE_T vents for VENT_T. It can't
##    shoot, steams, breaks off its run and takes HURT times the damage: your
##    opening. dogfight.enemy_shot() asks foe_shot(), combat.player_damage()
##    hurt().
##  * The ships of a fleet battle's line heat up the same way: fighters by
##    foe_shot(), the big ships' heavy guns a salvo at a time (salvo()).
##  * Deep space bosses' broadsides (deep.battery) don't use it.

const HOT_T := 7.0               # s of steady fire from cold
const COOL_T := 3.2              # s from full to cold with ordinary cooling
const REST := 0.3                # s after the last round before they cool
const READY := 0.3               # overheated guns fire again at this
const OD_K := 0.8                # Overdrive: heat a round
const GUN_K := 1.2               # your rounds hit this much harder, for the time they rest
const KIND := {"laser": 1.0, "cannon": 0.85, "scatter": 1.15, "rail": 0.8, "distort": 1.0}
const FOE_T := {"small": 1.5, "light": 1.8, "medium": 2.6, "heavy": 4.0, "capital": 5.0}      # s of its own fire
const VENT_T := {"small": 2.4, "light": 2.6, "medium": 2.8, "heavy": 2.6, "capital": 2.4}
const HURT := 1.35
const PUFF_T := 1.0
const MAX_PUFFS := 40
const MAX_GLOWS := 6             # venting ships that light up what is round them
const EMBER := Color("#ff7a2e")
const STEAM := Color("#b9cdd8")

var g
var heat := 0.0                  # your guns, 0..1
var locked := false              # overheated: venting down to READY
var rest := 0.0
var foes := {}                   # warship id -> {s, h, vent, rest}
var puffs: Array = []            # {p, v, t, r}
var gap := 0.0
var stats := {"over": 0, "vents": 0}
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	clear()

func clear():
	rng.seed = 6207
	heat = 0.0
	locked = false
	foes.clear()
	puffs.clear()

# ------------------------------------------------------------------- yours

## One round of a gun of type k: cad its seconds a round, share its part of the fit.
func shot(k: String, cad: float, share: float):
	if g.ults.surging():
		return
	heat += cad / HOT_T * share * float(KIND.get(k, 1.0)) * (OD_K if g.abilities.od_t > 0.0 else 1.0)
	rest = REST
	if heat >= 1.0 and not locked:
		heat = 1.0
		locked = true
		stats.over = int(stats.over) + 1
		if not g.smoke:
			g.audio.play("overheat", g.S.player)

## Overdrive starts on cold guns (abilities.gd).
func flush():
	heat = 0.0
	locked = false

func cool_k() -> float:
	return clampf(pow(maxf(1.0, float(g.ship.st.get("cool", 7.5))) / 7.5, 0.3), 0.9, 1.8)

## What the HEAT gauge and your ship's radiators show: guns or mining laser.
func frac() -> float:
	return maxf(heat, clampf(float(g.S.get("heat", 0.0)) / maxf(1.0, float(g.ship.st.get("heat_cap", 1.0))), 0.0, 1.0))

# ------------------------------------------------------------------ theirs

func venting(s: Dictionary) -> bool:
	var e = foes.get(int(s.get("id", -1)))
	return e != null and float(e.vent) > 0.0

## Its guns rest for t s whatever it has fired (space_boss.gd).
func vent(s: Dictionary, t: float):
	var e: Dictionary = foes.get(int(s.id), {"s": s, "h": 0.0, "vent": 0.0, "rest": 0.0})
	e.vent = maxf(float(e.vent), t)
	e.h = 0.0
	foes[int(s.id)] = e

func hurt(s: Dictionary) -> float:
	return HURT if venting(s) else 1.0

## Ship s fires a round (cad: its share of a second's fire). False: too hot.
func foe_shot(s: Dictionary, cad: float) -> bool:
	return _warm(s, cad / float(FOE_T.get(g.dogfight.size_of(s), 4.0)), 1.0)

## A big ship of a fleet's line fires its heavy guns (battle_moves.volley): up by
## `share` of what they stand, and no cooling for `hold` s.
func salvo(s: Dictionary, share: float, hold: float) -> bool:
	return _warm(s, share, hold)

func _warm(s: Dictionary, add: float, hold: float) -> bool:
	var id := int(s.get("id", -1))
	var e = foes.get(id)
	if e == null:
		e = {"s": s, "h": 0.0, "vent": 0.0, "rest": 0.0}
		foes[id] = e
	if float(e.vent) > 0.0:
		return false
	var sz: String = g.dogfight.size_of(s)
	e.h = float(e.h) + add
	e.rest = hold
	if float(e.h) >= 1.0:
		e.h = 0.0
		e.vent = float(VENT_T.get(sz, 2.5))
		stats.vents = int(stats.vents) + 1
		if not g.smoke:
			g.audio.play("overheat", s.p, -8.0)
	return true

# -------------------------------------------------------------------- step

func step(dt: float):
	rest = maxf(0.0, rest - dt)
	if locked or rest <= 0.0:
		heat = maxf(0.0, heat - dt / COOL_T * cool_k())
	if locked and heat <= READY:
		locked = false
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	for id in foes.keys():
		var e: Dictionary = foes[id]
		if g.combat.find(w, id).is_empty():
			foes.erase(id)
			continue
		e.vent = maxf(0.0, float(e.vent) - dt)
		e.rest = maxf(0.0, float(e.rest) - dt)
		if float(e.rest) <= 0.0:
			e.h = maxf(0.0, float(e.h) - dt * 0.3)
	gap -= dt
	if gap <= 0.0 and not g.smoke:
		gap = 0.09
		if locked:
			var tips := barrels()
			if not tips.is_empty():
				_puff(tips[rng.randi() % tips.size()], g.S.velocity, 5.0)
		for id in foes:
			var e: Dictionary = foes[id]
			if float(e.vent) > 0.0 and not e.s.get("disabled", false) and g.drawer.visible(e.s.p, 60.0) and not g.foeab.hidden(e.s):
				var h: Vector2 = g.dogfight.half(e.s)
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var out := Vector2(0, side).rotated(float(e.s.a))
				_puff(e.s.p + Vector2(rng.randf_range(-0.5, 0.2) * h.x, side * h.y * 0.8).rotated(float(e.s.a)), g.dogfight.vel(e.s) * 0.5 + out * 40.0, clampf(h.y * 0.3, 4.0, 12.0))
	for p in puffs:
		p.t = float(p.t) + dt
		p.p += (p.v as Vector2) * dt
	puffs = puffs.filter(func(p): return float(p.t) < PUFF_T)

func _puff(p: Vector2, v: Vector2, r: float):
	if puffs.size() < MAX_PUFFS:
		puffs.append({"p": p, "v": v + Vector2.from_angle(rng.randf() * TAU) * 8.0, "t": 0.0, "r": r})

## The mouths of your guns.
func barrels() -> Array:
	var out: Array = []
	for i in range(g.sguns.hardpoints().size()):
		out.append_array(g.vworld.fit.tips("fit_gun", i))
	return out if not out.is_empty() else [g.S.player + Vector2.from_angle(float(g.S.facing)) * 14.0]

# ----------------------------------------------------------------- drawing

## How warm a venting ship's hull glows (combat_view.gd: its heat flash).
## Your own guns glow by way of hull_fit.gd.
func glow(s: Dictionary) -> float:
	return 0.24 + 0.12 * sin(g.time * 8.0) if venting(s) else 0.0

## Steam: jets out of both sides, and what drifts off them.
func draw_voxel(v):
	for p in puffs:
		if g.drawer.visible(p.p, 40.0):
			var u := float(p.t) / PUFF_T
			v.put("vx_fx_puff_0", p.p, float(p.p.x), float(p.r) * (0.35 + 0.5 * u) * (1.0 - u) / 8.0, v.energy(STEAM, 0.0), 10.0, p.p.y + 30.0)
	if locked:
		for q in barrels():
			_jet(v, q, float(g.S.facing) + (2.2 if g.time * 3.0 - floorf(g.time * 3.0) < 0.5 else -2.2), 0.55)
	var glows := 0
	for id in foes:
		var e: Dictionary = foes[id]
		if float(e.vent) > 0.0 and g.drawer.visible(e.s.p, 60.0) and not g.foeab.hidden(e.s):
			var h: Vector2 = g.dogfight.half(e.s)
			var a := float(e.s.a)
			for y in [-1.0, 1.0]:
				_jet(v, e.s.p + Vector2(-0.1 * h.x, h.y * 0.75 * y).rotated(a), a + y * 1.9, clampf(h.y / 34.0, 0.35, 1.2))
			glows += 1
			if glows <= MAX_GLOWS:
				v.add_light(e.s.p, 16.0, 40.0 + h.x, EMBER, 0.8)

func _jet(v, p: Vector2, a: float, sc: float):
	v.put("vx_fx_vent_%d" % (2 + posmod(int(g.time * 14.0 + p.x), 3)), p, a, sc, Color(0, 0, 0, 1), 11.0, p.y + 40.0)
