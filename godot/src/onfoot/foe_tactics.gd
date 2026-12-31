extends RefCounted
## How soldiers fight you on foot. One per on-foot scene (derelict.gd, and
## surface.gd, prison.gd and warbase_raid.gd through it) as scene.tactics;
## derelict.gd step_enemy() hands over every trooper and shield heavy that is
## in a fight (snipers, drones, turrets and husks have their own steps there).
##  * They shoot the gun they hold (GUNS): bursts, sprays, buckshot, a long
##    rattle. Damage a second is the same as one round at a time was, so a
##    crew's own numbers in ground.gd FOES still say how hard it hits.
##  * Magazines run out: a reload is your moment.
##  * One keeps your head down (pin()) while another swings round the side.
##  * Badly hurt, they fall back to cover once.
##  * Your rounds cracking past someone in cover keep him down for a moment
##    (scare()), so covering fire works for you too.
##  * They tell each other, out loud: shout() puts it over their heads, so you
##    can hear a flank coming.
## Easy sites (tier 1) don't pin you and seldom flank.
## The site's own dice decide, so a seed plays out the same.

## n: rounds a burst, gap: s between them, wide: times the tier's aim wobble,
## mag: rounds before a reload, load: s it takes, pellets, near: share of the
## crew's range it is used at.
const GUNS := {
	"pistol": {"n": 1, "gap": 0.0, "wide": 0.9, "mag": 10, "load": 1.5, "shot": "tracer"},
	"machpistol": {"n": 3, "gap": 0.07, "wide": 1.15, "mag": 18, "load": 1.6, "shot": "needle"},
	"smg": {"n": 5, "gap": 0.07, "wide": 1.3, "mag": 25, "load": 1.8, "shot": "needle"},
	"rifle": {"n": 3, "gap": 0.1, "wide": 1.0, "mag": 21, "load": 2.0, "shot": "tracer"},
	"shotgun": {"n": 1, "gap": 0.0, "wide": 1.5, "mag": 5, "load": 2.4, "shot": "pellet", "pellets": 5, "near": 0.8},
	# the named bosses' own (bosses.gd)
	"leech": {"n": 8, "gap": 0.07, "wide": 1.3, "mag": 40, "load": 2.2, "shot": "needle"},
	"arc9": {"n": 1, "gap": 0.0, "wide": 0.45, "mag": 4, "load": 2.6, "shot": "beam"},
	"scatterhawk": {"n": 1, "gap": 0.0, "wide": 1.5, "mag": 8, "load": 2.6, "shot": "pellet", "pellets": 6},
	"caromel": {"n": 3, "gap": 0.14, "wide": 0.8, "mag": 14, "load": 1.4, "shot": "tracer", "bounce": 2},
	"energy": {"n": 2, "gap": 0.22, "wide": 0.7, "mag": 10, "load": 2.4, "shot": "plasma"},
	"lastrites": {"n": 1, "gap": 0.0, "wide": 0.55, "mag": 6, "load": 2.6, "shot": "slug"},
	"turncoat": {"n": 1, "gap": 0.0, "wide": 0.8, "mag": 5, "load": 2.4, "shot": "saw", "bounce": 3},
	"hushmoney": {"n": 2, "gap": 0.16, "wide": 0.7, "mag": 12, "load": 1.2, "shot": "needle"},
	"clearday": {"n": 1, "gap": 0.0, "wide": 0.3, "mag": 4, "load": 2.8, "shot": "beam"},
	"firefly": {"n": 6, "gap": 0.08, "wide": 1.2, "mag": 48, "load": 1.4, "shot": "spine"},
	"bitterroot": {"n": 2, "gap": 0.2, "wide": 0.9, "mag": 10, "load": 1.4, "shot": "glob"},
	"lullaby": {"n": 7, "gap": 0.12, "wide": 1.4, "mag": 70, "load": 2.4, "shot": "glob"},
	"vh_spine": {"n": 4, "gap": 0.12, "wide": 1.0, "mag": 20, "load": 2.0, "shot": "bone"},      # grown, not made (brood.gd)
	"lmg": {"n": 9, "gap": 0.085, "wide": 1.45, "mag": 45, "load": 3.2, "shot": "tracer"},
}
const BUSY := 0.88               # share of a fight spent not reloading: the bursts make up for it
## Teamwork makes them more dangerous, so their aim is wider to match, most on
## the easy sites (by tier; measured with tools/foot_sweep.sh).
const EASE := [1.0, 1.35, 1.3, 1.15, 1.2, 1.15]
const PIN_T := [2.2, 3.4]        # how long one holds you down after losing sight of you
const PIN_REST := 5.0            # s before anyone does it again
const PIN_TIER := 2
const STAND_R := 185.0           # how near a marcher (field_jobs.gd) comes to what it shoots at
const HURT := 0.35               # health left when they fall back
const BACK_T := 3.5
const SCARE_R := 24.0            # your round this close to a man in cover
const SCARE_T := 0.8
const SCARE_REST := 2.6
const CALL_T := 1.5
const CALL_GAP := 3.2
const CALL_R := 420.0

const LINES := {
	"spot": ["Contact!", "There!", "Got eyes on them!", "Weapons up!"],
	"flank": ["Going round!", "Taking the side!", "I'm flanking!"],
	"pin": ["Keep them down!", "Covering!", "Hold them there!"],
	"load": ["Reloading!", "I'm out, cover me!", "Changing mags!"],
	"back": ["I'm hit, falling back!", "Pulling back!", "Need cover!"],
	"down": ["Man down!", "We lost one!", "They got one of us!"],
	"scared": ["Taking fire!", "Stay down!", "Can't move!"],
	"nade": ["Grenade out!", "Flush them out!"],
}

var s                            # the scene
var pinner = null                # who is holding you down
var pin_rest := 0.0
var calls: Array = []            # {e, line, t}: over their heads
var call_t := -99.0

func _init(scene):
	s = scene

func step(dt: float):
	pin_rest = maxf(0.0, pin_rest - dt)
	if pinner != null and (pinner.dead or float(pinner.get("pin", 0.0)) <= 0.0 or float(pinner.get("stagger", 0.0)) > 0.0 or pinner.get("surrendered", false)):
		pinner.pin = 0.0
		pinner = null
	calls = calls.filter(func(c): return s.t - float(c.t) < float(c.get("long", CALL_T)) and not c.e.dead)

# ------------------------------------------------------------- one soldier

## Their turn in a fight. tg: who they can see ({} = nobody).
func act(e: Dictionary, tg: Dictionary, sp: float, dt: float):
	var heavy := str(e.role) == "heavy"
	var see := not tg.is_empty()
	var tp: Vector2 = tg.p if see else s.quarry(e)
	var d: Vector2 = tp - e.p
	var fresh := not e.has("seen_t")
	if see:
		if fresh:
			shout(e, "spot")
		e.seen_t = s.t
		e.seen_p = tp
	e.scared = maxf(0.0, float(e.get("scared", 0.0)) - dt)
	e.scare_rest = maxf(0.0, float(e.get("scare_rest", 0.0)) - dt)
	_reloading(e, dt)
	if float(e.scared) > 0.0:
		e.volley = 0
		if see:
			e.face = d.angle()
		return                       # head down behind the cover
	e.flank = float(e.flank) - dt
	e.back = maxf(0.0, float(e.get("back", 0.0)) - dt)
	if heavy:
		# push straight at you behind the shield
		if see:
			e.to = tp - d.normalized() * 100.0 if d.length() > 110.0 else e.p
	elif not e.has("ran") and not e.boss and float(e.hp) < float(e.max_hp) * HURT:
		e.ran = true
		e.back = BACK_T
		e.volley = 0
		e.to = back_spot(e)
		shout(e, "back")
	elif float(e.back) > 0.0:
		pass                         # on the way to safety
	elif float(e.get("load", 0.0)) > 0.0:
		pass
	elif float(e.flank) <= 0.0 or e.to.distance_to(e.p) < 4.0 and not see and float(e.get("pin", 0.0)) <= 0.0:
		_place(e)
	if float(e.back) > 0.0:
		sp *= 1.25
	_shoot(e, tg, d, heavy, dt)
	if e.has("march") and (not see or tg.has("beast")):
		# here for the place, not for you: on to it, and stop where the gun reaches
		e.to = e.p if see and d.length() < STAND_R else s.quarry(e)
	elif not see and float(e.get("pin", 0.0)) > 0.0:
		e.to = e.p                   # stands his ground and keeps firing
	elif not see and float(e.back) <= 0.0:
		if e.get("hunt", false):
			e.to = s.player.p          # wave attackers hunt you down the corridors
		elif e.has("goal"):
			e.to = e.goal if e.p.distance_to(e.goal) > 40.0 or e.has("post") else s.player.p     # a rival crew heads for the prize
		else:
			e.to = s.wits.mark(e) if e.to.distance_to(e.p) < 6.0 else e.to
	s.chase(e, e.to, sp, dt, see)
	if see:
		e.face = s.turn_slow(float(e.face), d.angle(), dt) if heavy else d.angle()
	elif float(e.get("pin", 0.0)) > 0.0:
		e.face = ((e.seen_p as Vector2) - e.p).angle()

## A new place to fight from: behind cover, or round your side when a mate
## has you busy (and now and then anyway).
func _place(e: Dictionary):
	e.flank = s.rng.randf_range(5.0, 9.0)
	var tier: int = s.tier_n()
	var odds := 0.2 if tier <= 1 else 0.35
	if pinner != null and pinner != e and tier >= PIN_TIER:
		odds = 0.8
	if _flanking(e) >= (1 if tier <= 2 else 2):
		odds = 0.0
	if s.rng.randf() < odds:
		e.to = s.flank_spot(e)
		e.side_t = s.t
		shout(e, "flank")
	else:
		e.to = s.cover_spot(e)

func _flanking(but: Dictionary) -> int:
	var n := 0
	for o in s.enemies:
		if o != but and not o.dead and s.t - float(o.get("side_t", -99.0)) < 5.0:
			n += 1
	return n

## Cover further from you than where they stand, else straight away from you.
func back_spot(e: Dictionary) -> Vector2:
	var me: Vector2 = s.player.p
	var now: float = e.p.distance_to(me)
	var best := Vector2.INF
	var bd := 260.0
	for c in s.covers:
		var cc: Vector2 = c.get_center()
		var dd: float = cc.distance_to(e.p)
		if dd >= bd or cc.distance_to(me) < now + 10.0:
			continue
		var spot: Vector2 = cc + (cc - me).normalized() * (maxf(c.size.x, c.size.y) * 0.5 + 12.0)
		if not s.blocked(spot, 6.0) and not taken(e, spot) and s.los(e.p, spot):
			bd = dd
			best = spot
	if best != Vector2.INF:
		return best
	for l in [90.0, 60.0, 35.0]:
		for turn in [0.0, 0.6, -0.6, 1.2, -1.2]:
			var q: Vector2 = e.p + (e.p - me).normalized().rotated(turn) * l
			if not s.blocked(q, 6.0) and s.los(e.p, q):
				return q
	return e.p                       # nowhere to go: he fights where he stands

## Has someone else already picked this place?
func taken(e: Dictionary, spot: Vector2) -> bool:
	for o in s.enemies:
		if not is_same(o, e) and not o.dead and str(o.state) == "fight" and (o.to as Vector2).distance_to(spot) < 16.0:
			return true
	return false

# ------------------------------------------------------------- their guns

func gun_of(e: Dictionary) -> Dictionary:
	return GUNS.get(s.feel.kin(s.feel.foe_gun(e)), GUNS.pistol)

func _reloading(e: Dictionary, dt: float):
	if float(e.get("load", 0.0)) <= 0.0:
		return
	e.load = float(e.load) - dt
	e.kick = 0.8                   # the gun pulled in while they work on it
	if float(e.load) <= 0.0:
		e.mag = int(gun_of(e).mag)

func _shoot(e: Dictionary, tg: Dictionary, d: Vector2, heavy: bool, dt: float):
	if float(e.get("load", 0.0)) > 0.0:
		return
	var gd: Dictionary = gun_of(e)
	var see := not tg.is_empty()
	if int(e.get("volley", 0)) > 0:
		e.volley_t = float(e.volley_t) - dt
		if float(e.volley_t) > 0.0:
			return
		var at: Vector2 = tg.p if see else e.get("seen_p", s.player.p)
		if see or float(e.get("pin", 0.0)) > 0.0:
			e.volley = int(e.volley) - 1
			e.volley_t = float(gd.gap)
			_round(e, at, gd, see)
		else:
			e.volley = 0             # lost you: he lets go
		return
	if float(e.cool) > 0.0:
		return
	var rate := float(e.get("rate", s.foe.rate))
	if see:
		var r := float(e.get("range", s.foe.range)) * float(gd.get("near", 1.0))
		if d.length() >= r or heavy and absf(angle_difference(float(e.face), d.angle())) >= 0.5:
			return
		if not heavy:
			e.face = d.angle()
		_burst(e, gd, rate)
		_round(e, tg.p, gd, true)
		s.maybe_foe_nade(e, tg.p)
	elif _may_pin(e):
		if float(e.get("pin", 0.0)) <= 0.0:
			e.pin = s.rng.randf_range(float(PIN_T[0]), float(PIN_T[1]))
			pinner = e
			pin_rest = float(e.pin) + PIN_REST
			shout(e, "pin")
		_burst(e, gd, rate)
		_round(e, e.seen_p, gd, false)

## Set the rest of a burst going, and the wait after it: the same number of
## rounds a second as firing them one by one.
func _burst(e: Dictionary, gd: Dictionary, rate: float):
	e.volley = int(gd.n) - 1
	e.volley_t = float(gd.gap)
	var each := 1.0 if not gd.has("pellets") else 2.0        # buckshot: twice the punch, half as often
	e.cool = float(gd.n) * each / rate * BUSY * s.rng.randf_range(0.8, 1.4)

func _round(e: Dictionary, at: Vector2, gd: Dictionary, see: bool):
	var a0: float = (at - e.p).angle()
	var wob := float(s.td().spread) * float(gd.wide) * float(EASE[clampi(s.tier_n(), 0, 5)]) * (1.0 if see else 1.5)
	var pel := int(gd.get("pellets", 1))
	var a := a0
	var life: float = float(e.get("range", s.foe.range)) / (s.BULLET_SPEED * 0.6)
	var col := Color("#ff5a3a")
	for k in range(pel):
		a = a0 + s.rng.randf_range(-wob, wob)
		var bl := {"p": e.p + Vector2.from_angle(a) * 12.0, "v": Vector2.from_angle(a) * s.BULLET_SPEED * 0.6, "dmg": float(e.dmg) * (2.0 / pel if pel > 1 else 1.0), "player": false,
			"life": life, "col": col, "shot": str(gd.shot)}
		if str(gd.shot) == "bone":
			bl.gun = "vh_spine"                    # its own round and hit (gun_fx.gd)
		if gd.has("bounce"):
			bl.bounce = int(gd.bounce)
		if not s.twist.get("rivals", []).is_empty():
			bl.rv = bool(e.get("rival", false))     # it can hit the other side (site_twist.gd)
			bl.from = e.p
		s.bullets.append(bl)
	s.feel.other_shot(e, a, s.feel.foe_gun(e), col)
	e.mag = int(e.get("mag", gd.mag)) - 1
	if int(e.mag) <= 0:
		e.load = float(gd.load)
		e.volley = 0
		if str(e.get("gun", "")) != "vh_spine":
			s.acts.bit("mag", e.p, 14.0, Vector2.from_angle(a + 1.4) * 16.0, 6.0, 2.4)
		shout(e, "load")
		if str(e.role) != "heavy" and float(e.get("back", 0.0)) <= 0.0:   # one falling back keeps going
			e.to = s.cover_spot(e)

## May this one keep you down where they last saw you?
func _may_pin(e: Dictionary) -> bool:
	if float(e.get("pin", 0.0)) > 0.0:
		return true
	return s.tier_n() >= PIN_TIER and pinner == null and pin_rest <= 0.0 and str(e.role) == "" and float(e.get("back", 0.0)) <= 0.0 \
		and e.has("seen_p") and s.t - float(e.get("seen_t", -99.0)) < 1.5 and not s.dead and not e.get("hunt", false) and s.los(e.p, e.seen_p) and _mates(e) > 0

func _mates(e: Dictionary) -> int:
	var n := 0
	for o in s.enemies:
		if not is_same(o, e) and not o.dead and str(o.state) == "fight" and str(o.get("role", "")) != "turret" and o.p.distance_to(e.p) < 320.0:
			n += 1
	return n

# ------------------------------------------------------------- your fire

## One of your rounds went from a to b without hitting: whoever is behind
## cover beside it ducks.
func scare(a: Vector2, b: Vector2):
	for e in s.enemies:
		if e.dead or str(e.state) != "fight" or str(e.get("role", "?")) != "" or e.boss or float(e.get("scare_rest", 0.0)) > 0.0 or float(e.get("rate", s.foe.rate)) <= 0.0:
			continue
		if e.get("surrendered", false) or (Geometry2D.get_closest_point_to_segment(e.p, a, b) as Vector2).distance_to(e.p) > SCARE_R or s.cover_mult(e.p, s.player.p) >= 1.0:
			continue
		e.scared = SCARE_T
		e.scare_rest = SCARE_REST
		e.pin = 0.0
		if s.rng.randf() < 0.4:
			shout(e, "scared")

## One of them died: the nearest who saw it says so.
func lost(e: Dictionary):
	for o in s.enemies:
		if not o.dead and str(o.state) == "fight" and o.p.distance_to(e.p) < 260.0:
			shout(o, "down")
			return

# ------------------------------------------------------------- what they say

func shout(e: Dictionary, what: String):
	if s.t - call_t < CALL_GAP or str(e.get("role", "")) in ["drone", "turret"] or float(e.get("rate", s.foe.rate)) <= 0.0 or e.p.distance_to(s.player.p) > CALL_R or s.dead:
		return
	if str(e.get("brood", "")) != "":
		s.brood.hiss(e)
		return
	if e.has("line"):
		if e.get("spoke", false):
			return                   # a named boss says one thing, once (bosses.gd)
		e.spoke = true
		e.quiet_t = s.t + CALL_T         # their name makes way for it
	call_t = s.t
	var l: Array = LINES[what]
	calls = [{"e": e, "line": str(e.line) if e.has("line") else str(l[int(s.t * 7.0 + float(e.get("n", 0))) % l.size()]), "t": s.t}]
	s.feel.sound("radio_crackle", s.feel.far_db(e.p, -14.0))

func draw_hud(ci: CanvasItem):
	if calls.is_empty() or s.g == null or s.g.ui == null:
		return
	var f: Font = s.g.ui.ui_bold if s.g.ui.get("ui_bold") != null else ThemeDB.fallback_font
	var vs: Vector2 = ci.get_viewport_rect().size
	var sc := clampf(vs.y / 900.0, 0.8, 1.6)
	var fs := int(13 * sc)
	for c in calls:
		var e: Dictionary = c.e
		if not s.visible_at(e.p, 0.0):
			continue
		var u: float = s.t - float(c.t)
		var k := clampf(minf(u / 0.1, (float(c.get("long", CALL_T)) - u) / 0.25), 0.0, 1.0)
		var up: Vector2 = e.p - Vector2(0, (s.ground_lift(e.p) + 46.0) * s.vox.view_tan)
		var tip: Vector2 = s.world.position + up * s.world.scale
		var sz := f.get_string_size(str(c.line), HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var box := Rect2((tip - Vector2(sz.x * 0.5 + 8.0 * sc, sz.y + 10.0 * sc)).round(), sz + Vector2(16.0, 6.0) * sc)
		ci.draw_rect(box, Color(0.025, 0.045, 0.07, 0.88 * k))
		ci.draw_rect(Rect2(box.position, Vector2(box.size.x, 2.0)), Color(c.get("col", Color(1.0, 0.35, 0.28)), 0.9 * k))
		ci.draw_string(f, box.position + Vector2(8.0 * sc, 3.0 * sc + f.get_ascent(fs)), str(c.line), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.94, 0.92, k))
