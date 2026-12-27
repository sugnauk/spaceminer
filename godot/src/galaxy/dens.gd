extends RefCounted
## Criminal bases you can dock at besides Gallows Rock. Reached as g.dens.
## A row in DENS is a base: who runs it, where it hangs and its model
## (art/voxel/pipeline/dens.py, eight pieces and a layout, like a mothership's).
##
##  * Nobody tells you where one is. It is there to be flown into from the
##    start, but the maps, the lane sign and the hops only show it once it is
##    found(): a contact of the crew trusts you, a scan catches it, or you fly
##    close enough to see it.
##  * port() gives exchange_dock.gd a dock, so the lane, the approach, the
##    hangar and the launch are a station's own. Inside is lair_deck.gd.
##  * Round it the light goes (gloom()): the sun dims, a dirty haze hangs
##    behind it, the music sinks. Its guns follow you all the way in, and fire
##    if the crew is Hostile to you.
##
##  * Aboard, the boss's table (lair_desk.gd) has offers(), runs() and the
##    vats: cook() turns the freight you bring into contraband for a cut.
##
## Save (stores "dens"): {found: {id: true}, cooked: units ever made, vat: {id:
## {n: units in this batch, t: play time it started}}}.

const DENS := {
	"kitchens": {"name": "Slake's Kitchens", "sub": "Cinder Hand cookhouse", "system": "abandoned_works", "org": "cinder_hand",
		"boss": "slake", "model": "vx_den_kitchens", "contacts": ["quill", "harrow"], "at": 0.0,
		"goods": ["starsalt", "burnrush", "driftmoss"],
		"hail": "Kitchen's open. Keep your hands off the guns and your eyes off the wrecks.",
		"warn": "We know that ship. Turn round, or go on the hooks with the others.",
		"tip": "%s has given you a course: Slake's Kitchens, out past the belt in the Abandoned Works",
		"amb": Color("#0f1d1a"), "haze": Color("#3d6a30"), "glow": Color("#8fe03a"),
		# [x, y, height, reach, colour, strength], from its middle
		"lights": [[-78, -118, 90, 330, "#8fe03a", 1.5], [-405, 20, 70, 150, "#8fe03a", 0.9], [-330, 45, 60, 130, "#8fe03a", 0.8], [300, 10, 70, 190, "#8fe03a", 1.0], [420, -20, 60, 130, "#8fe03a", 0.7],
			[130, -140, 60, 150, "#8fe03a", 0.8], [340, 156, 40, 260, "#ff2430", 1.2], [60, 156, 40, 220, "#ff2430", 0.9], [450, -210, 60, 200, "#ff2430", 0.7], [-225, 210, 60, 200, "#ff2430", 0.7]],
		# the guns: [x, y, height]
		"guns": [[660, 150, 105], [330, -60, 118], [40, 140, 82], [-520, -40, 108]],
		# steam off the vats: [x, y, height]
		"steam": [[-156, -234, 170], [-120, -210, 170], [-200, -250, 170], [560, 20, 110], [-640, 60, 100]],
		"parked": 138.0, "patrol": ["vx_pirate_gaff", "vx_pirate_flenser"]},
	"split": {"name": "Splitrock", "sub": "Shears breaking yard", "system": "ironwake", "org": "shears",
		"boss": "cutler", "model": "vx_den_split", "contacts": ["tallow"], "at": 0.0,
		"goods": ["cindrite", "starsalt"], "cut": 0.12,
		"hail": "You're over the crack. Come in slow, touch nothing, and if you brought us something it goes on the floor.",
		"warn": "That hull's worth more in pieces. Keep coming and we'll show you.",
		"tip": "%s has given you a course: Splitrock, a cracked asteroid out past the belt at Ironwake",
		"amb": Color("#160c12"), "haze": Color("#5a1418"), "glow": Color("#ff5a3a"),
		"lights": [[60, 60, 60, 210, "#ff7a2a", 1.5], [-130, 60, 60, 190, "#ff7a2a", 1.3], [-270, 60, 60, 170, "#ff7a2a", 1.0], [330, 60, 50, 280, "#ff2430", 1.3], [126, -57, 70, 130, "#ff2430", 1.2],
			[-60, -165, 90, 300, "#ff2430", 1.1], [140, -165, 90, 260, "#ff2430", 1.0], [-294, -140, 130, 200, "#ff2430", 1.2], [-470, -40, 90, 260, "#ff2430", 0.6], [440, -250, 60, 200, "#ff2430", 0.6]],
		"guns": [[-720, -390, 235], [690, -270, 165], [-750, 360, 140], [60, 450, 130]],
		"steam": [],
		# torches at work on the floor: [x, y, height]
		"sparks": [[186, 96, 60], [186, 140, 50], [-132, 110, 62], [-429, 128, 50]],
		"patrol": ["vx_pirate_grapnel", "vx_pirate_gaff"]},
	"liner": {"name": "The Last Call", "sub": "Evening Set clubhouse", "system": "aurora", "org": "evening_set",
		"boss": "fairweather", "model": "vx_den_liner", "contacts": ["lisle"], "at": 0.0,
		"goods": ["driftmoss", "starsalt"],
		"hail": "Good evening. The bar is open, the pit starts when somebody bleeds, and the staff are armed.",
		"warn": "Your name has been struck off the list. Turn round, please. We only say please once.",
		"tip": "%s has given you a course: the Last Call, a dead liner out past the belt in the Aurora Expanse",
		"amb": Color("#170b18"), "haze": Color("#541340"), "glow": Color("#ff5a78"),
		"lights": [[28, -57, 130, 210, "#ffd0a8", 1.5], [28, -57, 60, 330, "#ff2430", 1.2], [-477, 5, 80, 170, "#ff3a50", 1.1], [-272, -39, 190, 140, "#ff8a3a", 1.2], [-351, -32, 180, 140, "#ff8a3a", 1.0],
			[-340, 110, 60, 260, "#ff2430", 1.5], [200, 168, 60, 260, "#ff2430", 1.1], [330, 168, 60, 220, "#ff2430", 1.0], [-140, -60, 160, 260, "#ff2430", 0.9], [400, -60, 150, 260, "#ff2430", 0.6], [-560, 40, 60, 200, "#ff2430", 0.6]],
		"guns": [[870, -270, 294], [900, 30, 321], [570, -390, 207], [-180, -240, 258], [-750, -150, 234]],
		"steam": [], "parked": 336.0, "patrol": ["vx_pirate_flenser", "vx_pirate_grapnel"]},
}

## What the vats turn into product, by base: what one unit takes in freight,
## the crew's cut of its street price, and the standing it wants.
const RECIPES := {
	"kitchens": {
		"driftmoss": {"needs": {"biomass": 2}, "rank": 2},
		"starsalt": {"needs": {"volatiles": 1, "biomass": 1}, "rank": 2},
		"burnrush": {"needs": {"volatiles": 1, "meds": 1}, "rank": 3}},
}
const CUT := [0.7, 0.6, 0.55, 0.48, 0.42, 0.36]     # by standing
const VAT_CAP := [0, 4, 6, 8, 12, 16]               # units a batch, by standing
const VAT_T := 900.0           # s of play a batch keeps the vats busy
const WORK_T := 900.0          # s before she has new work
const KIND := {"kitchens": ["plunder", "rivallab"], "split": ["prize", "lift"], "liner": []}
const NEEDS := ["volatiles", "biomass", "meds"]     # what a raid brings back

const OFF := 1550.0            # its middle, past the belt's outer edge
const REACH := 1500.0          # nothing of it is further from its middle
const HALF := Vector2(1800.0, 820.0)   # room it keeps to itself
const SIGHT := 2200.0          # you see it for what it is from here
const DARK_R := 3600.0         # the light starts to go
const HAIL_R := 2600.0
const GUN_R := 1900.0
const GRACE := 7.0
const SHELL_GAP := 1.7
const TRUST := 1               # a contact this sure of you talks
const FRIENDS := [0.0, 0.0, 0.0, 0.04, 0.08, 0.12]      # off its shops, by standing
const OWN_K := 1.25            # what the crew pays more for its own trade
const MODEL_K := 2.0           # world units in one of the models' layout lights
const LIFT := 0.065            # how far its own dark is lightened, so the hull reads
const SUN := 1.9               # the cold light on it
const EDGE := Color("#ffb060") # its lamps along the edge
const RIM := Color("#e06248")  # and along its edges
const ORDER := -1.2e6          # under every ship, over the stations' floors

var store_key := "dens"
var g
var maps := {}
var spots := {}                # id -> position
var spots_for: Array = []
var hailed := {}
var warm := 0.0
var shell_t := 0.0
var look_t := 0.0
var slips := {}                # id -> {t, list}: the work on the table now
var lit := -1.0                # the gloom the sky was last set to
var haze: Node2D
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 6133

func store_default() -> Dictionary:
	return {"found": {}, "cooked": 0, "vat": {}}

func clear():
	rng.seed = 6133
	hailed.clear()
	warm = 0.0
	look_t = 0.0
	slips = {}

func st() -> Dictionary:
	return g.stores.section(self)

# ---------------------------------------------------------------- where

func si_of(id: String) -> int:
	return int(g.db.system_by_key(str(DENS[id].system)))

func one(id: String) -> Dictionary:
	if not DENS.has(id) or si_of(id) < 0:
		return {}
	var d: Dictionary = DENS[id]
	var si := si_of(id)
	return {"id": id, "name": str(d.name), "sub": str(d.sub), "org": str(d.org), "si": si, "wi": int(g.universe.station_planet(si)), "model": str(d.model)}

func in_system(si: int) -> Array:
	return DENS.keys().map(func(id): return one(id)).filter(func(m): return not m.is_empty() and int(m.si) == si)

func known_in(si: int) -> Array:
	return in_system(si).filter(func(m): return found(str(m.id)))

## The ones in a planet's space, with their position (p).
func here(wi: int) -> Array:
	var out: Array = []
	for id in DENS:
		if si_of(id) >= 0 and int(g.universe.station_planet(si_of(id))) == wi:
			var m := one(id)
			m["p"] = pos(id)
			out.append(m)
	return out

func layout(model: String) -> Dictionary:
	if not maps.has(model):
		maps[model] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % model))
	return maps[model]

## East of the belt, out where the lanes don't go, with the most room round it.
func pos(id: String) -> Vector2:
	if not is_same(spots_for, g.db.systems):
		spots = {}
		spots_for = g.db.systems
	if spots.has(id):
		return spots[id]
	var si := si_of(id)
	var wi := int(g.universe.station_planet(si))
	var rg: Dictionary = g.rocks.ring(wi)
	var c: Vector2 = rg.c
	var taken: Array = []
	for s in g.universe.sites(wi):
		taken.append(s.p)
	for gt in g.gates.of_system(si):
		if gt.has("p"):
			taken.append(gt.p)
	var lm: Dictionary = g.landmarks.of_system(si)
	if not lm.is_empty() and int(lm.wi) == wi:
		taken.append(lm.p)
	for kind in ["ship", "base"]:
		taken.append(g.mothers.pos(wi, kind))
	var best := c
	var bd := -INF
	for i in range(25):
		var p := c + Vector2.from_angle(float(DENS[id].at) + (i - 12) * 0.05) * (float(rg.out) + OFF)
		var d := INF
		for q in taken:
			var r: Vector2 = q - p
			d = minf(d, Vector2(maxf(0.0, absf(r.x - 250.0) - 1600.0), maxf(0.0, absf(r.y) - 700.0)).length())
		d = minf(d, 1500.0) - absf(i - 12) * 4.0
		if d > bd:
			bd = d
			best = p
	spots[id] = best.round()
	return spots[id]

## Moved out of its berth, for whatever a job puts in this sky
## (motherships.gd clear_spot() asks for both).
func clear_spot(wi: int, p: Vector2) -> Vector2:
	for m in here(wi):
		var r: Vector2 = p - (m.p as Vector2)
		if absf(r.x - 250.0) < HALF.x and absf(r.y) < HALF.y:
			return Vector2(p.x, float(m.p.y) + (HALF.y if r.y > 0.0 else -HALF.y))
	return p

# ---------------------------------------------------------------- finding it

func found(id: String) -> bool:
	return st().found.has(id)

## You know where it is now. `how` is the line that says so.
func find(id: String, how := "") -> bool:
	if found(id):
		return false
	st().found[id] = true
	var m := one(id)
	g.notify(how if how != "" else "Found: %s, %s" % [m.name, str(m.sub).to_lower()], Color("#c79bff"))
	g.bus.emit_event("den_found", {"id": id, "si": int(m.si)})
	return true

## A contact of the crew who trusts you gives it away (checked now and then).
func ask_around():
	for id in DENS:
		if found(id) or si_of(id) < 0:
			continue
		var d: Dictionary = DENS[id]
		for k in d.contacts:
			if g.smuggling.met(k) and g.smuggling.trust(k) >= TRUST:
				find(id, str(d.tip) % str(g.smuggling.contact(k).name))
				break
		if not found(id) and g.orgs.rank(str(d.org)) >= 3:
			find(id, str(d.tip) % ("The " + str(g.orgs.name_of(str(d.org)))))

## A scanner ping that reaches it (finds.gd).
func on_ping(wi: int, from: Vector2, r: float):
	for m in here(wi):
		if from.distance_to(m.p) < r + REACH:
			find(str(m.id), "The scan caught something it wasn't meant to: %s" % m.name)

# ---------------------------------------------------------------- docking

func hostile(id: String) -> bool:
	return g.orgs.hostile(str(DENS[id].org)) and not g.bonds.guest(id)

func refusal(id: String) -> String:
	if not DENS.has(id):
		return "It is gone"
	return "%s won't have you aboard (Hostile)" % g.orgs.name_of(str(DENS[id].org)) if hostile(id) else ""

func port(m: Dictionary) -> Dictionary:
	var h: Dictionary = layout(str(m.model)).harbour
	var door: Vector2 = m.p + Vector2(h.mouth[0], h.mouth[1])
	var bay: Vector2 = m.p + Vector2(h.berth[0], h.berth[1])
	return {"k": 1.0, "kind": "lair", "lair": str(m.id), "c": m.p, "door": door, "entry": door + Vector2(g.exchange.LANE, 0.0), "face": PI,
		"dir": Vector2.RIGHT, "hw": float(h.half) * 0.8, "bay": bay, "piece": bay, "a": 0.0, "cls": ["S", "M", "L", "XL", "X"], "model": "lair", "i": -2}

func ports(wi: int) -> Array:
	return here(wi).map(func(m): return port(m))

func dock_opts(id: String) -> Dictionary:
	var d: Dictionary = DENS[id]
	return {"lair": id, "label": str(d.name).to_upper(), "sub": str(d.sub), "region": "syndicate"}

## The base you are aboard, "" when you are not.
func aboard() -> String:
	var ex = g.get("exchange")
	if ex == null or not ex.inside() or ex.node == null or not "opts" in ex.node:
		return ""
	return str(ex.node.opts.get("lair", ""))

## What its black market pays for a good, over the usual (contraband.gd).
func price_k(k: String) -> float:
	var id := aboard()
	return OWN_K if id != "" and k in DENS[id].goods else 1.0

## What comes off every price aboard (reputation.gd): no taxes, no papers, and
## a little more for people the crew rates.
func shop_cut() -> float:
	var id := aboard()
	return float(DENS[id].get("cut", 0.0)) + float(FRIENDS[rank(id)]) if id != "" else 0.0

# ------------------------------------------------------------- work and vats

func rank(id: String) -> int:
	return int(g.orgs.rank(str(DENS[id].org)))

func clock() -> float:
	return float(g.S.get("play_time", 0.0))

## The jobs on the table now: a raid and a lab to burn, more once they rate
## you. New ones after WORK_T, or when the last is taken.
func offers(id: String) -> Array:
	var s: Dictionary = slips.get(id, {})
	if s.is_empty() or not is_same(s.S, g.S) or clock() - float(s.t) > WORK_T or (s.list as Array).is_empty():
		var list: Array = []
		for i in range(2 + maxi(0, rank(id) - 2) if not KIND[id].is_empty() else 0):
			var o := job(id, KIND[id][i % KIND[id].size()])
			if not o.is_empty():
				list.append(o)
		s = {"t": clock(), "list": list, "S": g.S}
		slips[id] = s
	return s.list

func job(id: String, kind: String, more := {}) -> Dictionary:
	var c: Dictionary = g.S.contracts
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var tier := int(g.jobs.roll_tier())
	var o := {"id": int(c.get("next", 1)), "faction": str(DENS[id].org), "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier, "den": id}
	o.merge(more, true)
	c.next = int(o.id) + 1
	var reward := {"credits": 0.0, "items": {}, "rep": (10.0 + top * 2.0) * (1.0 + 0.5 * tier)}
	if not g.jobs.make(o, reward, top):
		return {}
	reward.credits = g.pay.tidy(float(reward.credits) * maxf(1.0, g.orgs.pay_mult(str(DENS[id].org))))
	o.reward = reward
	return o

## "" or why not.
func take(id: String, o: Dictionary) -> String:
	var why := sign_on(o)
	if why == "":
		(slips[id].list as Array).erase(o)
	return why

## A job of theirs onto your list, from the table or not. "" or why not.
func sign_on(o: Dictionary) -> String:
	if g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		return "You already have %d space missions" % g.jobs.MAX_ACTIVE
	var lock: String = g.jobs.lock_text(o)
	if lock != "":
		return lock
	g.S.contracts.offers.append(o)
	if not g.economy.accept(int(o.id)):
		g.S.contracts.offers.erase(o)
		return "Not now"
	return ""

## The crew's fixer packs these at the same table (careers/smuggling.gd).
func runs(id: String) -> Array:
	return g.merchant.offers(si_of(id)).filter(func(o): return str(o.get("contact", "")) in DENS[id].contacts)

## A raid flown for a crew is paid part in what you took (side_jobs.gd).
func paid_in_kind(o: Dictionary):
	if not DENS.has(str(o.get("den", ""))):
		return
	var got: Array = []
	for i in range(NEEDS.size()):
		var n := mini(g.merchant.room(), 3 + 2 * int(o.get("tier", 0)) - i)
		if n > 0:
			g.merchant.st().hold[NEEDS[i]] = int(g.merchant.st().hold.get(NEEDS[i], 0)) + n
			got.append("%d %s" % [n, str(g.merchant.goods_name(NEEDS[i])).to_lower()])
	if not got.is_empty():
		g.notify("Your share for the vats: %s" % ", ".join(got), Color("#a6ff3a"))

func vat_wait(id: String) -> float:
	var v: Dictionary = st().vat.get(id, {})
	return maxf(0.0, VAT_T - (clock() - float(v.t))) if not v.is_empty() else 0.0

## Units this batch still has room for.
func vat_left(id: String) -> int:
	var v: Dictionary = st().vat.get(id, {})
	var cap := int(VAT_CAP[clampi(rank(id), 0, VAT_CAP.size() - 1)])
	return cap if v.is_empty() or vat_wait(id) <= 0.0 else maxi(0, cap - int(v.n))

## The house's cut of one unit.
func cook_fee(id: String, k: String) -> float:
	return roundf(float(g.contraband.GOODS[k].price) * g.pay.found_mult() * float(CUT[clampi(rank(id), 0, CUT.size() - 1)]))

## How many you could have made now.
func can_cook(id: String, k: String) -> int:
	var n := mini(vat_left(id), g.merchant.smuggle_room())
	var needs: Dictionary = RECIPES[id][k].needs
	for m in needs:
		n = mini(n, int(g.merchant.st().hold.get(m, 0)) / int(needs[m]))
	return maxi(0, mini(n, int(float(g.S.credits) / maxf(1.0, cook_fee(id, k)))))

func cook_lock(id: String, k: String) -> String:
	if rank(id) < int(RECIPES[id][k].rank):
		return "She makes this for people she rates: %s or better" % g.reputation.RANKS[int(RECIPES[id][k].rank)]
	if vat_left(id) <= 0:
		return "The vats are full"
	var needs: Dictionary = RECIPES[id][k].needs
	for m in needs:
		if int(g.merchant.st().hold.get(m, 0)) < int(needs[m]):
			return "You need more %s" % str(g.merchant.goods_name(m)).to_lower()
	if g.merchant.smuggle_room() <= 0:
		return "Nowhere to stow it"
	return "" if float(g.S.credits) >= cook_fee(id, k) else "Not enough credits"

func cook(id: String, k: String) -> int:
	var n := can_cook(id, k) if cook_lock(id, k) == "" else 0
	if n <= 0:
		return 0
	g.S.credits = float(g.S.credits) - cook_fee(id, k) * n
	var ms: Dictionary = g.merchant.st()
	var needs: Dictionary = RECIPES[id][k].needs
	for m in needs:
		var have := int(ms.hold[m])
		var use := int(needs[m]) * n
		ms.paid[m] = maxf(0.0, float(ms.paid.get(m, 0.0)) * (1.0 - float(use) / have))
		ms.hold[m] = have - use
		if have - use <= 0:
			ms.hold.erase(m)
			ms.paid.erase(m)
	g.contraband.add(k, n)
	st().cooked = int(st().cooked) + n
	var v: Dictionary = st().vat.get(id, {})
	if v.is_empty() or vat_wait(id) <= 0.0:
		v = {"n": 0, "t": clock()}
	v.n = int(v.n) + n
	st().vat[id] = v
	return n

## What a standing of r brings at the table, for its STANDING page.
func unlocks(id: String, r: int) -> Array:
	if id == "split":
		return ["%d%% of what a ship cost to build" % roundi(float(g.chop.CUT[r]) * 100.0), "the tug flies %d jumps" % int(g.chop.REACH[r]), "%d%% off the shops here" % roundi((float(DENS[id].cut) + float(FRIENDS[r])) * 100.0)]
	if id == "liner":
		return ["%d of his people on a job" % g.heists.HANDS[r], "%d%% off the shops here" % roundi(float(FRIENDS[r]) * 100.0)]
	var out: Array = ["%d units a batch for a %d%% cut" % [int(VAT_CAP[r]), roundi(float(CUT[r]) * 100.0)], "%d%% off the shops here" % roundi(float(FRIENDS[r]) * 100.0)]
	for k in RECIPES[id]:
		if int(RECIPES[id][k].rank) == r:
			out.append("she cooks %s for you" % str(g.contraband.GOODS[k].name).to_lower())
	return out

func bodies(wi: int) -> Array:
	var out: Array = []
	for m in here(wi):
		for q in layout(str(m.model)).solid:
			out.append([(m.p as Vector2) + Vector2(q[0], q[1]), float(q[2])])
	return out

# ---------------------------------------------------------------- live

## How dark it is where you are, 0..1.
func gloom() -> float:
	var k := 0.0
	for m in here(int(g.S.current)):
		k = maxf(k, 1.0 - smoothstep(REACH * 0.7, DARK_R, (g.S.player as Vector2).distance_to(m.p)))
	return maxf(k, g.drops.shade)      # (or your lights are off at a drop-off: careers/dead_drop.gd)

func step(dt: float):
	g.chop.step(dt)
	look_t -= dt
	if look_t <= 0.0:
		look_t = 3.0
		ask_around()
	var pl: Vector2 = g.S.player
	var close := false
	for m in here(int(g.S.current)):
		var id := str(m.id)
		var d := pl.distance_to(m.p)
		if d < SIGHT:
			find(id)
		if d > HAIL_R * 1.4:
			hailed.erase(id)
			continue
		var foe := hostile(id)
		if d < HAIL_R and not hailed.has(id):
			hailed[id] = true
			g.comms.say(g.people.name_of(str(DENS[id].boss)) if found(id) else "Unknown caller", str(m.name).to_upper() if found(id) else "NO TRANSPONDER", str(DENS[id].warn if foe else DENS[id].hail), Color("#ff4a4a") if foe else (DENS[id].glow as Color), foe)
		if foe and d < GUN_R:
			close = true
			warm += dt
			if warm > GRACE:
				_shell(m, dt)
	if not close:
		warm = maxf(0.0, warm - dt)

## Slow rounds at where you are heading (motherships.gd flies and lands them).
func _shell(m: Dictionary, dt: float):
	shell_t -= dt
	if shell_t > 0.0 or g.combat.flag_down() or g.abilities.cloaked():
		return
	shell_t = SHELL_GAP
	var gs: Array = DENS[m.id].guns
	var q: Array = gs[rng.randi() % gs.size()]
	var a: Vector2 = m.p + Vector2(q[0], q[1])
	var me: Vector2 = g.S.player
	var b: Vector2 = me + (g.S.velocity as Vector2) * minf(a.distance_to(me) / g.mothers.SHELL_V, 2.0) * 0.75
	g.mothers.shots.append({"a": a, "b": b, "t": 0.0, "dur": maxf(0.9, a.distance_to(b) / g.mothers.SHELL_V), "fac": "rust"})
	if not g.smoke:
		g.audio.play("sw_capital", a, -3.0)

# ---------------------------------------------------------------- drawing

func sprite_names(wi: int) -> Array:
	var out: Array = []
	for m in here(wi):
		for k in range(int(layout(str(m.model)).pieces)):
			out.append("%s_%d" % [m.model, k])
		out.append("vx_den_gun")
	return out

## The sun goes down on the voxel layer as you come in, and comes back up.
func _set_light(v):
	var k := gloom()
	if is_equal_approx(k, lit) or (k == 0.0 and lit <= 0.0):
		return
	lit = k
	var sa = g.get("space_air")          # the light of this system
	var amb: Color = sa.shade if sa != null else Color("#1a2a4d")
	for m in here(int(g.S.current)):
		amb = amb.lerp((DENS[m.id].amb as Color).lightened(LIFT), k)
	amb = amb.lerp(Color("#0c1226"), g.drops.shade)
	v.material.set_shader_parameter("sun_power", lerpf(sa.power if sa != null else 1.35, SUN if g.drops.shade <= 0.0 else 0.4, k))
	v.material.set_shader_parameter("sun_col", (sa.sun if sa != null else Color("#fff1d6")).lerp(Color("#b9c4d8"), k))
	v.material.set_shader_parameter("rim_col", Color("#ff7a33").lerp(RIM, k))
	v.material.set_shader_parameter("amb_col", amb)
	v.material.set_shader_parameter("room_lights", k > 0.0)      # its lamps shine on hulls this long only by place

## Behind everything (voxel_world.gd): the sky blacked out and its dirty haze.
func draw_haze(ci: Node2D):
	g.drops.draw_dark(ci)
	var k := gloom()
	if k <= 0.0:
		return
	var tx: Texture2D = g.vworld.disc_soft()
	for m in here(int(g.S.current)):
		var c: Vector2 = m.p
		ci.draw_texture_rect(tx, Rect2(c - Vector2(5200, 5200), Vector2(10400, 10400)), false, Color(0.0, 0.0, 0.0, 0.75 * k))
		var col: Color = DENS[m.id].haze
		for q in [[0, 100, 4600, 2500, 0.5], [-900, 520, 2300, 1500, 0.42], [1100, -460, 2500, 1600, 0.4], [600, 620, 1900, 1100, 0.4]]:
			var drift := Vector2(sin(g.time * 0.05 + q[0]), cos(g.time * 0.04 + q[1])) * 60.0
			ci.draw_texture_rect(tx, Rect2(c + drift + Vector2(q[0] - q[2] * 0.5, q[1] - q[3] * 0.5), Vector2(q[2], q[3])), false, Color(col, float(q[4]) * k))

func draw_voxel(v, wi: int):
	_set_light(v)
	g.chop.draw_voxel(v, wi)
	for m in here(wi):
		if g.drawer.visible(m.p, REACH):
			_draw(v, m)

func _draw(v, m: Dictionary):
	var d: Dictionary = DENS[m.id]
	var c: Vector2 = m.p
	var l := layout(str(m.model))
	var h: Dictionary = l.harbour
	var deck := float(h.deck)
	var n := int(l.pieces)
	var t := float(g.time)
	for k in range(n):
		var p := c + Vector2((k - (n - 1) * 0.5) * float(l.piece), 0.0)
		if g.drawer.visible(p, 720.0):
			v.put("%s_%d" % [m.model, k], p, 0.0, 1.0, Color(0, 0, 0, 1), -deck, ORDER + k)
	var i := 0
	for q in d.lights:
		i += 1
		var p := c + Vector2(q[0], q[1]) * MODEL_K
		if g.drawer.visible(p, float(q[3]) * MODEL_K):
			# one tube in four is on its way out
			var fl := 1.0 if i % 4 != 0 else (0.35 if fmod(t * 1.7 + i, 5.0) < 0.35 or fmod(t * 9.0, 7.0) < 0.5 else 1.0)
			v.add_light(p, float(q[2]) * MODEL_K, float(q[3]) * MODEL_K, Color(str(q[4])), float(q[5]) * fl * (0.92 + 0.08 * sin(t * 1.3 + i)))
	# the guns follow you in, and swing idly while you are far off
	var me: Vector2 = g.S.player
	var gi := 0
	for q in d.guns:
		gi += 1
		var p := c + Vector2(q[0], q[1])
		if not g.drawer.visible(p, 160.0):
			continue
		var a := (me - p).angle() if p.distance_to(me) < HAIL_R else sin(t * 0.17 + gi * 2.0) * 1.2 - 0.3 * gi
		v.put("vx_den_gun", p, a, 2.0, Color(0, 0, 0, 1), float(q[2]) - deck, ORDER + 200.0 + gi)
		if p.distance_to(me) < HAIL_R and fmod(t + gi * 0.4, 1.6) < 0.9:
			g.vworld._defer_fx("halo", [p + Vector2.from_angle(a) * 22.0 - Vector2(0, (float(q[2]) + 10.0 - deck) * v.view_tan), 13.0, Color(1.0, 0.12, 0.1), 0.8])
	# steam off the vats, lit from under
	for j in range(d.steam.size() * 4):
		var q: Array = d.steam[j % d.steam.size()]
		var f := fmod(t * 0.11 + j * 0.271, 1.0)
		var p := c + Vector2(q[0], q[1]) + Vector2(sin(j * 2.1 + t * 0.3) * 22.0 + f * 70.0, -(float(q[2]) - deck + f * 150.0) * v.view_tan)
		if g.drawer.visible(p, 120.0):
			g.vworld._defer_fx("halo", [p, 40.0 + f * 80.0, (d.glow as Color).lerp(Color(0.4, 0.45, 0.42), 0.3 + 0.7 * f), 0.16 * sin(f * PI)])
	# torches: they burn a while, stop, and burn again
	for j in range(d.get("sparks", []).size()):
		var q: Array = d.sparks[j]
		var p := c + Vector2(q[0], q[1] - (float(q[2]) - deck) * v.view_tan)
		if fmod(t * 0.23 + j * 0.37, 1.0) < 0.62 and g.drawer.visible(p, 80.0):
			var f := 0.55 + 0.45 * sin(t * 47.0 + j * 5.0) * sin(t * 31.0)
			v.add_light(c + Vector2(q[0], q[1]), float(q[2]) + 20.0, 150.0, Color("#ffb060"), 1.6 * f)
			g.vworld._defer_fx("halo", [p, 16.0 + 10.0 * f, Color(1.0, 0.75, 0.45), 0.9 * f])
			for s in range(4):
				var u := fmod(t * 1.9 + s * 0.27 + j * 0.13, 1.0)
				g.vworld._defer_fx("halo", [p + Vector2((s - 1.5) * 26.0 * u, 50.0 * u * u - 14.0 * u), 4.0, Color(1.0, 0.6, 0.25), 0.9 * (1.0 - u)])
	# one of theirs on the last pad
	if d.has("parked"):
		v.put("vx_pirate_marlinspike", c + Vector2(float(d.parked), float(h.berth[1])), PI, g.traffic.scale_of("vx_pirate_marlinspike"), Color(0, 0, 0, 1), 4.0, ORDER + 100.0)
	# two of the crew's own, no lights, round and round
	for s in range(2):
		var w := t * 0.05 + s * PI
		var q := c + Vector2(cos(w) * 1750.0, sin(w) * 900.0)
		if g.drawer.visible(q, 90.0):
			v.put(str(d.patrol[s]), q, Vector2(-sin(w) * 1750.0, cos(w) * 900.0).angle(), g.traffic.scale_of(str(d.patrol[s])), Color(0, 0, 0, 1), 0.0, q.y)
	# work lamps along the edge you see, one in nine out
	for e_i in range(l.edge.size()):
		var e: Array = l.edge[e_i]
		var p := c + Vector2(e[0], e[1]) - Vector2(0, (float(e[2]) - deck) * v.view_tan)
		if e_i % 9 != 4 and g.drawer.visible(p, 60.0):
			var lamp: Color = d.glow if e_i % 4 == 0 else EDGE
			g.vworld._defer_fx("halo", [p, 34.0, lamp, 0.14])
			g.vworld._defer_fx("halo", [p, 9.0, lamp.lightened(0.5), 0.55])
	# red lamps on its highest points, slow and never together
	for b_i in range(l.blink.size()):
		var f := fmod(t + b_i * 0.71, 4.2)
		var b: Array = l.blink[b_i]
		var p := c + Vector2(b[0], b[1]) - Vector2(0, (float(b[2]) - deck) * v.view_tan)
		if f < 0.9 and g.drawer.visible(p, 40.0):
			g.vworld._defer_fx("halo", [p, 20.0, Color(1.0, 0.1, 0.12), 0.8 * sin(f / 0.9 * PI)])

func draw(dr, wi: int):
	for m in here(wi):
		if not found(str(m.id)) or not dr.visible(m.p, REACH):
			continue
		if g.zoom < 0.55 or (g.S.player as Vector2).distance_to(m.p) < 2600.0:
			var px := 11 if g.zoom >= 0.55 else int(clampf(10.0 / g.zoom, 10, 64))
			dr.label(m.p + Vector2(0, -760), str(m.name).to_upper(), Color("#ff5a5a"), px)
