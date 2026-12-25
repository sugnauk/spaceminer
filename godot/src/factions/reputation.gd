extends RefCounted
## Faction reputation (v0.26, ticket #102): one ladder of named ranks for
## every faction you deal with. The AI factions (Aurelian Concord, Rustbanner
## Clans, Vharr Swarm) keep their standing in S.standing, -100 to +100
## (factions.gd), read as six ranks: Hostile, Unfriendly, Neutral, Friendly,
## Trusted, Honoured.
##
## The old contract divisions (Kepler Mining Authority, Halvorsen Heavy
## Industries, Meridian Research Institute, Free Haulers Guild) had a ladder
## of their own in S.rep. Since the 2026-12 audit they are Concord bodies:
## organisations in orgs.gd (DIVISIONS maps the old keys), and the board
## work they post is Concord work (o.faction "concord", o.org the body), so
## it moves Concord standing, Concord tiers and Concord power (influence.gd).
## store_migrate folds old saves in (see there).
##
## What moves it:
##  * missions: the board (economy.complete), merc contracts, cargo hauls,
##    plot contracts, rescues, cleared orbital sites and on-foot contracts
##    raise rep with whoever posted the work and cost rep with the faction
##    the work hurt (pirates and outcasts are nobody's; Vharr kills cost
##    Vharr rep, smuggling earns the Clans'). Since task 6.6 the law loses
##    no rep over smuggling it never saw: only witnessed crimes cost it.
##    Organisations below faction level (guilds, syndicates, settlements,
##    customs) keep their own scores in orgs.gd.
##    Contract events arrive on the bus (bus.contract); board missions call
##    on_board_mission.
##  * crimes: every crime the law sees costs rep with the faction that
##    polices that space, and with the victim's faction.
##  * crime stat: while you are wanted, lawful factions cap how far they
##    trust you (wanted 2: Friendly at best, 3: Neutral, 4+: Unfriendly).
##    Rep is not lost: clear your record and the cap lifts.
## What it unlocks:
##  * mission tiers (Priority at Friendly, Elite at Trusted, jobs.gd) and
##    each faction's own job lines at Friendly, Trusted and Honoured;
##  * discounts at stations the faction runs: 3% / 6% / 10% at Friendly /
##    Trusted / Honoured, on the station's shops and its ship sales;
##  * Hostile factions refuse service at their stations, post you no work,
##    and (AI factions) attack you on sight (combat.hostile).
##
## State: S.reputation (store) for the change log and counters; the values
## themselves stay in S.standing (organisations: S.orgs).

var g
var store_key := "reputation"

const RANKS := ["Hostile", "Unfriendly", "Neutral", "Friendly", "Trusted", "Honoured"]
const RANK_COL := ["#ff4a3a", "#ff9a4a", "#c9d3dc", "#3ee8d8", "#8fe07a", "#ffd27a"]
## Lower bound of each rank from Unfriendly up (Hostile is everything below),
## in AI standing (-100..100).
const AI_STEPS := [-50.0, -15.0, 15.0, 50.0, 80.0]
const AI_RANGE := [-100.0, 100.0]
## The old divisions' rep points (S.rep) and where they live now.
const DIV_STEPS := [-300.0, 0.0, 100.0, 300.0, 600.0]
const DIVISIONS := {"gov": "kma", "corp": "halvorsen", "sci": "meridian", "guild": "haulers"}
## A Concord body's board work: its reward.rep goes to the body's org score
## in full and to Concord standing at 1/ORG_PACE (the old division pace).
const ORG_PACE := 6.0
## Station discount per rank (Friendly, Trusted, Honoured).
const DISCOUNT := [0.0, 0.0, 0.0, 0.03, 0.06, 0.10]
## Best rank a lawful faction allows at each crime stat (0..5).
const CRIME_CAP := [5, 5, 3, 2, 1, 1]
const LAWFUL := ["concord"]
## Rep effects, in AI standing points.
const MISSION_GAIN := 3.0
const MISSION_FAIL := 2.0
const RIVAL_LOSS := 1.5
const LINE_BONUS := 2.0
const HONOURED_BONUS := 4.0
const CRIME_FINE_LOSS := 1.0      # a fine-level offence
const CRIME_LEVEL_LOSS := 4.0     # per wanted level the crime adds
const VICTIM_LOSS := {"assault": 4.0, "murder": 10.0, "piracy": 6.0, "hunter_kill": 6.0}

## Each faction's own job lines: posted on the mission board once you reach
## the rank. kind is the board mission they run as, tier the job tier (pay
## and danger follow it, as for any job). Keyed by AI faction or by a Concord
## body (orgs.gd): a body's lines open at your rank with its faction.
## Job lines post on the shared tier scale (tiers.gd): Friendly lines are
## Hard, Trusted Veteran, Honoured Elite.
const LINES := {
	"concord": [
		{"id": "concord_relic", "rank": 3, "name": "Relic Survey", "kind": "prospect", "tier": 2},
		{"id": "concord_purge", "rank": 4, "name": "Swarm Purge", "kind": "jumpers", "tier": 3},
		{"id": "concord_vanguard", "rank": 5, "name": "Vanguard Hunt", "kind": "jumpers", "tier": 4}],
	"rust": [
		{"id": "rust_scrap", "rank": 3, "name": "Scrap Rights", "kind": "salvage", "tier": 2},
		{"id": "rust_strike", "rank": 4, "name": "Deep-Belt Strike", "kind": "extract", "tier": 3},
		{"id": "rust_chest", "rank": 5, "name": "Clan War-Chest", "kind": "extract", "tier": 4}],
	"kma": [
		{"id": "gov_charter", "rank": 3, "name": "Survey Charter", "kind": "prospect", "tier": 2},
		{"id": "gov_order", "rank": 4, "name": "Authority Ore Order", "kind": "extract", "tier": 3},
		{"id": "gov_strike", "rank": 5, "name": "Authority Strike Team", "kind": "jumpers", "tier": 4}],
	"halvorsen": [
		{"id": "corp_salvage", "rank": 3, "name": "Halvorsen Salvage", "kind": "salvage", "tier": 2},
		{"id": "corp_rare", "rank": 4, "name": "Rare Extraction", "kind": "extract", "tier": 3},
		{"id": "corp_heavy", "rank": 5, "name": "Heavy Extraction", "kind": "extract", "tier": 4}],
	"meridian": [
		{"id": "sci_field", "rank": 3, "name": "Field Survey", "kind": "prospect", "tier": 2},
		{"id": "sci_wreck", "rank": 4, "name": "Wreck Study", "kind": "salvage", "tier": 3},
		{"id": "sci_anomaly", "rank": 5, "name": "Deep Anomaly", "kind": "prospect", "tier": 4}],
	"haulers": [
		{"id": "guild_cover", "rank": 3, "name": "Convoy Cover", "kind": "jumpers", "tier": 2},
		{"id": "guild_bulk", "rank": 4, "name": "Bulk Charter", "kind": "salvage", "tier": 3},
		{"id": "guild_charter", "rank": 5, "name": "Guild Charter", "kind": "jumpers", "tier": 4}],
}
const LINE_CHANCE := 0.3

var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 26102

func connect_bus():
	g.bus.contract.connect(_on_contract)
	g.bus.cargo_sold.connect(_on_sold)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"log": [], "gained": 0.0, "lost": 0.0, "lines_done": 0, "refused": 0, "hardest": {}}

## The old divisions (S.rep) fold into the Concord (2026-12 audit). Keyed
## on the old S.rep being there, so it runs once whatever the save version:
##  * each division's points become its Concord body's org score (orgs.gd
##    uses the same points scale);
##  * your best division rank carries to the Concord: standing is raised to
##    at least that rank's floor, so no tier you had earned closes;
##  * board offers and running missions posted by a division become Concord
##    work for its body, and change-log lines follow.
func store_migrate(s: Dictionary, _from_version: int):
	var r = s.get("rep", null)
	if not r is Dictionary:
		s.erase("rep")
		return
	if not s.get("orgs") is Dictionary:
		s.orgs = {"rep": {}, "log": []}
	if not s.orgs.get("rep") is Dictionary:
		s.orgs.rep = {}
	var best := 0
	for k in r:
		var org := str(DIVISIONS.get(str(k), ""))
		if org == "":
			continue
		var v := clampf(float(r[k]), -600.0, 900.0)
		s.orgs.rep[org] = v
		var rk := 0
		for i in range(DIV_STEPS.size()):
			if v >= float(DIV_STEPS[i]) - 0.0001:
				rk = i + 1
		best = maxi(best, rk)
	if best >= 3:
		if not s.get("standing") is Dictionary:
			s.standing = {}
		var floor_v := float(AI_STEPS[best - 1])
		var cur := float(s.standing.get("concord", g.factions.def("concord").get("start", 0.0)))
		s.standing.concord = maxf(cur, floor_v)
	var c = s.get("contracts", {})
	if c is Dictionary:
		for key in ["offers", "active"]:
			for o in c.get(key, []):
				if o is Dictionary and DIVISIONS.has(str(o.get("faction", ""))):
					o.org = DIVISIONS[str(o.faction)]
					o.faction = "concord"
	var st = s.get(store_key, {})
	if st is Dictionary:
		for e in st.get("log", []):
			if e is Dictionary and DIVISIONS.has(str(e.get("key", ""))):
				e.key = "concord"
				e.d = snappedf(float(e.get("d", 0.0)) / ORG_PACE, 0.1)
	s.erase("rep")

func st() -> Dictionary:
	return g.stores.section(self)

# --------------------------------------------------------------- factions

## Every faction with a reputation.
func keys() -> Array:
	var out: Array = []
	for d in g.factions.DEFS:
		out.append(str(d.key))
	return out

func is_ai(key: String) -> bool:
	return g.factions.is_ai(key)

func known(key: String) -> bool:
	return keys().has(key)

func name_of(key: String) -> String:
	return g.economy.faction_name(key) if g.economy != null else key

func color(key: String) -> Color:
	return g.factions.color(key) if is_ai(key) else Color("#9fd3ff")

func lawful(key: String) -> bool:
	return LAWFUL.has(key)

## The stored value: AI standing.
func value(key: String) -> float:
	return g.factions.standing(key) if is_ai(key) else 0.0

func steps(_key: String) -> Array:
	return AI_STEPS

## Rank from the value alone (0 Hostile .. 5 Honoured).
func raw_rank(key: String) -> int:
	var v := value(key)
	var s: Array = steps(key)
	var r := 0
	for i in range(s.size()):
		if v >= float(s[i]) - 0.0001:
			r = i + 1
	# AI standing at exactly -50 is already hostile in combat
	if v <= float(s[0]):
		r = 0
	return r

## Best rank your crime stat allows with this faction (5 = no cap).
func cap(key: String) -> int:
	if not lawful(key) or g.get("law") == null:
		return 5
	return int(CRIME_CAP[clampi(g.law.max_wanted(), 0, CRIME_CAP.size() - 1)])

## The rank that counts: the value's rank, capped by your crime stat.
func rank(key: String) -> int:
	return mini(raw_rank(key), cap(key))

func rank_name(key: String) -> String:
	return RANKS[rank(key)]

func capped(key: String) -> bool:
	return raw_rank(key) > cap(key)

func hostile(key: String) -> bool:
	return known(key) and rank(key) == 0

## 0..1 through the current rank, toward the next.
func progress(key: String) -> float:
	var s: Array = steps(key)
	var r := raw_rank(key)
	var lo: float = float(AI_RANGE[0]) if r == 0 else float(s[r - 1])
	var hi: float = float(AI_RANGE[1]) if r >= s.size() else float(s[r])
	return clampf((value(key) - lo) / maxf(1.0, hi - lo), 0.0, 1.0)

## Points to the next rank ("" at the top).
func next_text(key: String) -> String:
	var r := raw_rank(key)
	var s: Array = steps(key)
	if r >= s.size():
		return "Top rank"
	var need := float(s[r]) - value(key)
	return "%d to %s" % [ceili(need), RANKS[r + 1]]

## What a rank unlocks with a faction, for the Reputation panel.
func unlocks(key: String, r: int) -> Array:
	var out: Array = []
	match r:
		0:
			out.append("Refuses service and posts no work" + (", attacks on sight" if is_ai(key) else ""))
		1:
			out.append("Standard missions only")
		2:
			out.append("Standard missions")
		3:
			out.append("Priority missions")
		4:
			out.append("Elite missions")
	if DISCOUNT[r] > 0.0 and not stations_of(key).is_empty():
		out.append("%d%% off at %s" % [int(round(DISCOUNT[r] * 100.0)), ", ".join(stations_of(key))])
	for lk in LINES:
		if line_fac(str(lk)) != key:
			continue
		for ln in LINES[lk]:
			if int(ln.rank) == r:
				out.append("Job line: " + str(ln.name) + ("" if lk == key else " (%s)" % g.orgs.name_of(str(lk))))
	if g.legacy.perk(key, r) != "":
		out.append(g.legacy.perk(key, r))
	if key == "vharr" and r >= 1:
		out.append("The Swarm never rises above Unfriendly")
	return out

# --------------------------------------------------------------- changing

## Change a faction's rep by `delta` standing points. why: shown in the
## change log and on rank changes.
func change(key: String, delta: float, why := "") -> float:
	if not known(key) or delta == 0.0:
		return 0.0
	var before := raw_rank(key)
	var moved: float = g.factions.change(key, delta, "")
	if moved == 0.0:
		return 0.0
	var s := st()
	if moved > 0.0:
		s.gained = float(s.gained) + moved
	else:
		s.lost = float(s.lost) - moved
	if why != "":
		var lg: Array = s.log
		lg.append({"key": key, "d": snappedf(moved, 0.1), "why": why, "t": float(g.S.play_time)})
		if lg.size() > 20:
			lg.pop_front()
	var after := raw_rank(key)
	if after != before and why != "":
		g.notify("%s: you are now %s (%s)" % [name_of(key), RANKS[after], why], color(key) if after > before else Color("#ff8a4a"))
	return moved

## Rep the AI faction gained directly (gifts): tell the log without moving
## it again.
func note(key: String, moved: float, why: String):
	if moved == 0.0:
		return
	var lg: Array = st().log
	lg.append({"key": key, "d": snappedf(moved, 0.1), "why": why, "t": float(g.S.play_time)})
	if lg.size() > 20:
		lg.pop_front()

# ---------------------------------------------------------------- places

## Who runs the station in a system ("" = independent).
func station_faction(si: int) -> String:
	if si < 0 or si >= g.db.systems.size():
		return ""
	var ship := aboard()
	if ship != "" and si == here():
		return ship
	if g.db.is_home(si):
		return ["concord", "rust", "concord", "rust", "concord"][si % 5]
	var own: String = g.galaxy.sovereign(si)    # staff stay on under an occupier
	if own == "vharr":
		return "rust"      # the Clans run the freeports in Swarm space
	if g.factions.is_ai(own):
		return own
	return ""          # independent: its organisations (orgs.gd) run it

## The fleet whose mothership or war base you are on ("" for none).
func aboard() -> String:
	var ex = g.get("exchange")
	if ex == null or ex.node == null or not "opts" in ex.node:
		return ""
	return str(ex.node.opts.get("mother", "")).get_slice(":", 1) if ex.node.opts.has("mother") else ""

## Who polices a system ("" in the Outer Rim).
func law_faction(si: int) -> String:
	if si < 0 or not g.universe.lawful(si):
		return ""
	var f := station_faction(si)
	if f == "":
		return ""    # independent: its organisations mind crime (orgs.gd)
	return f if lawful(f) else "concord"

func here() -> int:
	return g.db.system_of(int(g.S.current))

## Docked or walking a station (where station prices apply).
func docked() -> bool:
	if g.get("scenes") != null and g.scenes.in_mode():
		return true
	return g.fuel.at_station()

## Station names a faction runs in the home cluster, for the panel.
func stations_of(key: String) -> Array:
	var out: Array = []
	for si in range(mini(5, g.db.systems.size())):
		if station_faction(si) == key:
			out.append(str(g.universe.station_name(si)))
	return out

## Discount at this system's station from its owner's view of you.
func discount(si := -1) -> float:
	if si < 0:
		si = here()
	var f := station_faction(si)
	var od: float = g.orgs.shop_discount(si) if g.get("orgs") != null else 0.0
	if g.dens.aboard() != "":
		return g.dens.shop_cut()   # a criminal base: nobody's station, its own prices
	od += g.runs.port_discount(si)
	if f == "":
		return od
	return maxf(float(DISCOUNT[rank(f)]), od) + g.runs.discount(f)

## Discount that applies right now (0 unless docked).
func discount_here() -> float:
	return discount() if docked() else 0.0

## Why this station won't serve you ("" when it will).
func refusal(si := -1) -> String:
	if g.dens.aboard() != "":
		return ""      # a criminal base answers to nobody outside (its dock asks its own)
	if si < 0:
		si = here()
	var f := station_faction(si)
	if f != "" and hostile(f):
		return "%s won't deal with you (Hostile)" % name_of(f)
	# task 6.6: the organisation running the dock
	if g.get("orgs") != null:
		return g.orgs.dock_refusal(si)
	return ""

## Shop display hook (shop_items.info): refusal and discount.
func shop_adjust(d: Dictionary, item: Dictionary):
	var k := str(item.get("kind", ""))
	if k in ["wardrobe", "chair", "rack", "lawdesk"]:
		return
	var why := refusal()
	if why != "":
		if str(d.lock) == "":
			d.lock = why
		return
	var dc := discount()
	if dc > 0.0 and float(d.price) > 0.0 and k != "hull" and not bool(d.owned):
		d.price = roundf(float(d.price) * (1.0 - dc))
		d.desc = str(d.desc) + (" No papers, no taxes: -%d%%." % int(round(dc * 100.0)) if g.dens.aboard() != "" else " %s discount: -%d%%." % [RANKS[rank(station_faction(here()))], int(round(dc * 100.0))])

## Buy through `f` (a purchase that charges the full price itself) at this
## station's discount: the discount is fronted so you can afford the
## discounted price, then settled to exactly the discounted amount.
func buy_discounted(f: Callable, full_price: float) -> bool:
	if refusal() != "":
		st().refused = int(st().refused) + 1
		return false
	var dc := discount()
	if dc <= 0.0 or full_price <= 0.0:
		return bool(f.call())
	var before := float(g.S.credits)
	var front := full_price * dc
	g.S.credits = before + front
	var ok := bool(f.call())
	if not ok:
		g.S.credits = float(g.S.credits) - front
		return false
	var spent := before + front - float(g.S.credits)
	g.S.credits = before - spent * (1.0 - dc)
	return true

# -------------------------------------------------------------- missions

## A finished board mission's gain for its poster (economy.complete): an
## AI faction's own work moves its standing 6 a tier step; a Concord body's
## work (o.org) pays reward.rep into the body's org score and 1/ORG_PACE of
## it into its faction's standing.
func board_gain(o: Dictionary) -> float:
	var fac := str(o.get("faction", ""))
	if not is_ai(fac):
		# a group that posts under its own name (Gallows Rock's crews)
		return g.orgs.change(fac, float(o.get("reward", {}).get("rep", 0.0)), "mission") if g.get("orgs") != null and g.orgs.known(fac) else 0.0
	var d := 6.0 * (1.0 + 0.5 * int(o.get("tier", 0)))
	var org := str(o.get("org", ""))
	if org != "" and g.get("orgs") != null and g.orgs.known(org):
		var pts := float(o.get("reward", {}).get("rep", 0.0))
		g.orgs.change(org, pts, "mission")
		d = pts / ORG_PACE
	return change(fac, d, "mission")

## A board mission failed (jobs.fail): its poster thinks less of you.
func board_fail(o: Dictionary):
	var fac := str(o.get("faction", ""))
	var org := str(o.get("org", ""))
	if org != "" and g.get("orgs") != null:
		g.orgs.change(org, -g.orgs.FAIL_LOSS, "mission failed")
	change(fac, -MISSION_FAIL, "mission failed")

## A board mission finished (economy.complete) or failed (jobs.fail). The
## poster's own gain is board_gain; this adds the cost to the faction it
## hurt and the bonus for faction job lines.
func on_board_mission(o: Dictionary, done: bool):
	var fac := str(o.get("faction", ""))
	if not done:
		return
	for k in {fac: true, str(o.get("org", "")): true}:
		_note_hard(k, int(o.get("tier", 0)))
	var why := "mission"
	var line := line_def(str(o.get("line", "")))
	if not line.is_empty():
		st().lines_done = int(st().lines_done) + 1
		change(fac, LINE_BONUS + (HONOURED_BONUS if int(line.rank) >= 5 else 0.0), str(line.name))
		why = str(line.name)
	if g.get("orgs") != null:
		g.orgs.on_board(o, here())
	var rival := rival_of(o)
	if rival != "" and rival != fac:
		change(rival, -RIVAL_LOSS, why + " for " + name_of(fac))
	# the same choice shifts faction power (influence.gd)
	if g.get("influence") != null:
		g.influence.on_board(o, rival)

## The hardest contract tier (0-4, tiers.gd) you have finished for a faction
## or organisation, -1 for none: the last upgrade marks ask for it (upgrades.gd).
func hardest(k: String) -> int:
	return int(st().hardest.get(k, -1))

func _note_hard(k: String, tier: int):
	if k != "" and tier > hardest(k):
		st().hardest[k] = tier

## The faction a board mission hurts.
func rival_of(o: Dictionary) -> String:
	if o.has("ckey") and g.get("cjobs") != null:
		return g.cjobs.rival(o)    # conflict contracts name their foe
	if o.has("story") and g.get("story") != null:
		return g.story.rival(o)    # story chains name theirs too
	if o.has("run") or o.has("mate"):
		return ""                  # a named outlaw's crew, whom nobody claims
	match str(o.get("kind", "")):
		"jumpers", "bounty":
			return "vharr"
		"extract":
			return "vharr" if int(o.get("tier", 0)) > 0 else ""
		"blockade":
			return "" if str(o.get("foe", "")) in ["pirates", "hunter"] else str(o.get("foe", ""))
		"plunder", "satheft", "prize", "lift":
			return "concord"
		"rivallab":
			return ""      # pirates cooking for themselves
		"supply", "scout", "warbase", "muster":
			return str(o.get("foe", ""))
	return ""    # raiders on a convoy are pirates, who have no standing

## Contract events from the other careers (bus.contract).
func _on_contract(info: Dictionary):
	var state := str(info.get("state", ""))
	if state != "done" and state != "failed":
		return
	var id := str(info.get("id", ""))
	var kind := str(info.get("kind", ""))
	var si := here()
	if info.has("wi"):
		si = g.db.system_of(int(info.wi))
	var issuer := station_faction(si)
	var rival := ""
	var why := "contract"
	match kind:
		"convoy":
			return    # your own trade convoy: trade.gd raises the partner's standing
		"escort":
			why = "escort contract"
		"bounty":
			issuer = law_faction(si) if law_faction(si) != "" else issuer
			why = "bounty contract"
		"haul":
			why = "cargo haul"
			# step 3: a faction's own supply run counts with that faction
			if str(info.get("fac", "")) != "":
				issuer = str(info.fac)
				why = str(info.get("why", "supply run")).to_lower()
			# task 6.6: a fixer's run counts with their organisation
			# (orgs.gd), not with whoever runs the drop's station
			if str(info.get("contact", "")) != "":
				if state == "done":
					_note_hard(str(info.get("org", "")), int(info.get("grade", 0)))
				return
			if bool(info.get("hidden", false)):
				# laced cargo: the Clans pay for it. The law minds it only
				# if it catches you (law.gd), not as a morality score
				issuer = "rust"
				why = "smuggling run"
		"plot":
			why = "plot contract"
		"rescue":
			why = "rescue"
		"site":
			var site: Dictionary = g.universe.site(id)
			why = str(site.get("name", "site")) + " cleared"
			match str(site.get("kind", "")):
				"hideout":
					issuer = law_faction(si) if law_faction(si) != "" else "concord"
				"nest":
					issuer = "concord"
					rival = "vharr"
				_:
					issuer = law_faction(si)
		"ground":
			if bool(info.get("illegal", false)):
				issuer = "rust"
				why = "back-room job"
			else:
				why = "on-foot contract"
		_:
			if id.begins_with("plot:"):
				why = "plot contract"
	if state == "done":
		# in independent space the organisation that runs the dock remembers it
		_note_hard(issuer if issuer != "" else g.orgs.dock_org(si), int(info.get("grade", 0)))
		_note_hard(str(info.get("org", "")), int(info.get("grade", 0)))
	if issuer == "":
		# independent space: its organisations (orgs.gd) take the credit
		return
	if state == "failed":
		change(issuer, -MISSION_FAIL, why + " failed")
		return
	change(issuer, MISSION_GAIN, why)
	if rival != "" and rival != issuer:
		change(rival, -RIVAL_LOSS, why)
	if g.get("influence") != null:
		g.influence.push(issuer, rival, si, int(info.get("tier", 0)), why[0].to_upper() + why.substr(1))

## Contraband sold at a black market: the Clans like it. The law only minds
## what it catches (task 6.6: no morality score).
func _on_sold(info: Dictionary):
	if not bool(info.get("illegal", false)):
		return
	var n := int(info.get("amount", 0))
	if n <= 0:
		return
	change("rust", minf(3.0, 0.1 * n), "smuggling")

# ---------------------------------------------------------------- crimes

## The law saw a crime (law.on_crime): the faction policing that space and
## the victim's faction both think less of you.
func on_crime(kind: String, si: int, victim: String, levels: int):
	var lf := law_faction(si)
	var loss := CRIME_FINE_LOSS if levels <= 0 else CRIME_LEVEL_LOSS * levels
	var label: String = str(g.law.CRIME_NAMES.get(kind, kind)).to_lower() if g.get("law") != null else kind
	if g.get("orgs") != null:
		g.orgs.on_crime(si, levels, label)
	if lf != "":
		change(lf, -loss, label)
	var vk := victim
	if vk == "police" or vk == "":
		return
	if known(vk) and vk != lf:
		var vl: float = VICTIM_LOSS.get(kind, 0.0)
		if kind in ["police_assault", "police_kill"]:
			vl = 0.0
		if vl > 0.0:
			change(vk, -vl, label)

# ------------------------------------------------------------- job lines

## The faction a LINES key answers to: itself, or a Concord body's faction.
func line_fac(k: String) -> String:
	if is_ai(k):
		return k
	return str(g.orgs.def(k).get("faction", "")) if g.get("orgs") != null else ""

func _line(k: String, ln: Dictionary) -> Dictionary:
	var out: Dictionary = ln.duplicate()
	out.fac = line_fac(k)
	out.org = "" if is_ai(k) else k
	return out

func line_def(id: String) -> Dictionary:
	if id == "":
		return {}
	for k in LINES:
		for ln in LINES[k]:
			if str(ln.id) == id:
				return _line(str(k), ln)
	return {}

## Job lines open to you now: [{id, fac, org, rank, name, kind, tier}].
func open_lines() -> Array:
	var out: Array = []
	for k in LINES:
		var f := line_fac(str(k))
		if not known(f):
			continue
		var r := rank(f)
		for ln in LINES[k]:
			if r >= int(ln.rank):
				out.append(_line(str(k), ln))
	return out

## economy.make_contract asks: post a faction job line this time? ({} = no)
func roll_line() -> Dictionary:
	var open := open_lines()
	if open.is_empty() or rng.randf() >= LINE_CHANCE:
		return {}
	return open[rng.randi() % open.size()]

## Mark a freshly made board offer as a job line.
func apply_line(o: Dictionary, line: Dictionary):
	if line.is_empty() or o.is_empty():
		return
	o.line = str(line.id)
	if str(line.get("org", "")) != "":
		o.org = str(line.org)
	o.text = "%s: %s" % [str(line.name).to_upper(), str(o.text)]

## Should the board skip work from this poster (Hostile)?
func refuses_work(fac: String) -> bool:
	return hostile(fac)

# ------------------------------------------------------------------ text

## One line per faction for compact lists (mission board footer).
func summary_lines() -> Array:
	var out: Array = []
	for k in keys():
		var r := rank(k)
		var t: int = g.jobs.tier_unlocked(k)
		out.append("%s: %s%s · %s missions" % [name_of(k), RANKS[r], " (capped by crime stat)" if capped(k) else "", g.jobs.TIER_NAMES[t]])
	return out
