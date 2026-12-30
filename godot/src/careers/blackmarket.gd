extends RefCounted
## Black Market Contracts. Reached as g.bmarket. The illegal half of the
## contracts board: when it opens, the crimes that go up on it beside the
## Back Room's old jobs, and what is lying there to be stolen.
##
##  * It opens after NEED regular missions of any kind (bus `contract`), with a
##    call from a fixer. ground.hidden_lock() asks why() and every board follows.
##  * CRIMES are the ordinary on-foot missions seen from the other side: a type
##    from ground.gd TYPES, played as it is, with its own name, victims and
##    place. A row with `outlaws` robs people no police would help.
##  * roll_stash() fills m.stash {hold id: units}, stacked in the goal room by
##    derelict.gd gen_stash(). Drugs come as a load, a stash or a huge stash
##    (SIZES); your robots carry off what fits your hold.
##
## Add a crime: a row in CRIMES. Save (stores "bmarket"): {done, open}.

const NEED := 3
const BOARD := 3
## Space jobs that are crimes (side_jobs.gd, merc.gd): posted here too.
const SPACE := ["plunder", "satheft", "rivallab", "prize", "lift", "heist"]
const COL := Color("#c79bff")
## Units in a find of drugs, and how likely each is by mission tier (1-5).
const PACKET := [2, 10]
const LOAD := [20, 60]
const SIZES := {"load": LOAD, "stash": [80, 200], "huge": [300, 800]}
const ODDS_STASH := [0.0, 0.25, 0.35, 0.45, 0.5, 0.5]
const ODDS_HUGE := [0.0, 0.03, 0.05, 0.08, 0.12, 0.16]
const DRUGS := ["starsalt", "driftmoss", "burnrush"]
## Where a rival has their lab (stations/drug_lab.gd LABS): what it is, and what they make.
const LABS := {"tunnels": ["an old mine", "driftmoss"], "farm": ["the hold of a dead freighter", "driftmoss"], "kitchen": ["a dry bunker", "starsalt"], "works": ["an abandoned engine hall", "burnrush"]}
const LAB_TRUST := 10.0
const GOODS := ["cores", "meds", "parts", "textiles"]
const SIZE_TEXT := {"load": "a few crates", "stash": "a proper stash", "huge": "more than most ships can carry"}

const CRIMES := {
	"crew_store": {"type": "rob", "name": "Rob the crew", "foes": ["bandit", "rust", "wrecker"], "theme": "cave", "pay": 0.6, "stash": "drugs", "outlaws": true,
		"desc": "%s keep what they sell in a cave at %s. Get in, have your loader robots carry it out, and be gone. They won't call the police."},
	"depot": {"type": "rob", "name": "Empty the storeroom", "foes": ["guard"], "theme": "facility", "pay": 0.9, "stash": "goods",
		"desc": "%s watch a company storeroom at %s, full of goods somebody else would like to sell. If nobody raises the alarm, nobody knows it was you."},
	"lockup": {"type": "rob", "name": "The customs lock-up", "foes": ["guard"], "theme": "facility", "pay": 0.7, "stash": "seized", "tier": 3,
		"desc": "Everything customs has seized this year is sitting at %2$s, waiting to be burned. %1$s have the keys. Take it back before they do."},
	"main_store": {"type": "strike", "name": "Hit the main store", "foes": ["bandit", "rust"], "theme": "bunker", "pay": 1.0, "stash": "drugs", "outlaws": true, "tier": 2,
		"desc": "%s keep their whole supply in a bunker at %s, with ships on guard. Break the picket, burn the place, and carry off what you can first."},
	"rival_lab": {"type": "raid", "name": "Burn the rival lab", "foes": ["bandit", "wrecker"], "theme": "bunker", "pay": 1.35, "stash": "load", "outlaws": true,
		"desc": "%s are cooking at %s and selling on somebody else's streets. Plant three charges. What's already cooked is yours."},
	"hit_lab": {"type": "rob", "scene": "druglab", "name": "Hit the lab", "foes": ["bandit"], "pay": 1.5, "stash": "drugs", "outlaws": true, "tier": 2,
		"desc": "Get the key to the back room, beat the bosses in it, and burn the place room by room on your way out. Your robots can have the drugs first."},
	"hold_lab": {"type": "defend", "name": "Hold the lab", "foes": ["guard"], "pay": 1.7,
		"desc": "The cooks at %2$s need one more hour. %1$s have the address and are on their way. Keep them out until the batch is done."},
	"deck": {"type": "store", "name": "Rob the storage deck", "foes": ["guard"], "pay": 0.8, "tier": 2,
		"desc": "%s watch the storage deck under %s. Slip in by the maintenance hatch, or blow the freight lock and be quick. Open the loading lock and send out what the buyer wants. Anything more is yours."},
	"spring": {"type": "hostage", "name": "Get our people out", "foes": ["guard"], "pay": 1.9,
		"desc": "%s are holding some of the crew in an old mine at %s until the police come. Cut them loose and walk them out first."},
}

var g
var store_key := "bmarket"

func _init(game):
	g = game

func connect_bus():
	g.bus.contract.connect(_on_contract)

func store_default() -> Dictionary:
	return {"done": 0, "open": false}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ----------------------------------------------------------- when it opens

## Regular missions still to do. On-foot jobs an older save finished count.
func left() -> int:
	if bool(st().open):
		return 0
	return maxi(0, NEED - maxi(int(st().done), int(g.ground.st().done)))

func why() -> String:
	var n := left()
	return "" if n <= 0 else "Nobody knows you yet: finish %d more regular mission%s" % [n, "" if n == 1 else "s"]

func _on_contract(info: Dictionary):
	if str(info.get("state", "")) != "done" or bool(info.get("illegal", false)) or is_ours(str(info.get("kind", ""))):
		return
	st().done = int(st().done) + 1
	if not bool(st().open) and left() <= 0:
		st().open = true
		g.comms.say("A fixer", "UNKNOWN CALLER", "You finish what you start. People notice. I have work that isn't on the regular board. It's in your Wristlink now, under Black Market. Don't get caught.", COL)
		g.notify("Black Market Contracts are open", COL)

# ------------------------------------------------------------- the crimes

## Crimes for the board: always one robbery you can take, then two others.
func board(salt: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(["bmarket", salt, int(g.S.current)])
	var out: Array = []
	var used := {}
	for tries in range(24):
		if out.size() >= BOARD:
			break
		var m := offer(r, ["crew_store", "depot"][r.randi() % 2] if out.is_empty() else "", out.is_empty())
		if not used.has(m.crime):
			used[m.crime] = true
			out.append(m)
	return out

## Is this space job (jobs.gd) one of ours?
func is_ours(kind: String) -> bool:
	return kind in SPACE

## A crime for the board. force: a CRIMES key; yours: one you can take now.
## opts: a crew's own job (crew_work.gd) brings its row, worlds (ws) and tier.
func offer(r: RandomNumberGenerator, force := "", yours := false, opts := {}) -> Dictionary:
	var gr = g.ground
	var tier: int = clampi(g.dilemmas.tier_for(true, gr.fit_tier(gr.roll_tier())), 1, gr.MAX_TIER)
	if yours:
		tier = mini(tier, gr.top_tier())
	tier = int(opts.get("tier", tier))
	var ws: Array = opts.get("ws", gr.worlds_here())
	var decks: Array = ws.filter(func(w): return g.sraid.here(int(w)))
	if decks.is_empty() and force == "deck":
		force = ""
	var keys: Array = CRIMES.keys().filter(func(k): return int(CRIMES[k].get("tier", 1)) <= tier and (str(k) != "deck" or not decks.is_empty()))
	var k: String = force if force != "" else str(keys[r.randi() % keys.size()])
	var c: Dictionary = CRIMES.get(k, {}) if (opts.get("row", {}) as Dictionary).is_empty() else opts.row
	var foe: String = c.foes[r.randi() % (c.foes as Array).size()]
	if str(c.type) == "store":
		ws = decks
	var wi := int(ws[r.randi() % ws.size()])
	var site: String = gr.SITE_NAMES[r.randi() % gr.SITE_NAMES.size()] if str(c.type) != "store" else g.sraid.site(wi)
	var s: Dictionary = gr.st()
	s.seq = int(s.seq) + 1
	var m := {"id": "g%d" % int(s.seq), "type": str(c.type), "crime": k, "illegal": true, "foe": foe, "tier": tier, "wi": wi,
		"reward": g.pay.tidy(minf(gr.MAX_PAY, gr.pay_for(tier) * float(c.pay) * g.dilemmas.pay_mult(true))), "seed": r.randi(), "site": site,
		"name": "%s: %s" % [str(c.name), site], "desc": _text(str(c.desc), str(gr.FOES[foe].name), site)}
	for f in ["scene", "site"]:
		if c.has(f):
			m[f] = str(c[f])
	if c.has("theme"):
		m.theme = str(c.theme)
	if bool(c.get("outlaws", false)):
		m.outlaws = true
	if k == "hit_lab":
		_fit_lab(m, r, str(opts.get("lab", "")))
	if c.has("stash"):
		roll_stash(m, str(c.stash), r)
		if m.has("lab"):       # they make one thing
			m.stash = {"illicit:" + str(LABS[m.lab][1]): units(m)}
		m.desc += " There should be %s there." % SIZE_TEXT[str(m.haul)]
	if str(c.type) == "defend":
		m.took = true          # you are shooting at company security in the open
	if str(c.type) == "store":
		g.sraid.fit(m)
	gr.extras(m)
	return m

## Which lab, and which crew wants it gone. A dead freighter only where nobody
## would have towed it away.
func _fit_lab(m: Dictionary, r: RandomNumberGenerator, lab: String):
	var out: bool = not g.universe.lawful(g.db.system_of(int(m.wi)))
	var ks: Array = LABS.keys().filter(func(k): return out or str(k) != "farm")
	m.lab = lab if lab != "" else str(ks[r.randi() % ks.size()])
	var crews: Array = g.crewwork.LADDER.keys().filter(func(c): return not g.orgs.hostile(c))
	m.client = str(crews[r.randi() % crews.size()]) if not crews.is_empty() else ""
	m.fc_open = true               # the only lock is the bosses' own
	var who: String = str(g.crewwork.LADDER[m.client].who) if m.client != "" else "Somebody who won't say"
	m.desc = "%s wants a rival's lab gone. It's in %s at %s. %s" % [who, LABS[m.lab][0], m.site, m.desc]

## The crew that sent you to a lab thinks better of you for it.
func paid(m: Dictionary):
	if str(m.get("client", "")) != "":
		g.orgs.change(str(m.client), LAB_TRUST, "a rival's lab")

static func _text(s: String, who: String, site: String) -> String:
	if "%1$s" in s:
		return s.replace("%1$s", who).replace("%2$s", site)
	return s % [who, site] if s.count("%s") == 2 else s

## m.stash and m.haul (its size). what: drugs, seized (never small), load, goods.
func roll_stash(m: Dictionary, what: String, r: RandomNumberGenerator):
	var t := clampi(int(m.tier), 1, 5)
	var x := r.randf()
	var size := "huge" if x < float(ODDS_HUGE[t]) else ("stash" if x < float(ODDS_HUGE[t]) + float(ODDS_STASH[t]) else "load")
	if what == "load":
		size = "load"
	elif what == "seized" and size == "load":
		size = "stash"
	var band: Array = SIZES[size]
	var n := r.randi_range(int(band[0]), int(band[1]))
	var pool: Array = GOODS.map(func(k): return "goods:" + k) if what == "goods" else DRUGS.map(func(k): return "illicit:" + k)
	var a: String = pool[r.randi() % pool.size()]
	var b: String = pool[r.randi() % pool.size()]
	var main := int(n * r.randf_range(0.6, 0.85)) if a != b else n
	m.haul = size
	m.stash = {a: main}
	if a != b:
		m.stash[b] = n - main
	if what == "seized":
		m.stash["goods:meds"] = r.randi_range(4, 16)

static func units(m: Dictionary) -> int:
	var n := 0
	for k in m.get("stash", {}):
		n += int(m.stash[k])
	return n

## A stash wants room in your hold before you go in.
func board_lock(m: Dictionary) -> String:
	if not str(m.get("type", "")) in ["rob", "store"] or units(m) <= 0:
		return ""
	for k in m.stash:
		if g.hold.open_room(str(k)) >= 3:
			return ""
	return "Make room in your hold first"
