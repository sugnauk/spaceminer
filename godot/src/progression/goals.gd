extends RefCounted
## Corporation goals and progression: the "next goal" chain (jump permits,
## megastructure stages, contracts and craft orders), crafting plans that
## expand a goal into its full recipe tree, "Make it" production orders that
## steer Auto plants and ore policy behind the goal, and the corporation level
## (XP from almost everything, with a reward at every level).
##
## State lives in S.corp and is created lazily, so older saves load unchanged.

var g
var tick := 0.0
var streak := {}          # res index -> {n, t}: consecutive crafts for combo popups
var cache := {}           # goal key -> plan, rebuilt every tick
var short_set := {}       # res index -> true while the running goal still needs it
var cards: Array = []     # queued reward cards for reward_layer.gd
var toasts: Array = []    # queued reward toasts for reward_layer.gd
var pops: Array = []      # level-ups waiting to be merged into one card

const XP_BASE := 120.0
const XP_GROWTH := 1.32
const MAX_GOALS := 6

func _init(game):
	g = game

# ------------------------------------------------------------------ state

var last_s = null

func state() -> Dictionary:
	if not is_same(last_s, g.S):
		# a new game or a loaded save: drop everything cached from the old one
		last_s = g.S
		cache = {}
		short_set = {}
		cur_t = -1.0
		streak = {}
	if not g.S.has("corp"):
		g.S.corp = {"xp": 0.0, "level": 1, "goal": "", "run": false, "seen": {}, "done": {}, "crafted": 0}
		seed_from_save()
	return g.S.corp

## A save from before corp levels starts at a level that matches what it has
## already achieved (no back-paid rewards), with today's recipes already seen.
func seed_from_save():
	var c: Dictionary = g.S.corp
	var xp := float(g.S.get("earned", 0.0)) / 30.0 + float(g.S.research.size()) * 40.0
	var lvl := 1
	while xp >= xp_need(lvl) and lvl < 99:
		xp -= xp_need(lvl)
		lvl += 1
	c.level = lvl
	c.xp = xp
	# money ores no longer stay in stock: cash in what an older save holds
	var cash := 0.0
	for i in range(g.db.res_count):
		if g.db.is_money(i) and int(g.S.stock[i]) > 0:
			cash += g.economy.sell(i, int(g.S.stock[i]), int(g.S.get("current", 0)))
			g.S.stock[i] = 0
	if cash > 0.0:
		g.earn(cash)
	for b in ["refinery", "factory"]:
		for r in g.industry.available_recipes(b):
			c.seen[r.key] = true

func xp_need(level: int) -> float:
	return roundf(XP_BASE * pow(XP_GROWTH, level - 1) / 10.0) * 10.0

func corp_level() -> Dictionary:
	var c := state()
	var need := xp_need(int(c.level))
	return {"level": int(c.level), "frac": clampf(float(c.xp) / need, 0.0, 1.0), "xp": float(c.xp), "next": need}

## What the next level pays: credits, research and a blueprint every 4 levels.
## v0.26: once you own a bought ship, never less than LEVEL_MINUTES of play
## at your rank (payscale.gd), so a level-up still matters as pay rises.
const LEVEL_MINUTES := 1.5

func level_reward(level: int) -> Dictionary:
	var need := xp_need(level)
	var rk: int = g.pay.rank() if g.get("pay") != null else 0
	var floor_cr: float = g.pay.rate(rk) * LEVEL_MINUTES if rk > 0 else 0.0
	return {"credits": roundf(maxf(need * 1.2, floor_cr) / 10.0) * 10.0, "rp": roundf(need * 0.15), "bp": 1 if level % 4 == 0 else 0}

func reward_text(r: Dictionary) -> String:
	var parts: Array = ["+" + g.fmt(float(r.credits)) + " CR", "+" + str(int(r.rp)) + " RP"]
	if int(r.bp) > 0:
		parts.append(str(int(r.bp)) + " blueprint")
	return " · ".join(parts)

func add_xp(amount: float, pos = null, label := ""):
	if amount <= 0.0 or g.S.is_empty():
		return
	var c := state()
	amount = maxf(1.0, roundf(amount))
	c.xp = float(c.xp) + amount
	if pos != null and not g.smoke:
		g.float_text(pos + Vector2(randf_range(-8, 8), -44), "+" + str(int(amount)) + " XP" + (" " + label if label != "" else ""), Color("#7fe6ff"))
	var from := int(c.level)
	var got := {"credits": 0.0, "rp": 0.0, "bp": 0}
	while float(c.xp) >= xp_need(int(c.level)):
		c.xp = float(c.xp) - xp_need(int(c.level))
		var r := level_reward(int(c.level))
		c.level = int(c.level) + 1
		g.earn(float(r.credits))
		g.S.rp = float(g.S.rp) + float(r.rp)
		g.S.blueprints = int(g.S.blueprints) + int(r.bp)
		got.credits = float(got.credits) + float(r.credits)
		got.rp = float(got.rp) + float(r.rp)
		got.bp = int(got.bp) + int(r.bp)
	if int(c.level) > from:
		var head := "LEVEL " + str(int(c.level))
		g.notify("Corporation level %d: %s" % [int(c.level), reward_text(got)], Color("#ffd27a"))
		push_card({"kind": "level", "title": head, "from": from, "level": int(c.level), "reward": got,
			"next": "Level %d at %s XP · %s" % [int(c.level) + 1, g.fmt(xp_need(int(c.level))), reward_text(level_reward(int(c.level)))]})
		if g.audio:
			g.audio.play("achievement", Vector2.ZERO)
		g.flash(Color("#ffb347"), 0.3)

func push_card(card: Dictionary):
	if g.smoke:
		return
	# merge a level-up into one already waiting, so a burst shows a single card
	if str(card.kind) == "level":
		for c in cards:
			if str(c.kind) == "level":
				c.title = card.title
				c.level = card.level
				c.next = card.next
				for k in ["credits", "rp", "bp"]:
					c.reward[k] = c.reward[k] + card.reward[k]
				return
	# new recipes found together share one card
	if str(card.kind) == "recipe":
		for c in cards:
			if str(c.kind) == "recipe":
				c.title = str(c.title) + " · " + str(card.title)
				c.body = "%d new recipes in the Craft app (X) and for your plants" % (str(c.title).count(" · ") + 1)
				return
	if cards.size() < 6:
		cards.append(card)

func toast(kind: String, text: String, sub: String, col: Color, action := ""):
	if g.smoke:
		return
	toasts.append({"kind": kind, "text": text, "sub": sub, "col": col, "action": action, "t": 6.0})
	if toasts.size() > 4:
		toasts.pop_front()

# ------------------------------------------------------------ XP sources

## Ore delivered by the player or the fleet: XP scales with its value.
func on_delivered(value: float, pos: Vector2, player: bool, vis: bool):
	add_xp(value / 30.0, pos if (player and vis) else null)

## A plant finished a batch: popup, combo count and XP.
func on_crafted(res: int, n: int, wi: int, pos: Vector2):
	var c := state()
	c.crafted = int(c.get("crafted", 0)) + n
	var xp := float(g.db.res(res).value) * n / 10.0
	var vis: bool = wi == int(g.S.current) and not g.smoke
	if vis:
		var s: Dictionary = streak.get(res, {"n": 0, "t": 0.0})
		s.n = int(s.n) + n if float(s.t) > 0.0 else n
		s.t = 14.0
		streak[res] = s
		var txt := "+" + str(n) + " " + str(g.db.res(res).name).to_upper()
		if int(s.n) >= 3:
			txt += "  ×" + str(int(s.n))
		g.float_text(pos + Vector2(0, -26), txt, Color("#ffd27a"))
		g.fx_spark(pos, Color("#ffd27a"), 900.0)
		if g.audio:
			g.audio.play("tick", pos)
	add_xp(xp, pos if vis else null)
	if bool(c.run) and short_set.has(res):
		var p := plan_current()
		if not p.is_empty() and vis:
			for it in p.items:
				if int(it.res) == res:
					g.float_text(pos + Vector2(0, -60), "%s %d/%d" % [str(g.db.res(res).name), mini(int(g.S.stock[res]), int(it.need)), int(it.need)], Color("#9fe8ff"))

## The other loops pay XP too, so every activity moves the corporation on.
## Rates follow the rest of the file: about 1 XP per 30 CR of value.
const RACE_XP := [300.0, 180.0, 120.0, 60.0]

func on_kill(cost: float, pos = null):
	add_xp(cost / 30.0, pos, "kill")

func on_salvage(cost: float, pos = null):
	add_xp(20.0 + cost / 100.0, pos, "salvage")

func on_claim(cost: float, pos = null):
	add_xp(50.0 + cost / 20.0, pos, "sector")

func on_colony(cost: float, hub: bool):
	var xp := (1500.0 if hub else 600.0) + cost / 60.0
	add_xp(xp)
	toast("colony", "Habitat hub raised" if hub else "Colony founded", "+%d XP" % int(xp), Color("#7be07b"))

func on_trade_trip(credits: float):
	add_xp(credits / 40.0)

func on_treaty(fac: String):
	add_xp(250.0)
	toast("treaty", "Treaty signed with the " + str(g.factions.def(fac).name), "+250 XP", g.factions.color(fac))

func on_race(place: int):
	var xp: float = RACE_XP[clampi(place - 1, 0, 3)] * (1.0 + 0.1 * float(int(state().level) - 1))
	add_xp(xp)
	toast("race", "Race finished: place %d" % place, "+%d XP" % int(xp), Color("#ffc457"))

func on_discovery(rank: float, pos = null):
	add_xp(40.0 + 20.0 * rank, pos, "find")

func on_survey():
	add_xp(150.0)

func on_system():
	add_xp(200.0)
	toast("system", "New system charted", "+200 XP", Color("#9fe8ff"))

func on_milestone(cat: String, tier: int):
	add_xp(150.0 * pow(3.0, tier))
	toast("milestone", "Milestone reached", "+%d XP" % int(150.0 * pow(3.0, tier)), Color("#ffd27a"))

# ----------------------------------------------------------------- goals

## Every goal the corporation could pursue right now, most useful first.
func candidates() -> Array:
	var out: Array = []
	# the next couple of bench-only gear pieces you can work towards
	var gear := 0
	for cr in g.db.data.CRAFT:
		if gear >= 2:
			break
		if cr.has("eq") and craft_lock(cr) == "" and craft_known(cr):
			out.append("gear:" + str(cr.key))
			gear += 1
	# the next home system, then charted neighbours with a lane
	var home_next := -1
	for si in range(g.db.systems.size()):
		if g.db.is_home(si) and g.galaxy.permit_lock(si) == "":
			home_next = si
			break
	if home_next >= 0:
		out.append("permit:" + str(home_next))
	var extra := 0
	for si in range(g.db.systems.size()):
		if extra >= 2:
			break
		if si != home_next and not g.db.is_home(si) and g.galaxy.permit_lock(si) == "":
			out.append("permit:" + str(si))
			extra += 1
	# settle the planet you hold, then raise its hub; build up the navy
	var wi := int(g.S.current)
	var co = g.get("colonies")
	if co != null:
		if co.stage(wi) == 0 and g.claims.owned_count(wi) >= co.COLONY_SECTORS:
			out.append("colony:%d" % wi)
		elif co.stage(wi) == 1 and _only_short(co.hub_lock(wi)):
			out.append("hub:%d" % wi)
	var ship := next_warship(wi)
	if ship != "":
		out.append("ship:%s:%d" % [ship, wi])
	for key in g.S.mega:
		var m: Dictionary = g.S.mega[key]
		if not m.funded and int(m.stage) < g.db.mega_by_key[key].stages.size():
			out.append("mega:" + str(key))
	for o in g.S.contracts.active:
		if int(o.get("res", -1)) >= 0 and str(o.get("kind", "")) == "rare":
			out.append("contract:" + str(o.id))
	var c := state()
	var cur := str(c.goal)
	if cur != "" and not out.has(cur) and goal_def(cur).size() > 0:
		out.push_front(cur)
	return out.slice(0, MAX_GOALS)

## A lock that only asks for credits or materials (what a plan can gather).
func _only_short(lock: String) -> bool:
	return lock == "" or lock.begins_with("Need ")

## The strongest warship this planet's shipyard could build if it had the parts.
func next_warship(wi: int) -> String:
	var cb = g.get("combat")
	if cb == null or cb.shipyard(wi).is_empty():
		return ""
	var best := ""
	var best_cost := -1.0
	for k in cb.CLASSES:
		if k == "pdturret":
			continue
		if _only_short(cb.build_lock(k, wi)) and float(cb.cls(k).cost) > best_cost:
			best = k
			best_cost = float(cb.cls(k).cost)
	return best

## {key, title, sub, mats, credits, xp} for a goal key, or {} if it is gone.
func goal_def(key: String) -> Dictionary:
	var p := key.split(":")
	match p[0]:
		"permit":
			var si := int(p[1])
			if si < 0 or si >= g.db.systems.size() or g.progress.system_open(si):
				return {}
			var pm: Dictionary = g.galaxy.permit(si)
			var n := int(g.db.systems[si].get("count", 0))
			return {"key": key, "title": "Jump permit: " + str(g.galaxy.sys(si).name), "sub": "opens %d planets" % n if n > 0 else "opens a new system",
				"mats": pm.mats, "credits": float(pm.credits), "xp": 300.0 + float(pm.credits) / 60.0, "done_text": "Jump permit granted"}
		"mega":
			var key2 := p[1]
			var m: Dictionary = g.S.mega.get(key2, {})
			var def: Dictionary = g.db.mega_by_key.get(key2, {})
			if m.is_empty() or m.funded or int(m.stage) >= def.stages.size():
				return {}
			var s: Dictionary = def.stages[int(m.stage)]
			return {"key": key, "title": str(def.name) + ": " + str(s.name), "sub": "megastructure stage %d of %d" % [int(m.stage) + 1, def.stages.size()],
				"mats": s.mats, "credits": float(s.credits), "xp": 200.0 + float(s.credits) / 60.0, "done_text": "Stage supplied"}
		"contract":
			for o in g.S.contracts.active:
				if str(o.id) == p[1]:
					var r := int(o.res)
					return {"key": key, "title": "Contract: %d %s" % [int(o.n), str(g.db.res(r).name)], "sub": "for " + g.economy.faction_name(o.faction),
						"mats": {str(r): int(o.n)}, "credits": 0.0, "xp": float(o.reward.credits) / 30.0, "done_text": "Contract fulfilled"}
			return {}
		"gear":
			var cr := craft_by_key(p[1])
			if cr.is_empty() or craft_lock(cr) != "":
				return {}
			return {"key": key, "title": "Craft " + craft_name(cr), "sub": "tier %d %s gear" % [craft_tier(cr), g.db.tier_name(craft_tier(cr))],
				"mats": craft_mats(cr), "credits": 0.0, "xp": gear_xp(cr) / 8.0, "done_text": "Crafted"}
		"colony", "hub":
			var co = g.get("colonies")
			var wi := int(p[1])
			if co == null or wi < 0 or wi >= g.S.worlds.size():
				return {}
			var hub := p[0] == "hub"
			if hub and (co.stage(wi) != 1 or not _only_short(co.hub_lock(wi))):
				return {}
			if not hub and (co.stage(wi) != 0 or not _only_short(co.found_lock(wi))):
				return {}
			var cost: float = co.hub_cost(wi) if hub else co.colony_cost(wi)
			return {"key": key, "title": ("Raise a habitat hub at " if hub else "Found a colony at ") + str(g.db.planets[wi].name),
				"sub": "bigger station, a shipyard and more command points" if hub else "a balanced orbital colony (open Colonies, C, to pick another template)",
				"mats": co.hub_mats() if hub else co.colony_mats(), "credits": cost, "xp": (1500.0 if hub else 600.0) + cost / 60.0,
				"done_text": "Hub raised" if hub else "Colony founded"}
		"ship":
			var cb = g.get("combat")
			if cb == null or p.size() < 3 or not cb.CLASSES.has(p[1]) or not _only_short(cb.build_lock(p[1], int(p[2]))):
				return {}
			var sc: Dictionary = cb.cls(p[1])
			return {"key": key, "title": "Build a " + str(sc.name), "sub": "warship for your navy at " + str(g.db.planets[int(p[2])].name),
				"mats": cb.mats(p[1]), "credits": float(sc.cost), "xp": float(sc.cost) / 30.0, "done_text": "Warship ordered"}
		"craft":
			if p.size() < 3:
				return {}
			var res := int(p[1])
			var n := int(p[2])
			return {"key": key, "title": "Make %d %s" % [n, str(g.db.res(res).name)], "sub": "your craft order",
				"mats": {str(res): n}, "credits": 0.0, "xp": float(g.db.res(res).value) * n / 20.0, "done_text": "Order complete"}
	return {}

var cur_key := ""
var cur_t := -1.0

func current_key() -> String:
	var c := state()
	if str(c.goal) != "" and not goal_def(str(c.goal)).is_empty():
		return str(c.goal)
	# the automatic pick is cached for half a second: the HUD asks every frame
	if absf(g.time - cur_t) > 0.5:
		cur_t = g.time
		var cand := candidates()
		cur_key = "" if cand.is_empty() else str(cand[0])
	return cur_key

func set_goal(key: String, run := false):
	var c := state()
	if str(c.goal) != key:
		c.run = false
	c.goal = key
	if run:
		c.run = true
	cache = {}
	refresh()

func craft_order(res: int, n: int):
	set_goal("craft:%d:%d" % [res, n], true)

func toggle_run():
	var c := state()
	if str(c.goal) == "":
		c.goal = current_key()
	c.run = not bool(c.run)
	refresh()
	if bool(c.run):
		var def := goal_def(str(c.goal))
		if not def.is_empty():
			g.notify("Production order: " + str(def.title) + ". Auto plants now work on it.", Color("#ffd27a"))

func running() -> bool:
	return bool(state().run) and str(state().goal) != ""

# ------------------------------------------------------------------ plans

## The recipe that makes `res`: an unlocked one if possible.
func recipe_for(res: int) -> Dictionary:
	var best: Dictionary = {}
	for r in g.db.data.RECIPES:
		if r.out.has(str(res)) and str(r.key) != "relic_study":
			if not r.has("research") or g.has_tech(r.research):
				return r
			if best.is_empty():
				best = r
	return best

func has_building(key: String) -> bool:
	for w in g.S.worlds:
		for b in w.structures:
			if b.key == key:
				return true
	return false

## Expand `need` of `res` against `avail` (stock not yet promised elsewhere).
func expand(res: int, need: int, avail: Dictionary, depth: int) -> Dictionary:
	var have := mini(int(avail.get(res, 0)), need)
	avail[res] = int(avail.get(res, 0)) - have
	var node := {"res": res, "need": need, "have": have, "short": need - have, "made": g.industry.is_made(res), "kids": [], "lock": "", "recipe": {}, "depth": depth}
	if int(node.short) > 0 and node.made and depth < 6:
		var r := recipe_for(res)
		if r.is_empty():
			node.lock = "No known recipe"
			return node
		node.recipe = r
		if r.has("research") and not g.has_tech(r.research):
			node.lock = "Research " + str(g.db.tech_by_key[r.research].name)
		elif not has_building(str(r.building)):
			node.lock = "Buy a " + str(g.db.struct_by_key[r.building].name) + " at the exchange"
		var batches := int(ceil(float(node.short) / float(r.out[str(res)])))
		for k in r.inp:
			node.kids.append(expand(int(k), int(r.inp[k]) * batches, avail, depth + 1))
	return node

func plan(key: String) -> Dictionary:
	state()
	if cache.has(key):
		return cache[key]
	var def := goal_def(key)
	if def.is_empty():
		return {}
	var avail := {}
	for i in range(g.db.res_count):
		avail[i] = int(g.S.stock[i])
	var items: Array = []
	var frac := 0.0
	var parts := 0
	for k in def.mats:
		var n := expand(int(k), int(def.mats[k]), avail, 0)
		items.append(n)
		frac += float(n.have) / maxf(1.0, float(n.need))
		parts += 1
	var cr := float(def.credits)
	var cr_ok := float(g.S.credits) >= cr
	if cr > 0.0:
		frac += clampf(float(g.S.credits) / cr, 0.0, 1.0)
		parts += 1
	var locks: Array = []
	var raws := {}
	var flat: Array = []
	for n in items:
		walk(n, locks, raws, flat)
	var ready := cr_ok
	for n in items:
		if int(n.short) > 0:
			ready = false
	var p := {"def": def, "items": items, "frac": frac / maxf(1.0, float(parts)), "ready": ready, "credits_ok": cr_ok,
		"locks": locks, "raws": raws, "flat": flat}
	cache[key] = p
	return p

func walk(n: Dictionary, locks: Array, raws: Dictionary, flat: Array):
	flat.append(n)
	if str(n.lock) != "" and not locks.has(n.lock):
		locks.append(n.lock)
	if int(n.short) > 0 and not n.made:
		raws[int(n.res)] = int(raws.get(int(n.res), 0)) + int(n.short)
	for k in n.kids:
		walk(k, locks, raws, flat)

func plan_current() -> Dictionary:
	var k := current_key()
	return {} if k == "" else plan(k)

## Rough time to finish, in seconds, from recipe times (one plant each).
func eta(p: Dictionary) -> float:
	var t := 0.0
	for n in p.get("flat", []):
		if int(n.short) > 0 and not n.recipe.is_empty():
			t += ceil(float(n.short) / float(n.recipe.out[str(n.res)])) * float(n.recipe.time)
	return t

# -------------------------------------------------- steering production

## Recipes for Auto plants while an order runs: the deepest step that can
## start now, so intermediates are made before the goods that need them.
func pick_recipe(building: String) -> Dictionary:
	if not running():
		return {}
	var p := plan_current()
	if p.is_empty():
		return {}
	var best: Dictionary = {}
	var bd := -1
	for n in p.flat:
		if int(n.short) <= 0 or n.recipe.is_empty() or str(n.recipe.building) != building or str(n.lock) != "":
			continue
		if not g.industry.has_inputs(n.recipe):
			continue
		if int(n.depth) > bd:
			bd = int(n.depth)
			best = n.recipe
	return best

func refresh():
	cache = {}
	short_set = {}
	if not running():
		return
	var p := plan_current()
	if p.is_empty():
		return
	for n in p.flat:
		if int(n.need) > 0:
			short_set[int(n.res)] = true

## True when a running order wants this resource kept rather than sold.
func wants(i: int) -> bool:
	return short_set.has(i)

## Send the first fleet after an ore the plan is short of.
func send_drones(res: int):
	if g.S.fleets.is_empty():
		return
	g.S.fleets[0].pref = res
	g.notify("Alpha fleet now prefers " + str(g.db.res(res).name), Color("#9fe8ff"))

## Finish a ready goal: buy the permit, supply the stage, hand in the contract.
func complete(key: String) -> bool:
	var p := plan(key)
	if p.is_empty() or not p.ready:
		return false
	var def: Dictionary = p.def
	var parts := key.split(":")
	var ok := false
	match parts[0]:
		"permit":
			ok = g.galaxy.buy_permit(int(parts[1]))
		"mega":
			ok = g.industry.mega_fund(parts[1])
		"contract":
			for o in g.S.contracts.active.duplicate():
				if str(o.id) == parts[1]:
					ok = g.economy.try_complete(o)
		"craft":
			ok = true
		"colony":
			ok = g.colonies.found(int(parts[1]), "balanced")
		"hub":
			ok = g.colonies.raise_hub(int(parts[1]))
		"ship":
			ok = g.combat.order(parts[1], int(parts[2]))
		"gear":
			ok = craft(parts[1]) > 0
	if not ok:
		return false
	var c := state()
	c.done[key] = float(g.S.play_time)
	if str(c.goal) == key:
		c.goal = ""
		c.run = false
	cache = {}
	toast("goal", str(def.done_text) + ": " + str(def.title).split(": ")[-1], "+%d XP" % int(def.xp), Color("#7be07b"), "map" if parts[0] == "permit" else "")
	if parts[0] in ["craft", "mega", "ship"]:
		add_xp(float(def.xp))     # permits and contracts pay XP in their own hooks
	refresh()
	return true

# ------------------------------------------------------------------- tick

func step(dt: float):
	for k in streak.keys():
		streak[k].t = float(streak[k].t) - dt
		if float(streak[k].t) <= 0.0:
			streak.erase(k)
	for t in toasts:
		t.t = float(t.t) - dt
	toasts = toasts.filter(func(t): return float(t.t) > 0.0)
	tick += dt
	if tick < 0.5:
		return
	tick = 0.0
	refresh()
	var c := state()
	# a running order finishes itself as soon as everything is in stock
	if running():
		var key := str(c.goal)
		if goal_def(key).is_empty():
			c.goal = ""
			c.run = false
		elif plan(key).get("ready", false):
			complete(key)
	reveal_recipes()
	check_tiers()

func reveal_recipes():
	var c := state()
	for b in ["refinery", "factory"]:
		for r in g.industry.available_recipes(b):
			if c.seen.get(r.key, false):
				continue
			c.seen[r.key] = true
			var outs: Array = []
			for k in r.out:
				outs.append(str(g.db.res(int(k)).name))
			var name := ", ".join(outs)
			push_card({"kind": "recipe", "title": name, "recipe": r, "level": 0,
				"body": g.db.mats_text(r.inp) + " · " + str(g.db.struct_by_key[r.building].name)})
			add_xp(40.0)

# ------------------------------------------------------- HUD integration

## Up to two lines for the HUD tracker: the goal, then its next step.
func tracker_lines() -> Array:
	var p := plan_current()
	if p.is_empty():
		var cl := corp_level()
		return [{"text": "Corp level %d" % int(cl.level), "progress": cl.frac, "value_text": "%s/%s XP" % [g.fmt(cl.xp), g.fmt(cl.next)], "color": Color("#7fe6ff")}]
	var out: Array = [{"text": str(p.def.title), "progress": float(p.frac), "value_text": "READY" if p.ready else "%d%%" % int(p.frac * 100.0), "color": Color("#7be07b") if p.ready else Color("#ffd27a")}]
	var st := next_step(p)
	if not st.is_empty():
		out.append(st)
	return out

## The single most useful next step of a plan.
func next_step(p: Dictionary) -> Dictionary:
	if not p.locks.is_empty():
		return {"text": str(p.locks[0]), "progress": 0.0, "value_text": "", "color": Color("#ff9a6a")}
	for n in p.items:
		if int(n.short) > 0:
			var what := "plants making it" if running() and n.made else ("craft it in the Craft app (X)" if n.made else ("mine it" if not g.db.is_money(int(n.res)) else "buy it"))
			return {"text": "%s · %s" % [str(g.db.res(int(n.res)).name), what], "progress": float(n.have) / float(n.need),
				"value_text": "%d/%d" % [int(n.have), int(n.need)], "color": Color("#9fe8ff")}
	if not p.credits_ok:
		return {"text": "Credits", "progress": clampf(float(g.S.credits) / float(p.def.credits), 0.0, 1.0),
			"value_text": "%s/%s" % [g.fmt(float(g.S.credits)), g.fmt(float(p.def.credits))], "color": Color("#ffd27a")}
	return {"text": "Everything ready: craft it in the Craft app (X)", "progress": 1.0, "value_text": "", "color": Color("#7be07b")}

# ------------------------------------------------------- crafting bench
## Bench recipes (content CRAFT): a 3x3 grid of [res, n] or null. Output is
## either resources ("out") or a piece of gear ("eq": [slot, index]).

func craft_list() -> Array:
	return g.db.data.CRAFT

func craft_by_key(key: String) -> Dictionary:
	for c in g.db.data.CRAFT:
		if str(c.key) == key:
			return c
	return {}

func craft_mats(c: Dictionary) -> Dictionary:
	var m := {}
	for cell in c.grid:
		if cell != null:
			m[str(int(cell[0]))] = int(m.get(str(int(cell[0])), 0)) + int(cell[1])
	return m

func craft_tier(c: Dictionary) -> int:
	var t := 1
	for cell in c.grid:
		if cell != null:
			t = maxi(t, g.db.tier(int(cell[0])))
	return t

func craft_name(c: Dictionary) -> String:
	if c.has("eq"):
		return str(g.db.eq(str(c.eq[0]), int(c.eq[1])).name)
	var outs: Array = []
	for k in c.out:
		outs.append(("%d " % int(c.out[k]) if int(c.out[k]) > 1 else "") + str(g.db.res(int(k)).name))
	return ", ".join(outs)

## True once every input of the recipe has been seen (mined or made).
func craft_known(c: Dictionary) -> bool:
	for cell in c.grid:
		if cell != null and not g.S.discovered.get(str(int(cell[0])), false) and int(g.S.stock[int(cell[0])]) <= 0:
			return false
	return true

## Why the recipe can't be crafted at all right now ("" when it can be tried).
func craft_lock(c: Dictionary) -> String:
	if c.has("research") and not g.has_tech(str(c.research)):
		return "Research " + str(g.db.tech_by_key[c.research].name)
	if c.has("eq") and g.S.owned[str(c.eq[0])].has(int(c.eq[1])):
		return "Already built"
	if c.has("eq") and g.get("salvage") != null and not g.salvage.has_bp(str(c.key)):
		return "Blueprint needed: salvage derelicts and wrecks"
	return ""

func can_craft(c: Dictionary, times := 1) -> bool:
	if craft_lock(c) != "":
		return false
	var m := craft_mats(c)
	for k in m:
		if int(g.S.stock[int(k)]) < int(m[k]) * times:
			return false
	return true

## Craft at the bench: instant, materials only. Returns how many were made.
func craft(key: String, times := 1, pos = null) -> int:
	var c := craft_by_key(key)
	if c.is_empty():
		return 0
	if c.has("eq"):
		times = 1
	var made := 0
	while made < times and can_craft(c):
		var m := craft_mats(c)
		for k in m:
			g.S.stock[int(k)] = int(g.S.stock[int(k)]) - int(m[k])
		if c.has("eq"):
			var slot := str(c.eq[0])
			g.S.owned[slot].append(int(c.eq[1]))
		else:
			for k in c.out:
				g.S.stock[int(k)] = int(g.S.stock[int(k)]) + int(c.out[k])
				g.progress.discover(int(k), g.S.player)
		made += 1
	if made <= 0:
		return 0
	var st := state()
	st.crafted = int(st.get("crafted", 0)) + made
	var value := 0.0
	if c.has("eq"):
		value = gear_xp(c)
	else:
		for k in c.out:
			value += float(g.db.res(int(k)).value) * int(c.out[k]) * made
	add_xp(value / 8.0, g.S.player if pos == null else pos)
	if not g.smoke:
		g.float_text(g.S.player + Vector2(0, -30), "CRAFTED  " + ("%d× " % made if made > 1 else "") + craft_name(c).to_upper(), Color("#ffd27a"))
		g.fx_spark(g.S.player, Color("#ffd27a"), 2000.0)
		if g.audio:
			g.audio.play("upgrade" if c.has("eq") else "build", g.S.player)
		if c.has("eq"):
			toast("craft", "Crafted " + craft_name(c), "Fit it in the Shipyard (B) · tier %d %s" % [craft_tier(c), g.db.tier_name(craft_tier(c))], Color("#7be07b"))
	cache = {}
	return made

func gear_xp(c: Dictionary) -> float:
	return maxf(400.0, float(g.db.eq(str(c.eq[0]), int(c.eq[1])).get("cost", 0)) * 0.3) + 200.0 * craft_tier(c)

## Cargo split for the HUD: {money, craft} unit counts and the money value.
func hold_split(hold: Array) -> Dictionary:
	var out := {"money": 0, "craft": 0, "value": 0.0}
	for i in range(hold.size()):
		var n := int(hold[i])
		if n <= 0:
			continue
		if g.db.is_money(i):
			out.money = int(out.money) + n
			out.value = float(out.value) + n * float(g.economy.price(i, int(g.S.current)))
		else:
			out.craft = int(out.craft) + n
	return out

## Match a hand-filled grid (9 entries of res index or -1) against the
## recipes, Minecraft style: the shape may sit anywhere on the grid.
func match_grid(cells: Array) -> Dictionary:
	var want := _norm(cells)
	if want.is_empty():
		return {}
	for c in g.db.data.CRAFT:
		var ids: Array = []
		for cell in c.grid:
			ids.append(-1 if cell == null else int(cell[0]))
		if _norm(ids) == want:
			return c
	return {}

func _norm(cells: Array) -> Array:
	var r0 := 3
	var c0 := 3
	for i in range(9):
		if int(cells[i]) >= 0:
			r0 = mini(r0, i / 3)
			c0 = mini(c0, i % 3)
	if r0 > 2:
		return []
	var out: Array = []
	out.resize(9)
	out.fill(-1)
	for i in range(9):
		if int(cells[i]) >= 0:
			out[(i / 3 - r0) * 3 + (i % 3 - c0)] = int(cells[i])
	return out

## First time a crafting ore of a new tier is found: reveal that tier.
func check_tiers():
	var st := state()
	if not st.has("tiers"):
		st.tiers = {}
		for i in range(g.db.res_count):
			if g.S.discovered.get(str(i), false) and g.db.tier(i) > 0:
				st.tiers[str(g.db.tier(i))] = true
		return
	for i in range(g.db.res_count):
		var t: int = g.db.tier(i)
		if t <= 0 or st.tiers.has(str(t)) or not g.S.discovered.get(str(i), false):
			continue
		st.tiers[str(t)] = true
		var names: Array = []
		for c in g.db.data.CRAFT:
			if craft_tier(c) == t and c.has("eq"):
				names.append(craft_name(c))
		if names.is_empty():
			for c in g.db.data.CRAFT:
				if craft_tier(c) == t:
					names.append(craft_name(c))
		push_card({"kind": "tier", "title": "NEW TIER: " + g.db.tier_name(t).to_upper(), "level": 0,
			"body": "First %s found. New in the Craft app (X): %s" % [str(g.db.res(i).name), ", ".join(names.slice(0, 3))]})
		add_xp(100.0 * t)
		if g.audio:
			g.audio.play("discover_big", Vector2.ZERO)

# ------------------------------------------- crafting blueprints (v0.26)
## Mission rewards (jobs.maybe_blueprint, economy.complete): crafting
## blueprints a Priority/Elite mission can carry, and granting one.
func blueprint_pool(tier: int) -> Array:
	return g.crafting.mission_pool(tier) if g.get("crafting") != null else []

func grant_blueprint(key: String, why := "") -> bool:
	if g.get("crafting") == null:
		return false
	if g.crafting.unlock(key, why):
		return true
	# already owned by the time the mission paid out: another from the pool
	return g.crafting.roll("mission", 3, 1.0) != ""
