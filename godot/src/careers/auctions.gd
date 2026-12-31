extends RefCounted
## Ship auctions: the only place for the rare colourways, for one of the six
## one-off ships, and for a colour the paint shops no longer mix (core/refit.gd
## PAINTS). Two houses hold sales: The Round at the Central Free Port, for ships
## with a name, and The Drop at Gallows Rock, for ships with a past
## (stations/auction_house.gd is the rooms, ui/auction_ui.gd the bidding).
##
## A house puts up LOTS ships and starts a new catalogue EVERY seconds of play.
## Before bidding you can look a ship over: LOOKS looks a sale, one at its
## engines, its plating or its papers each. What is wrong with it costs money to
## mend once it is yours; the rivals know, so one who goes quiet early is worth
## watching.
##
## Bidding: `bid` is the lot under the hammer (never saved), moved by step_bid().
## Three rivals sit in, each with a value of their own for the ship and a habit
## (RIVALS); tell() is what you can read off them. A jump scares the careful and
## annoys the stubborn. GOING seconds of silence, three times, and it is sold.
##
## Winning gives you the ship: it joins your fleet (or is a second one) and its
## colours are that hull's to keep. A
## one-off that a rival wins is flown by them, and comes back to the block later.
## You can put up a ship of your own; the house keeps FEE.
##
## State: S.auctions (store): t, sales {house: {n, at, looks, lots}}, one {one-off
## key: who has it, "" when nobody}, flown {rival: {hull, paint, name}}, won,
## sold, spent, made, code (-1: the hidden hold is open, else calls until it is).

const Refit := preload("res://src/core/refit.gd")
const LOTS := 4
const EVERY := 1500.0
const LOOKS := 5
const GOING := 2.4
const FEE := 0.10
const OWN := 0.62               # what a used ship of yours is worth of a new one's price
const START := 0.55             # the first bid, of what the house thinks it is worth
const CODE_AFTER := 3           # stations you call at before No Name's hold opens
const COL := Color("#ffd36a")
const RANKS := ["", "Rare", "Epic", "Legendary"]
const RANK_COL := ["#8fa6b4", "#6fb4ff", "#be8cff", "#f6c85a"]
## What a scheme adds to a hull: a share of its price, and at least so much.
const EXTRA := [[0.05, 1000.0], [0.18, 6000.0], [0.40, 18000.0], [0.80, 45000.0]]

## How many built-in modifications (Refit.WORKS) a ship comes with, by the rank
## of its colours, and what each adds to its worth.
const WORKS_BY_RANK := [1, 1, 2, 3]
const WORK_WORTH := 0.06

const HOUSES := {
	"round": {"name": "The Round", "system": "free_port", "motto": "Ships with a name",
		"makers": ["Helix", "Corvane", "Halcyon", "Atlas", "System Security", "WarTech"],
		"rivals": ["marr", "tarrant", "crowe", "sorrel"], "one": ["lot_number_one", "lot_evening", "lot_yards"],
		"rare": ["rare_halves", "rare_pearl", "rare_blueprint", "rare_gold", "rare_deep", "rare_dipped", "rare_snow"],
		"open": "Ladies, gentlemen and captains: the Round is open."},
	"drop": {"name": "The Drop", "system": "outlaw_port", "motto": "Ships with a past",
		"makers": ["Umbra", "WarTech", "Optimus", "Tidewright", "Atlas", "Unregistered"],
		"rivals": ["crowe", "marr", "morrow", "tarrant"], "one": ["lot_banner", "lot_noname", "lot_lamp"],
		"rare": ["rare_halves", "rare_afterglow", "rare_dune", "rare_gold", "rare_seam", "rare_nebula", "rare_radar", "rare_snow"],
		"open": "No names, no questions, no refunds. The Drop is open."},
}

## think: seconds before they answer; late: only once it is going; jump: times
## their limit when somebody leaps ahead; taste: makers they pay over for.
const RIVALS := {
	"marr": {"name": "Ysolde Marr", "think": [0.7, 1.5], "jump": 1.0, "taste": ["WarTech", "Umbra"], "tells": ["Answers at once. Really wants this one.", "Slower to answer than before.", "Looking at the door."]},
	"tarrant": {"name": "Hobb Tarrant", "think": [1.6, 3.2], "jump": 0.92, "taste": ["Optimus", "Atlas", "Tidewright"], "tells": ["Nods along with every bid.", "Checks the notes before each bid.", "Has put the notes away."]},
	"crowe": {"name": "Vesna Crowe", "think": [1.2, 2.6], "jump": 1.05, "taste": ["Umbra", "Unregistered"], "tells": ["Leaning forward. Won't be pushed.", "Fingers drumming on the rail.", "Folded arms, sat back."]},
	"sorrel": {"name": "Benedek Sorrel", "think": [0.8, 1.6], "late": true, "jump": 0.95, "taste": ["Corvane", "Halcyon", "Helix"], "tells": ["Waits for the hammer, every time.", "Polishing a pair of glasses.", "Reading something else."]},
	"morrow": {"name": "Dace Morrow", "think": [1.0, 2.8], "jump": 0.97, "bluff": true, "taste": ["WarTech", "Helix"], "tells": ["Smiling. It could mean anything.", "Still smiling. It could mean anything.", "Smiling a bit less."]},
}

const PARTS := ["engines", "plating", "papers"]
const PART_NAMES := {"engines": "Engines", "plating": "Plating", "papers": "Papers"}
## What a look can show: text, and its cost to mend as a share of the ship's
## price (below 0: worth that much to whoever finds it).
const FINDS := {
	"engines": [["An engine mount is cracked", 0.05], ["One engine is from another ship", 0.07], ["The engines were rebuilt last month", -0.03]],
	"plating": [["A bent frame under fresh paint", 0.08], ["Old gun holes, badly filled", 0.04], ["A spare set of plates is bolted under the floor", -0.03]],
	"papers": [["Two unpaid docking bills", 0.03], ["The last owner still owes the yard", 0.06], ["The yard's guarantee still counts", -0.04]],
}
const SOUND := {"engines": "Engines sound", "plating": "Plating straight and clean", "papers": "Papers in order"}

var g
var store_key := "auctions"
var bid := {}
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.randomize()

func store_default() -> Dictionary:
	return {"t": 0.0, "seed": 0, "sales": {}, "one": {}, "flown": {}, "works": {}, "won": 0, "lost": 0, "sold": 0, "spent": 0.0, "made": 0.0, "code": 0, "calls": []}

func st() -> Dictionary:
	return g.stores.section(self)

func step(dt: float):
	st().t = float(st().t) + dt

# ------------------------------------------------------------- the houses

## The house in a system ("" for none).
func house_at(si: int) -> String:
	if si < 0 or si >= g.db.systems.size():
		return ""
	var key := str(g.db.systems[si].get("key", ""))
	for h in HOUSES:
		if str(HOUSES[h].system) == key:
			return h
	return ""

func here() -> String:
	return house_at(g.db.system_of(int(g.S.current)))

func rare_keys(h: String) -> Array:
	return (HOUSES[h].rare as Array).filter(func(k): return not Refit.paint_def(k).is_empty())

## The colours the paint shops stopped mixing: they fill up a catalogue.
static func old_colours() -> Array:
	return Refit.PAINTS.filter(func(p): return str(p.get("kind", "basic")) in ["basic", "maker"] and not str(p.key) in Refit.SHOP)

## A house's catalogue, a new one when the last is over.
func sale(h: String) -> Dictionary:
	var s := st()
	var c: Dictionary = s.sales.get(h, {})
	if c.is_empty() or float(s.t) >= float(c.at) + EVERY:
		if not bid.is_empty() and str(bid.house) == h:
			return c                        # not under the hammer
		c = _catalogue(h, int(c.get("n", 0)) + 1)
		s.sales[h] = c
	return c

func next_in(h: String) -> float:
	return maxf(0.0, float(sale(h).at) + EVERY - float(st().t))

func _catalogue(h: String, n: int) -> Dictionary:
	var s := st()
	if int(s.seed) == 0:
		s.seed = rng.randi_range(1, 999999)
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(s.seed), h, n])
	var lots: Array = []
	var used := {}
	# a one-off every other sale, while there is one nobody keeps
	var ones: Array = (HOUSES[h].one as Array).filter(func(k): return str(s.one.get(k, "")) != "you" and _may(int(g.purchases._hull_id(str(Refit.paint_def(k).hull)))))
	if n % 2 == 1 and not ones.is_empty():
		var k: String = ones[r.randi() % ones.size()]
		var i: int = g.purchases._hull_id(str(Refit.paint_def(k).hull))
		lots.append(_lot(r, i, k, str(s.one.get(k, ""))))
		used[i] = true
	var rare := rare_keys(h)
	var old := old_colours()
	while lots.size() < LOTS:
		var i := _hull(r, h, used, lots.size())
		if i < 0:
			break
		used[i] = true
		var key := ""
		if lots.size() < LOTS - 1 or old.is_empty():
			key = rare[r.randi() % rare.size()]
			rare = rare.filter(func(q): return q != key)
			if rare.is_empty():
				rare = rare_keys(h)
		else:
			var fits: Array = old.filter(func(p): return str(p.get("kind", "basic")) == "basic" or str(g.db.hull(i).brand).contains(str(p.brand)))
			key = str(fits[r.randi() % fits.size()].key)
		lots.append(_lot(r, i, key))
	lots.sort_custom(func(a, b): return float(a.worth) < float(b.worth))      # the best comes last
	return {"n": n, "at": float(s.t), "looks": LOOKS, "lots": lots}

## Whether a hull can be sold to you at all: one you can have another of, or
## have none of yet.
func _may(i: int) -> bool:
	return not g.S.hull_owned.has(i) or (g.ownership.multi(i) and g.ownership.copies(i) < g.ownership.MAX_COPIES)

func _hull(r: RandomNumberGenerator, h: String, used: Dictionary, n: int) -> int:
	# small and medium ships, and a big one now and then for a captain who has flown one
	var big := false
	for i in g.S.hull_owned:
		big = big or str(g.db.hull(int(i)).cls) in ["M", "L", "XL"]
	var want: Array = ["L"] if n == LOTS - 2 and big and r.randf() < 0.5 else ["S"] if n % 2 == 0 else ["S", "M"]
	var pool: Array = []
	for i in range(g.db.data.HULLS.size()):
		var u: Dictionary = g.db.hull(i)
		if used.has(i) or float(u.price) <= 0.0 or u.has("earned") or not str(u.cls) in want or not _may(i):
			continue
		if (HOUSES[h].makers as Array).any(func(m): return str(u.brand).contains(m)):
			pool.append(i)
	return int(pool[r.randi() % pool.size()]) if not pool.is_empty() else -1

func _lot(r: RandomNumberGenerator, i: int, paint: String, seller := "") -> Dictionary:
	var price := float(g.db.hull(i).price)
	var finds := {}
	for part in PARTS:
		if r.randf() < 0.42:
			var f: Array = FINDS[part][r.randi() % (FINDS[part] as Array).size()]
			finds[part] = [f[0], round_to(price * float(f[1]))]
	var fits: Array = Refit.WORKS.keys().filter(func(k): return Refit.works_fit(g.db, i, k))
	var own: Dictionary = Refit.paint_def(paint).get("mods", {})
	fits = fits.filter(func(k): return not own.has(str(Refit.WORKS[k].stat)))      # a one-off has its own way with those
	var works: Array = []
	for n in range(WORKS_BY_RANK[clampi(int(Refit.paint_def(paint).get("rank", 0)), 0, 3)] - (1 if Refit.paint_def(paint).has("model") else 0)):
		works.append(fits.pop_at(r.randi() % fits.size()))
	return {"hull": i, "paint": paint, "works": works, "worth": worth(i, paint, works.size()), "finds": finds, "seen": [], "limit": 0.0, "to": "", "price": 0.0, "seller": seller}

## What a house thinks a ship in a scheme is worth.
func worth(i: int, paint: String, works := 0) -> float:
	var price := float(g.db.hull(i).price)
	var x: Array = EXTRA[clampi(int(Refit.paint_def(paint).get("rank", 0)), 0, 3)]
	return round_to(price * 0.92 + maxf(price * float(x[0]), float(x[1])) + price * WORK_WORTH * works)

static func round_to(v: float) -> float:
	var a := absf(v)
	var q := 100.0 if a < 20000.0 else 500.0 if a < 100000.0 else 2500.0 if a < 500000.0 else 10000.0
	return roundf(v / q) * q

static func title(l: Dictionary, db) -> String:
	var p := Refit.paint_def(str(l.paint))
	if p.has("model"):
		return str(p.name)
	return "%s %s" % [str(p.get("name", "Factory")), str(db.hull(int(l.hull)).name)]

static func rank(l: Dictionary) -> int:
	return clampi(int(Refit.paint_def(str(l.paint)).get("rank", 0)), 0, 3)

## Look one part of a ship over. Returns what it showed.
func look(h: String, n: int, part: String) -> String:
	var c := sale(h)
	var l: Dictionary = c.lots[n]
	if not l.seen.has(part):
		if int(c.looks) <= 0:
			return ""
		c.looks = int(c.looks) - 1
		l.seen.append(part)
	return found(l, part)

func found(l: Dictionary, part: String) -> String:
	if not l.finds.has(part):
		return SOUND[part]
	var f: Array = l.finds[part]
	return "%s: %s" % [f[0], "₢%s to mend" % g.fmt(float(f[1])) if float(f[1]) > 0.0 else "worth ₢%s" % g.fmt(-float(f[1]))]

func mend_cost(l: Dictionary) -> float:
	var c := 0.0
	for p in l.finds:
		c += float(l.finds[p][1])
	return c

# ------------------------------------------------------------- bidding

func step_size(l: Dictionary) -> float:
	return maxf(100.0, round_to(float(l.worth) * 0.04))

func open_price(l: Dictionary) -> float:
	return round_to(float(l.worth) * START)

## Put a lot under the hammer.
func begin(h: String, n: int) -> bool:
	var c := sale(h)
	if not bid.is_empty() or n < 0 or n >= c.lots.size() or str(c.lots[n].to) != "":
		return false
	var l: Dictionary = c.lots[n]
	var brand := str(g.db.hull(int(l.hull)).brand)
	var three: Array = (HOUSES[h].rivals as Array).filter(func(k): return k != str(l.seller) and about(k))
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(st().seed), h, int(c.n), n])
	three.sort_custom(func(a, b): return hash([r.seed, a]) < hash([r.seed, b]))
	var seats: Array = []
	for k in three.slice(0, 3):
		var liked: bool = (RIVALS[k].taste as Array).any(func(m): return brand.contains(m))
		var max_ := (float(l.worth) - mend_cost(l)) * r.randf_range(0.68, 1.06) * (1.1 if liked else 1.0)
		seats.append({"who": k, "max": max_, "out": false, "at": 0.0, "wait": -1.0})
	bid = {"house": h, "n": n, "lot": l, "price": open_price(l), "step": step_size(l), "lead": "", "going": 0, "t": 0.0, "seats": seats, "in": str(l.seller) != "you", "bids": 0, "over": false, "log": []}
	_wait_all()
	return true

func you_in() -> bool:
	return not bid.is_empty() and bool(bid.in) and not bool(bid.over)

## What the next bid costs; the first is the opening price.
func ask(steps := 1) -> float:
	return float(bid.price) + float(bid.step) * (steps if str(bid.lead) != "" else steps - 1)

const JUMP := 4

## Why you can't make this bid ("" = you can).
func bid_lock(steps := 1) -> String:
	if g.first_ship.sales_lock() != "":
		return g.first_ship.sales_lock()
	if not you_in():
		return "You let this one go"
	if str(bid.lead) == "you":
		return "You have the bid"
	if ask(steps) > float(g.S.credits):
		return "You have ₢%s" % g.fmt(float(g.S.credits))
	if float(bid.lot.limit) > 0.0 and ask(steps) > float(bid.lot.limit):
		return "Over your limit"
	return ""

func bid_up(steps := 1) -> bool:
	if bid_lock(steps) != "":
		return false
	_take("you", ask(steps))
	if steps > 1:
		for s in bid.seats:
			s.max = float(s.max) * float(RIVALS[s.who].jump)
	_wait_all()
	return true

func let_go():
	if not bid.is_empty():
		bid["in"] = false

func set_limit(l: Dictionary, v: float):
	l.limit = maxf(0.0, v)

## One step more or less; the first sets it at what the house thinks, and below
## the next bid there is none.
func nudge_limit(l: Dictionary, by: int):
	var least := ask() if not bid.is_empty() and bid.lot == l else open_price(l)
	var v := float(l.limit) + step_size(l) * by if float(l.limit) > 0.0 else maxf(least, float(l.worth))
	set_limit(l, v if v >= least else 0.0)

func _take(who: String, price: float):
	bid.price = price
	bid.lead = who
	bid.going = 0
	bid.t = 0.0
	bid.bids = int(bid.bids) + 1
	bid.log.append([who, price])

func _wait_all():
	for s in bid.seats:
		if str(s.who) == str(bid.lead):
			s.wait = -1.0
			continue
		if not s.out and ask() > float(s.max):
			s.out = true
			s.at = float(bid.price)
		var th: Array = RIVALS[s.who].think
		var near := clampf(1.0 - (float(s.max) - ask()) / maxf(1.0, float(s.max) * 0.3), 0.0, 1.0)
		s.wait = -1.0 if s.out else rng.randf_range(th[0], th[1]) * (1.0 + near * 0.9)
		if not s.out and RIVALS[s.who].get("late", false):
			s.wait += GOING
		if not s.out and s.wait > GOING * 2.8:
			s.wait = GOING * 2.8

## What a rival's face says now: 0 keen, 1 near the limit, 2 done.
func tell(s: Dictionary) -> String:
	var left := (float(s.max) - float(bid.price)) / maxf(1.0, float(s.max))
	var n := 2 if s.out else 0 if left > 0.17 else 1
	return str(RIVALS[s.who].tells[n])

func state_of(s: Dictionary) -> String:
	if s.out:
		return "Out at %s" % g.fmt(float(s.at))
	return "Has the bid" if str(bid.lead) == str(s.who) else "Thinking"

const CALLS := ["", "Going once", "Going twice", "Sold"]

## Runs the lot under the hammer. Returns "" or what just happened: "bid",
## "going", "sold", "unsold".
func step_bid(dt: float) -> String:
	if bid.is_empty() or bool(bid.over):
		return ""
	bid.t = float(bid.t) + dt
	var next = null
	for s in bid.seats:
		if float(s.wait) >= 0.0:
			s.wait = float(s.wait) - dt
			if float(s.wait) <= 0.0 and (next == null or float(s.wait) < float(next.wait)):
				next = s
	if next != null:
		_take(str(next.who), ask())
		_wait_all()
		return "bid"
	if float(bid.t) < GOING * (int(bid.going) + 1):
		return ""
	bid.going = int(bid.going) + 1
	if int(bid.going) < 3:
		return "going"
	bid.over = true
	return _hammer()

func _hammer() -> String:
	var l: Dictionary = bid.lot
	var who := str(bid.lead)
	l.price = float(bid.price)
	if who == "":
		l.to = "none"
		if str(l.seller) == "you":
			l.to = "back"
		return "unsold"
	l.to = who
	var s := st()
	if str(l.seller) == "you":
		_paid(l)
	if who == "you":
		_win(l)
	else:
		if bid.log.any(func(b): return str(b[0]) == "you"):
			s.lost = int(s.lost) + 1
		s.flown[who] = {"hull": int(l.hull), "paint": str(l.paint)}
		if Refit.paint_def(str(l.paint)).has("model"):
			s.one[str(l.paint)] = who
	return "sold"

## Nobody waits for you: the rest of the bidding in one go, once you are out.
func skip() -> String:
	var got := ""
	while not bid.is_empty() and not you_in() and got not in ["sold", "unsold"] and not bool(bid.over):
		got = step_bid(0.5)
	return got

## The room moves on: the lot is done with.
func finish():
	bid = {}

func _win(l: Dictionary):
	var s := st()
	var i := int(l.hull)
	var key := str(l.paint)
	g.S.credits = float(g.S.credits) - float(l.price)
	s.spent = float(s.spent) + float(l.price)
	s.won = int(s.won) + 1
	if g.S.hull_owned.has(i):
		g.ownership.st().spares[str(i)] = g.ownership.spares(i) + 1
	else:
		g.S.hull_owned.append(i)
		g.logbook.came(i, "Won at a ship auction for ₢%s." % g.fmt(float(l.price)))
	g.purchases.refit.give(i, key)
	g.purchases.refit.add_works(i, l.get("works", []))
	if Refit.paint_def(key).has("model"):
		s.one[key] = "you"
		if key == "lot_noname":
			s.code = CODE_AFTER
			s.calls = []
	var mend := minf(mend_cost(l), float(g.S.credits))
	l.mend = mend
	g.S.credits = float(g.S.credits) - mend
	g.ship.compute()
	if g.get("home") != null and g.home.has_method("sync_bays"):
		g.home.sync_bays()
	g.audio.play("upgrade", g.S.player)

# --------------------------------------------------------- your own ships

## The ships you can put up: [hull, ...]. Not the one you fly, a rental, one you
## earned or one out on a claim.
func can_sell() -> Array:
	var out: Array = []
	for h in g.S.hull_owned:
		var i := int(h)
		if g.ownership.is_starter(i) or g.laurels.earned_only(i) or g.purchases.rentals.is_rented(i) or i == int(g.S.hull_id) and g.ownership.free_copies(i) < 1:
			continue
		if g.ownership.free_copies(i) >= 1 and not (g.flagship.is_parked() and int(g.flagship.parked().hull) == i):
			out.append(i)
	return out

## The colours that go with it: the last of its kind takes what it wears.
func goes_with(i: int) -> String:
	return Refit.paint_of(g.S, i) if g.ownership.copies(i) == 1 else ""

## And its built-in modifications.
func works_with(i: int) -> Array:
	return (Refit.works_of(g.S, i).have as Array).duplicate() if g.ownership.copies(i) == 1 else []

func own_worth(i: int) -> float:
	return round_to(worth(i, goes_with(i), mini(works_with(i).size(), Refit.WORKS_ON)) * OWN)

## Put one of your ships up as the next lot. Returns its number or -1.
func put_up(h: String, i: int) -> int:
	if not bid.is_empty() or not can_sell().has(i):
		return -1
	var c := sale(h)
	var l := {"hull": i, "paint": goes_with(i), "works": works_with(i), "worth": own_worth(i), "finds": {}, "seen": [], "limit": 0.0, "to": "", "price": 0.0, "seller": "you"}
	c.lots.append(l)
	return c.lots.size() - 1

func _paid(l: Dictionary):
	var i := int(l.hull)
	var got := roundf(float(l.price) * (1.0 - FEE))
	g.S.credits = float(g.S.credits) + got
	st().made = float(st().made) + got
	st().sold = int(st().sold) + 1
	if g.ownership.spares(i) > 0:
		g.ownership.st().spares[str(i)] = g.ownership.spares(i) - 1
	else:
		g.S.hull_owned.erase(i)
		g.purchases.refit.strip(i)
	if g.get("home") != null and g.home.has_method("sync_bays"):
		g.home.sync_bays()

# ------------------------------------------------- what comes of it later

## The ship a rival won last ({} for none), for whoever draws them.
func flown_by(who: String) -> Dictionary:
	return st().flown.get(who, {})

## A rival who may be docked at a station now, in the ship they won:
## {who, hull, paint, name}, or {}. fits: which hulls the bay takes. Likelier
## where ships are auctioned.
func guest(wi: int, fits: Callable) -> Dictionary:
	if rng.randf() > (0.6 if house_at(g.db.system_of(wi)) != "" else 0.2):
		return {}
	var out: Array = []
	for who in st().flown:
		var f: Dictionary = st().flown[who]
		if about(who) and fits.call(int(f.hull)):
			out.append({"who": who, "hull": int(f.hull), "paint": str(f.paint), "name": "%s's %s" % [str(RIVALS[who].name), title(f, g.db)]})
	return out[rng.randi() % out.size()] if not out.is_empty() else {}

## Still alive, and nobody has taken their place.
func about(who: String) -> bool:
	return RIVALS.has(who) and (g.people == null or int(g.people.rec(who).get("gen", 0)) == 0) and not (who == "marr" and g.story.flag("marr_dead"))

## A rival who flies with you comes in what they won, if it is no freighter.
func wear(s: Dictionary, who: String):
	var f := flown_by(who)
	if f.is_empty() or not str(g.db.hull(int(f.hull)).cls) in ["S", "M"]:
		return
	s.model = "vx_ship_" + str(g.db.hull(int(f.hull)).key)
	s.sc = g.traffic.scale_of(str(s.model))
	if str(f.paint) != "":
		s.coat = str(f.paint)
		s.coat_hull = int(f.hull)

## No Name's hidden hold: units, once its code is found.
func secret_hold() -> int:
	var p := Refit.paint_def(Refit.paint_of(g.S, int(g.S.hull_id)))
	return int(p.get("hold", 0)) if int(st().code) < 0 else 0

## You docked: in No Name, somebody may remember the ship.
func on_dock(wi: int):
	var s := st()
	if int(s.code) <= 0 or Refit.paint_of(g.S, int(g.S.hull_id)) != "lot_noname" or s.calls.has(wi):
		return
	s.calls.append(wi)
	s.code = int(s.code) - 1
	if int(s.code) > 0:
		g.notify("A dockhand looks twice at your ship and says nothing", COL)
		return
	s.code = -1
	g.S.credits = float(g.S.credits) + 12000.0
	g.notify("An old deckhand remembers this ship, and the code to its hidden hold. There were ₢12,000 still in it", COL)

func career_lines() -> Array:
	var s := st()
	if int(s.won) + int(s.sold) == 0:
		return []
	return ["Ship auctions", "Won %d for ₢%s  //  sold %d for ₢%s" % [int(s.won), g.fmt(float(s.spent)), int(s.sold), g.fmt(float(s.made))]]
