extends RefCounted
## Mid-space drop-offs. Reached as g.drops.
##
## A smuggling run (merchant.gd job, twist "smuggle") that ends at a mark in
## empty space instead of a station. The job carries `drop`:
##   {wi, p, st, how, sig, code, wait, t, dark, moved, ship, from, ...}
##
## At the mark you stop and cut your lights (E). Dark, you are scanned from much
## closer (pilot.signature() asks sig_k()), until you fly off or boost. After
## `wait` seconds in the dark a ship comes and blinks its lamp. The contract
## names the number of blinks agreed (`sig`); this ship blinks `code` times.
## Blink back (E) and it comes alongside, takes the crates and pays.
##
## how: "clean"   the buyer
##      "patrol"  a police ship crosses first. Stay dark and it flies past; lit,
##                contraband.gd scans you like anywhere else
##      "crew"    somebody who wants the load for nothing. Mostly they blink the
##                wrong number: leave them unanswered and dark and they give up.
##                Some know the number. The buyer comes when they are dealt with
## Fly off in the middle of it and the buyer names a new place, MOVES times.
##
## st: go (on your way), here (at the mark, lit), wait (dark), come, signal,
## swap, fight. Ships carry `drop` = the job's id; `drop_go` = on its way out.
## Offers: merchant.offers() at any dock once the Black Market is open.
## Save (stores "drops"): {done, cool}. Tests group `drops`; stills tools/drop_shot.gd.

const Tiers := preload("res://src/careers/tiers.gd")
const COL := Color("#c79bff")
const HARD := Color("#ff6a5a")
const GOOD := Color("#8fe07a")
const LAMP := Color("#ffe9b8")

const OFFERS := 2
const COOL := 240.0              # s before a station has new ones
const BURNED := 1200.0           # ... after you robbed a buyer
const PAY := 1.15                # over a run of the same risk to a station
const LEAST_RISK := 0.15
const SORRY := 1.25              # the buyer pays more after you fought for the load
const MOVES := 2
const EDGE := [1000.0, 2600.0]   # how far past the belt a mark can be
const R := 280.0                 # at the mark
const STILL := 45.0              # slower than this to cut the lights
const DRIFT := 90.0              # faster than this lights them again
const DARK_SIG := 0.35
const WAIT := [14.0, 22.0]
const PATROL := 0.22
const CREW := 0.2
const KNOWS := 0.35              # crews from Hard work up who blink the right number
const FAR := 1500.0
const LEAD := 420.0              # where a ship stops to blink
const SIDE := 100.0              # and the gap it leaves to your hull
const FLY_V := 230.0
const PATROL_V := 200.0
const PATROL_OFF := 245.0        # how far from you a patrol passes
const PATIENCE := 26.0           # s the buyer blinks for
const DOUBT := 13.0              # s a crew does
const SPOOK := 950.0             # further than this and it is off
const LOSE := 2600.0
const SWAP_T := 7.0
const BLINK := 0.7
const GAP := 1.8

const SCAN := {"come": "Scanner: a ship has jumped in. Watch its lamp and count", "patrol": "Scanner: police ship coming across. Stay dark and keep off the throttle",
	"past": "Scanner: the police ship is gone. Sit tight"}
const SAY := {
	"swap": ["That's the one. Hold still, we're coming alongside.", "Good count. Open your hold."],
	"paid": ["All here. Never seen you.", "Pleasure. Give it a minute before you light up."],
	"sorry": ["We saw the fireworks. Something extra for the trouble."],
	"trap": ["Thanks for bringing it all this way. We'll take it from here.", "Wrong ship, friend. Leave the crates and you can float home."],
	"doubt": ["Nobody here. Told you it was a bad tip."],
	"blind": ["I can see you sitting there. Light them up!"],
	"off": ["Too hot. Not here. I'm sending you another place."],
	"shot": ["Are you out of your mind? We had a deal!"]}

var g
var store_key := "drops"
var rng := RandomNumberGenerator.new()
var shade := 0.0                 # how dark it looks with your lights off, 0..1 (dens.gd gloom())

func _init(game):
	g = game
	rng.seed = 7741

func store_default() -> Dictionary:
	return {"done": 0, "cool": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func jobs() -> Array:
	return (g.merchant.st().jobs as Array).filter(func(j): return j.has("drop"))

func _say(key: String, foe := false):
	var l: Array = SAY[key]
	g.comms.say("Unmarked ship", "NO TRANSPONDER", str(l[rng.randi() % l.size()]), HARD if foe else COL, foe)

func _note(text: String, col := COL):
	if not g.smoke:
		g.notify(text, col)

# ----------------------------------------------------------------- the offers

## merchant.offers(): new drop-offs for the station in system si.
func offers_for(si: int) -> Array:
	var now := float(g.S.play_time)
	if g.bmarket.left() > 0 or now < float(st().cool.get(str(si), -1.0)) or now < float(st().cool.get("all", -1.0)):
		return []
	st().cool[str(si)] = now + COOL
	var out: Array = []
	var worlds: Array = g.jobs.site_worlds().filter(func(w): return fits(int(w)))      # (elsewhere, once anywhere else is open)
	# one you can take now, where there is one
	var mine: Array = worlds.filter(func(w): return Tiers.ship_lock(tier_at(int(w)), g.pay.flying_rank()) == "")
	for i in range(OFFERS):
		var pool: Array = mine if i == 0 and not mine.is_empty() else worlds
		if pool.is_empty():
			break
		var wi := int(pool[rng.randi() % pool.size()])
		if worlds.size() > 1:
			worlds.erase(wi)
		out.append(make(si, wi))
	return out

## The Vharr search every ship: nobody meets there.
func fits(wi: int) -> bool:
	return str(g.authority.key_of(g.db.system_of(wi))) != "swarm"

func tier_at(wi: int) -> int:
	return g.universe.fit_tier(Tiers.for_rank(g.pay.flying_rank()), g.db.system_of(wi))

func make(si: int, wi: int) -> Dictionary:
	var m = g.merchant
	var to: int = g.db.system_of(wi)
	var c: String = g.smuggling.contact_at(si)
	if c != "" and not g.smuggling.met(c):
		c = ""
	var goods: Array = g.smuggling.contact(c).goods if c != "" else m.SMUGGLE_GOODS
	var kk: String = goods[rng.randi() % goods.size()]
	var rr: Dictionary = g.smuggling.route_risk(si, to, kk)
	var tier := tier_at(wi)
	var tr: int = g.smuggling.trust(c) if c != "" else 0
	var n := rng.randi_range(8, 14 + 4 * tier)
	var hops := maxi(0, (rr.path as Array).size() - 1) if to != si else 0
	var risk := maxf(LEAST_RISK, float(rr.risk))
	# the station's own customs never see you
	var checks := int(rr.checks)
	if g.authority.illegal_good(kk, to) and g.authority.customs(to) > 0.0:
		checks = maxi(0, checks - 1)
	var id := int(m.st().next_id)
	m.st().next_id = id + 1
	var o := {"id": id, "from": si, "to": to, "res": kk, "n": n, "twist": "smuggle", "hops": hops, "tier": tier,
		"pay": g.pay.tidy(g.smuggling.run_pay(hops, kk, n, risk, tr) * PAY), "risk": snappedf(risk, 0.01), "checks": checks,
		"drop": {"wi": wi, "p": spot(wi), "st": "go", "how": roll(to, tier), "sig": rng.randi_range(2, 4), "moved": 0, "dark": false, "t": 0.0}}
	if c != "":
		o.contact = c
	_agree(o)
	return o

## What happens there. The first one you ever fly is always clean.
func roll(si: int, tier: int) -> String:
	if int(st().done) <= 0:
		return "clean"
	var x := rng.randf()
	if x < CREW + 0.04 * tier:
		return "crew"
	if g.universe.lawful(si) and x < CREW + 0.04 * tier + PATROL:
		return "patrol"
	return "clean"

## How long the wait is, and how often the next ship will blink.
func _agree(j: Dictionary):
	var d: Dictionary = j.drop
	d.wait = rng.randf_range(WAIT[0], WAIT[1])
	d.half = float(d.wait) * 0.5
	d.code = int(d.sig)
	if str(d.how) == "crew" and not (int(j.tier) >= 2 and rng.randf() < KNOWS):
		d.code = int(d.sig) + (1 if int(d.sig) < 4 and rng.randf() < 0.5 else -1)

## The emptiest place past a world's belt: far from docks, gates and sites.
func spot(wi: int) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	var busy: Array = g.exchange.spots(wi).map(func(p): return Vector2(p))
	for gt in g.gates.of_system(g.db.system_of(wi)):
		if int(gt.wi) == wi:
			busy.append(Vector2(gt.p))
	for s in g.universe.sites(wi):
		busy.append(Vector2(s.p))
	var lm: Dictionary = g.landmarks.of_system(g.db.system_of(wi))
	if int(lm.get("wi", -1)) == wi and lm.has("p"):
		busy.append(Vector2(lm.p))
	for fd in g.junk.fields(wi) + g.legacy.junk_fields(wi):
		busy.append(Vector2(fd.p))
	for j in jobs():
		if int(j.drop.wi) == wi:
			busy.append(Vector2(j.drop.p))
	var best := Vector2.ZERO
	var bd := -1.0
	for i in range(24):
		var p: Vector2 = g.mothers.clear_spot(wi, ((rg.c as Vector2) + Vector2.from_angle(rng.randf() * TAU) * (float(rg.out) + rng.randf_range(EDGE[0], EDGE[1]))).round())
		var d := INF
		for q in busy:
			d = minf(d, p.distance_to(q))
		if p.distance_to(rg.c) > float(rg.out) + g.ship.BORDER_MARGIN - 250.0:
			continue
		if d > bd:
			bd = d
			best = p
	return best if bd >= 0.0 else g.jobs.rim_pos(wi)

# --------------------------------------------------------------------- words

func place(j: Dictionary) -> String:
	return "a mark off %s" % str(g.db.planets[int(j.drop.wi)].name)

func text(j: Dictionary) -> String:
	return "Fly to the mark, stop, and cut your lights. The buyer blinks %d times: only answer that. %s" % [int(j.drop.sig), g.smuggling.run_text(j)]

## What to do now, for the mark on the map and the label at the place.
func label(j: Dictionary) -> String:
	match str(j.drop.st):
		"here":
			return "CUT YOUR LIGHTS"
		"wait":
			return "WAIT IN THE DARK"
		"come":
			return "A SHIP IS COMING"
		"signal":
			return "COUNT THE BLINKS: %d AGREED" % int(j.drop.sig)
		"swap":
			return "HOLD STILL  %d%%" % int(100.0 * float(j.drop.t) / SWAP_T)
		"fight":
			return "KEEP THE LOAD"
	return "DROP-OFF"

func far_from(d: Dictionary) -> float:
	return (g.S.player as Vector2).distance_to(d.p)

# ------------------------------------------------------------------ the dark

## pilot.signature(): how much of you there is to see.
func sig_k() -> float:
	return DARK_SIG if dark() else 1.0

func dark() -> bool:
	for j in g.merchant.st().jobs:
		if j.has("drop") and bool(j.drop.dark) and int(j.drop.wi) == int(g.S.current):
			return true
	return false

## The job whose mark you are at, or {}.
func here() -> Dictionary:
	for j in g.merchant.st().jobs:
		if j.has("drop") and int(j.drop.wi) == int(g.S.current) and str(j.drop.st) != "go":
			return j
	return {}

## The interact key (flight/interact.gd).
func prompt() -> Dictionary:
	var j := here()
	if j.is_empty() or g.combat.flag_down():
		return {}
	var d: Dictionary = j.drop
	match str(d.st):
		"here":
			return {"kind": "drop", "text": "Cut the lights and wait", "short": "LIGHTS", "pos": d.p,
				"held": "" if _slow(STILL) else "Come to a stop first", "run": func(): return cut(j)}
		"signal":
			if not d.has("ans"):
				return {"kind": "drop", "text": "Blink back  (%d agreed)" % int(d.sig), "short": "BLINK", "pos": d.p, "held": "", "run": func(): return answer(j)}
	return {}

func _slow(v: float) -> bool:
	return (g.S.velocity as Vector2).length() < v

func cut(j: Dictionary) -> bool:
	var d: Dictionary = j.drop
	d.dark = true
	d.st = "wait"
	if not g.smoke:
		g.audio.play("tick", Vector2.ZERO)
	return true

## You blink back. Whoever is out there now knows where you are.
func answer(j: Dictionary) -> bool:
	var d: Dictionary = j.drop
	d.ans = float(g.time)
	if str(d.how) == "crew":
		_spring(j, "trap")
	else:
		d.st = "swap"
		d.t = 0.0
		d.dark = false
		_say("swap")
	return true

# ---------------------------------------------------------------------- step

func step(dt: float):
	if g.S.is_empty():
		return
	var wi := int(g.S.current)
	shade = move_toward(shade, 1.0 if dark() else 0.0, dt * 0.9)
	_leaving(wi, dt)
	for j in jobs():
		if int(j.drop.wi) == wi:
			_run(j, wi, dt)
		elif str(j.drop.st) != "go":
			_reset(j)                  # you left the planet in the middle of it

func _run(j: Dictionary, wi: int, dt: float):
	var d: Dictionary = j.drop
	var far: float = (g.S.player as Vector2).distance_to(d.p)
	if g.combat.flag_down():
		return
	if bool(d.dark) and (not _slow(DRIFT) or g.ship.boost):
		d.dark = false
		_note("Your engines light you up", HARD)
	match str(d.st):
		"go":
			if far < R:
				d.st = "here"
		"here":
			if far > R * 1.3:
				d.st = "go"
		"wait":
			_wait(j, wi, far, dt)
		"come", "signal", "swap":
			_meet(j, wi, far, dt)
		"fight":
			_fight(j, wi, far)

func _wait(j: Dictionary, wi: int, far: float, dt: float):
	var d: Dictionary = j.drop
	var pat: Dictionary = g.combat.find(g.S.worlds[wi], int(d.get("pat", -1)))
	if not pat.is_empty() and not pat.has("drop_go"):
		_cross(j, wi, pat, dt)
	if not bool(d.dark):
		d.st = "here" if far < R * 1.3 else "go"
		if not pat.is_empty():
			_send_off(pat, pat.get("way", Vector2.RIGHT))
			d.how = "clean"
		return
	# while a patrol is about, or looking into your hold, nobody comes near
	if g.contraband.scan_t >= 0.0 or (not pat.is_empty() and not pat.has("drop_go")):
		return
	d.wait = float(d.wait) - dt
	if str(d.how) == "patrol" and float(d.wait) < float(d.half):
		_patrol(j, wi)
	elif float(d.wait) <= 0.0:
		_arrive(j, wi)

## A police ship crosses close by. contraband.gd scans you if it sees you.
func _patrol(j: Dictionary, wi: int):
	var d: Dictionary = j.drop
	var way := Vector2.from_angle(rng.randf() * TAU)
	var sov: String = g.galaxy.sovereign(g.db.system_of(wi))
	var s := _ship(j, wi, sov if sov in ["concord", "rust"] else "concord", "corvette", (g.S.player as Vector2) + way.orthogonal() * PATROL_OFF - way * FAR)
	s.police = true
	s.crew = "police"
	s.model = g.watch.MODEL
	s.way = way
	s.a = way.angle()
	d.pat = int(s.id)
	_note(str(SCAN.patrol))

func _cross(j: Dictionary, wi: int, s: Dictionary, dt: float):
	var d: Dictionary = j.drop
	var way: Vector2 = s.way
	s.a = way.angle()
	s.p = (s.p as Vector2) + way * PATROL_V * dt
	if g.contraband.scan_t >= 0.0:
		d.seen = true
	if ((s.p as Vector2) - (g.S.player as Vector2)).dot(way) > FAR * 0.8:
		d.how = "clean"
		_send_off(s, way)
		_note(str(SCAN.past))

func _arrive(j: Dictionary, wi: int):
	var d: Dictionary = j.drop
	var from := Vector2.from_angle(rng.randf() * TAU)
	var tier := int(j.get("tier", 0))
	var s := _ship(j, wi, "rust", ["fighter", "gunship", "corvette", "corvette", "frigate"][clampi(tier, 0, 4)], (d.p as Vector2) + from * FAR)
	g.combat.toughen(s, tier, false)
	s.crew = "pirate"
	s.band = "No transponder"
	s.parley = true                 # nobody shoots at it, and it shoots at nobody
	g.casting.dress(s, g.casting.ship("suspect", ["S", "M"], [int(j.id), int(d.moved)]))
	s.a = (-from).angle()
	d.ship = int(s.id)
	d.st = "come"
	d.t = 0.0
	d.erase("ans")
	g.traffic.flash(wi, s.p, -from, true)
	_note(str(SCAN.come))

func _meet(j: Dictionary, wi: int, far: float, dt: float):
	var d: Dictionary = j.drop
	var s: Dictionary = g.combat.find(g.S.worlds[wi], int(d.ship))
	if s.is_empty() or s.get("disabled", false) or float(s.hp) + float(s.sh) < (g.combat.hp_cap(s) + g.combat.sh_cap(s)) * 0.97:
		if str(d.how) == "crew":
			_spring(j, "blind")        # you shot first
		else:
			_robbed(j, s)
		return
	if far > SPOOK:
		_send_off(s, (s.p as Vector2) - (g.S.player as Vector2))
		_move(j, wi)
		return
	var me: Vector2 = g.S.player
	var off := ((s.p as Vector2) - me).normalized()
	match str(d.st):
		"come":
			if _glide(s, me + off * LEAD, dt):
				d.st = "signal"
				d.t = 0.0
				d.from = float(g.time)
				if not g.smoke:
					g.audio.play("tick", s.p)
		"signal":
			d.t = float(d.t) + dt
			if str(d.how) == "crew":
				if not bool(d.dark) and float(d.t) > 4.0:
					_spring(j, "blind")
				elif float(d.t) > DOUBT:
					_say("doubt", true)
					_send_off(s, off)
					_again(j)
			elif float(d.t) > PATIENCE:
				_send_off(s, off)
				_move(j, wi)
		"swap":
			if not _glide(s, me + off * (SIDE + _hull()), dt):
				return
			s.a = off.orthogonal().angle()
			if not _slow(DRIFT):
				return                 # the crates only cross while you hold still
			if float(d.t) <= 0.0 and g.merchant.contra_have(str(j.res)) < int(j.n):
				_send_off(s, off)
				g.merchant.fail(j, "the load is not aboard any more")
				return
			d.t = float(d.t) + dt
			if float(d.t) >= SWAP_T:
				_paid(j, s, off)

func _paid(j: Dictionary, s: Dictionary, off: Vector2):
	var more := bool(j.drop.get("sorry", false))
	if more:
		j.pay = g.pay.tidy(float(j.pay) * SORRY)
	st().done = int(st().done) + 1
	_say("sorry" if more else "paid")
	_send_off(s, off)
	g.merchant.hand_over(j, int(j.to))

## The real buyer is still to come, for a load you kept.
func _again(j: Dictionary):
	var d: Dictionary = j.drop
	d.how = "clean"
	d.st = "wait" if bool(d.dark) else "here"
	_agree(j)
	d.wait = 9.0
	d.erase("ans")

## They want it for nothing.
func _spring(j: Dictionary, line: String):
	var d: Dictionary = j.drop
	var wi := int(d.wi)
	var tier := int(j.get("tier", 0))
	d.st = "fight"
	d.dark = false
	var lead: Dictionary = g.combat.find(g.S.worlds[wi], int(d.ship))
	var at: Vector2 = lead.p if not lead.is_empty() else (d.p as Vector2) + Vector2(LEAD, 0)
	var a := (at - (g.S.player as Vector2)).angle()
	for i in range(1 + ceili(tier / 2.0)):
		var s := _ship(j, wi, "rust", ["fighter", "gunship", "interceptor"][i % 3], (g.S.player as Vector2) + Vector2.from_angle(a + [0.9, -0.9, PI][i % 3]) * 900.0)
		g.combat.toughen(s, tier, false)
		s.crew = "pirate"
		g.traffic.flash(wi, s.p, ((g.S.player as Vector2) - (s.p as Vector2)).normalized(), true)
	for s in ships(j, wi):
		if str(s.get("crew", "")) == "pirate" and not s.has("drop_go"):
			s.erase("parley")
			s.erase("band")
			s.scripted = false
			s.aggro = true
			s.home = d.p
	_say(line, true)
	g.combat.alert("It's a trap: they want the load", HARD, true, "Not the buyer")

func _fight(j: Dictionary, wi: int, far: float):
	var left := ships(j, wi).filter(func(s): return s.get("aggro", false) and not s.get("disabled", false))
	if left.is_empty():
		_untag(j, wi)
		j.drop.sorry = true
		_note("They're done. The buyer is still out there: go back to the mark")
		_again(j)
		if far > R * 1.3:
			j.drop.st = "go"
	elif far > LOSE:
		_untag(j, wi)
		_move(j, wi)

## You shot at the buyer: the load is yours, and so is the trouble.
func _robbed(j: Dictionary, s: Dictionary):
	st().cool["all"] = float(g.S.play_time) + BURNED
	_say("shot", true)
	if not s.is_empty():
		s.erase("parley")
		s.scripted = false
		s.aggro = true
	_untag(j, int(j.drop.wi))
	g.travel_events.amb.owe({"kind": "drop_theft"})
	g.merchant.fail(j, "you turned on the buyer")

## Not here: the buyer names another place, or has had enough.
func _move(j: Dictionary, wi: int):
	var d: Dictionary = j.drop
	d.moved = int(d.moved) + 1
	if int(d.moved) > MOVES:
		g.merchant.contra_take(str(j.res), int(j.n))
		g.merchant.fail(j, "the buyer gave up on you and had the load collected")
		return
	d.how = "clean"
	d.p = spot(wi)
	_reset(j)
	_say("off")
	_note("A new place for the drop-off is on your map")
	g.marks.invalidate()

func _reset(j: Dictionary):
	var d: Dictionary = j.drop
	_untag(j, int(d.wi))
	d.st = "go"
	d.dark = false
	d.t = 0.0
	for k in ["ans", "ship", "pat"]:
		d.erase(k)
	_agree(j)

# --------------------------------------------------------------------- ships

## Half the length of your own ship.
func _hull() -> float:
	return g.vworld.layer.size_of(g.vworld.hull_name()).x * g.vworld.hull_scale() * 0.5 if g.get("vworld") != null else 40.0

func _ship(j: Dictionary, wi: int, fac: String, cls: String, p: Vector2) -> Dictionary:
	var s: Dictionary = g.combat.spawn(wi, fac, cls, p)
	s.drop = int(j.id)
	s.scripted = true
	return s

func ships(j: Dictionary, wi: int) -> Array:
	return (g.S.worlds[wi].get("warships", []) as Array).filter(func(s): return int(s.get("drop", -1)) == int(j.id))

## Towards a place, slowing as it gets there. True once it is there.
func _glide(s: Dictionary, to: Vector2, dt: float) -> bool:
	var v := to - (s.p as Vector2)
	if v.length() < 14.0:
		return true
	s.a = lerp_angle(float(s.a), v.angle(), minf(1.0, dt * 5.0))
	s.p = (s.p as Vector2) + v.normalized() * minf(v.length(), clampf(v.length() * 1.1, 40.0, FLY_V) * dt)
	return false

func _send_off(s: Dictionary, way: Vector2):
	s.drop_go = way.normalized() if way.length() > 1.0 else Vector2.RIGHT
	s.drop_t = 6.0

## Ships that are done here fly off and jump.
func _leaving(wi: int, dt: float):
	for s in (g.S.worlds[wi].get("warships", []) as Array).duplicate():
		if not s.has("drop"):
			continue
		if not s.has("drop_go"):
			# its job ended some other way (a scan took the load, you died)
			if not g.merchant.st().jobs.any(func(j): return j.has("drop") and int(j.id) == int(s.drop)):
				if s.get("aggro", false):
					s.erase("drop")
				else:
					_send_off(s, (s.p as Vector2) - (g.S.player as Vector2))
			continue
		var way: Vector2 = s.drop_go
		s.a = lerp_angle(float(s.a), way.angle(), minf(1.0, dt * 3.0))
		s.p = (s.p as Vector2) + way * FLY_V * dt
		s.drop_t = float(s.drop_t) - dt
		if float(s.drop_t) <= 0.0:
			g.traffic.flash(wi, s.p, way, false)
			g.S.worlds[wi].warships.erase(s)

## Let go of a job's ships: fighters stay what they are, the rest leave.
func _untag(j: Dictionary, wi: int):
	for s in ships(j, wi):
		if s.get("aggro", false) or s.get("disabled", false):
			s.erase("drop")
		elif not s.has("drop_go"):
			_send_off(s, (s.p as Vector2) - (g.S.player as Vector2))

# ------------------------------------------------------------------- drawing

## Is a lamp that blinks n times and pauses lit at time t?
static func lit(n: int, t: float) -> bool:
	var x := fmod(maxf(0.0, t), n * BLINK + GAP)
	return x < n * BLINK and fmod(x, BLINK) < BLINK * 0.5

## Your own lights, for the voxel layer: 0 when they are off.
func my_lights() -> float:
	return 0.0 if dark() else 1.0

func draw_voxel(v, wi: int):
	var j := here()
	if j.is_empty():
		return
	var d: Dictionary = j.drop
	var me: Vector2 = g.S.player
	var fwd := Vector2.from_angle(float(g.S.facing))
	if not bool(d.dark) and g.vworld.ship_shown():
		v.add_light(me + fwd * 95.0, 26.0, 130.0, LAMP, 0.9)
	if d.has("ans") and lit(int(d.sig), float(g.time) - float(d.ans)) and float(g.time) - float(d.ans) < int(d.sig) * BLINK:
		v.add_light(me, 34.0, 170.0, LAMP, 2.4)
	var s: Dictionary = g.combat.find(g.S.worlds[wi], int(d.get("ship", -1)))
	if s.is_empty() or s.has("drop_go"):
		return
	if str(d.st) == "signal" and lit(int(d.code), float(g.time) - float(d.get("from", 0.0))):
		v.add_light(s.p, 34.0, 190.0, LAMP, 2.6)
	if str(d.st) != "swap" or float(d.t) <= 0.0:
		return
	# the crates cross one by one, and the money comes back
	var u := float(d.t) / SWAP_T
	var n := clampi(int(j.n) / 4, 2, 6)
	var side := ((s.p as Vector2) - me).orthogonal().normalized()
	for i in range(n):
		var k := clampf((u - 0.7 * i / n) / 0.25, 0.0, 1.0)
		if k > 0.0 and k < 1.0:
			v.put("vx_sf_case_" + str(j.res), me.lerp(s.p, smoothstep(0.0, 1.0, k)) + side * (i % 3 - 1) * 16.0, g.time * 0.8 + i, 1.1, Color(0, 0, 0, 1), 8.0, me.y + 400.0)
	var c := clampf((u - 0.78) / 0.2, 0.0, 1.0)
	if c > 0.0 and c < 1.0:
		v.put("vx_at_ship_case", (s.p as Vector2).lerp(me, smoothstep(0.0, 1.0, c)), g.time * 0.6, 1.0, Color(0, 0, 0, 1), 8.0, me.y + 400.0)

## Behind everything: the sky goes down with your lights.
func draw_dark(ci: Node2D):
	if shade > 0.0:
		ci.draw_texture_rect(g.vworld.disc_soft(), Rect2((g.S.player as Vector2) - Vector2(5200, 5200), Vector2(10400, 10400)), false, Color(0.0, 0.0, 0.02, 0.72 * shade))

## The mark, the lamp's flare, your headlights and the patrol's searchlight.
func draw(dr, wi: int):
	for j in g.merchant.st().jobs:
		if not j.has("drop") or int(j.drop.wi) != wi:
			continue
		var d: Dictionary = j.drop
		var k := 1.0 / maxf(0.3, float(g.zoom))
		var me: Vector2 = g.S.player
		if str(d.st) in ["go", "here", "wait"] and dr.visible(d.p, R):
			for i in range(24):
				var a := TAU * i / 24.0
				dr.ci.draw_arc(d.p, R, a, a + 0.13, 4, Color(COL, 0.4), 1.5 * k)
		if str(d.st) == "go":
			continue
		if not bool(d.dark) and str(d.st) in ["here", "wait"]:
			_cone(dr, me, float(g.S.facing), 0.22, 420.0, Color(LAMP, 0.10))
		if far_from(d) < SPOOK:
			dr.label(me + Vector2(0, -60.0 - 115.0 * k), ("LIGHTS OFF  ·  " if bool(d.dark) else "") + label(j), HARD if str(d.st) == "fight" else COL, 13)
		var pat: Dictionary = g.combat.find(g.S.worlds[wi], int(d.get("pat", -1)))
		if not pat.is_empty() and dr.visible(pat.p, 700.0):
			_cone(dr, pat.p, float(pat.a) + sin(float(g.time) * 1.1) * 0.9, 0.16, 620.0, Color(0.62, 0.82, 1.0, 0.16))
		var s: Dictionary = g.combat.find(g.S.worlds[wi], int(d.get("ship", -1)))
		if str(d.st) == "signal" and not s.is_empty() and lit(int(d.code), float(g.time) - float(d.get("from", 0.0))):
			_flare(dr, s.p, k)
		if d.has("ans") and float(g.time) - float(d.ans) < int(d.sig) * BLINK and lit(int(d.sig), float(g.time) - float(d.ans)):
			_flare(dr, me, k)

func _cone(dr, p: Vector2, a: float, w: float, r: float, col: Color):
	var clear := Color(col, 0.0)
	for i in range(3):
		var h := w * (1.0 - 0.3 * i)
		dr.ci.draw_polygon(PackedVector2Array([p, p + Vector2.from_angle(a - h) * r, p + Vector2.from_angle(a) * r * 1.04, p + Vector2.from_angle(a + h) * r]),
			PackedColorArray([col, clear, clear, clear]))

func _flare(dr, p: Vector2, k: float):
	for i in range(4):
		dr.ci.draw_circle(p, (14.0 + 15.0 * i) * maxf(1.0, k * 0.7), Color(LAMP, 0.30 / (i + 1)))
	for a in [0.0, PI / 2]:
		var x := Vector2.from_angle(a) * 95.0 * maxf(1.0, k * 0.7)
		dr.ci.draw_line(p - x, p + x, Color(LAMP, 0.55), 2.0 * k)
