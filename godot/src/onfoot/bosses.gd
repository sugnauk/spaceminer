extends RefCounted
## Named outlaws who carry the rare gear (g.bosses). Each wears one armour
## set and holds one gun that no shop sells: you take them off the body.
## Their contracts turn up on the boards of their own region once you have
## finished enough on-foot work, until they are dead: each can be killed once
## (careers/once.gd).
##
##  * A contract is an ordinary on-foot bounty (ground.gd) with `named` (a
##    TABLE key), `theme` (the kind of place, site_layout.gd) and `boss`.
##    One with a landing `kind` is fought on a planet, by night.
##    With `warbase` they are inside that faction's war base
##    (warbase_raid.gd), wherever it stands: nobody there knows you are
##    coming, and killing them raises the alarm.
##  * derelict.gd and surface.gd hand the boss they spawn to fit(): health,
##    how the gun shoots (foe_tactics.gd GUNS) and `outfit`, the look they
##    are drawn in, standing (draw) and fallen (lie, models vx_act_set_*
##    from art/voxel/pipeline/actions.py BOSS_SETS).
##  * They drop everything they carry that you don't have: the whole set and
##    the gun. It is written on the contract, and what you leave there is
##    brought to your base.
##
## A set or gun in TABLE is `earned()`: shops, crates and other enemies leave
## it alone (shop_items.gd, creator.gd, derelict.gd, crafting.gd).
## State: S.bosses (store): wins {key: n}.

const Suits := preload("res://src/onfoot/suits.gd")
const Acts := preload("res://src/onfoot/acts.gd")
const FoeLook := preload("res://src/onfoot/foe_look.gd")

## region: where the contract is posted (regions.gd), or culture: in whose
## space (galaxy.gd CULTURES), or near: these atlas systems, beasts: animals they hunt with, need: finished on-foot
## contracts first, gun: "" for one whose set comes with a weapon, tier: 1-5, foes: who guards them, hp, dmg: times an
## ordinary bounty's, rate, range, speed: their own.
const TABLE := {
	"ivy": {"name": "Ivy Sorrow", "set": "oni", "gun": "leech", "region": "veil", "theme": "cave", "need": 2, "tier": 2, "foes": ["bandit", "rust"],
		"hp": 1.3, "dmg": 0.75, "rate": 3.2, "range": 260.0, "speed": 74.0, "place": ["Sorrow's Hollow", "The Weeping Dark", "Lantern Deep", "The Red Grotto"],
		"desc": "Ivy Sorrow robs graves and the people who dig them. She has gone to ground in the caves at %s, in a red demon mask, with an Umbra Leech that drinks from whoever it hits.",
		"line": "I dug this one for you."},
	"dax": {"name": "Dax Hollow", "set": "vector", "gun": "arc9", "region": "narrows", "theme": "derelict", "need": 4, "tier": 3, "foes": ["bandit"],
		"hp": 1.3, "dmg": 1.7, "rate": 0.55, "range": 420.0, "speed": 66.0, "place": ["The Long Count", "The Paper Moon", "The Second Mortgage", "The Quiet Toll"],
		"desc": "Dax Hollow takes ships in the Narrows and never pays the toll. He is aboard his latest prize, %s, with the power out, a Vector suit and a Helix Arc-9 that shoots through two men at once.",
		"line": "You're standing on my cut."},
	"tinman": {"name": "The Tinman", "set": "colossus", "gun": "scatterhawk", "region": "crucible", "theme": "bunker", "need": 5, "tier": 3, "foes": ["rust", "bandit"],
		"hp": 1.8, "dmg": 1.2, "rate": 0.8, "range": 230.0, "speed": 42.0, "place": ["Slag Nine", "The Boilerhouse", "Rivet Hold", "The Old Smelter"],
		"desc": "Nobody has seen the Tinman out of his Colossus plate. He runs scrap and guns out of a bunker, %s, and answers the door with a WarTech Scatterhawk.",
		"line": "You'll melt down nice."},
	"vesna": {"name": "Sanna Kroll", "set": "kestrel", "gun": "caromel", "region": "gulf", "theme": "", "kinds": ["camp", "bunker"], "need": 8, "tier": 4, "foes": ["rust", "bandit"],
		"hp": 1.2, "dmg": 1.1, "rate": 1.9, "range": 330.0, "speed": 88.0, "place": [],
		"desc": "Sanna Kroll scouted for three armies and sold out every one. She is camped at %s on %s. Go in by night: she wears a Falconer suit, moves fast, and bounces rounds off the walls with a Corvane Caromel.",
		"line": "I heard you land."},
	"king": {"name": "The Crownless King", "set": "dread", "gun": "energy", "region": "maelstrom", "theme": "derelict", "need": 12, "tier": 5, "foes": ["husk"],
		"hp": 2.0, "dmg": 1.5, "rate": 1.1, "range": 380.0, "speed": 58.0, "place": ["The Last Throne", "Hallowmere Station", "The Drowned Court", "Kingsrest"],
		"desc": "The crew of %s went quiet, then the husks aboard began to kneel. Something in black iron and six horns rules them now, with a Voidcaster across its knees.",
		"line": "Kneel."},
	"keeper": {"name": "The Gravekeeper", "set": "revenant", "gun": "lastrites", "region": "graveyard", "theme": "derelict", "need": 6, "tier": 3, "foes": ["bandit", "husk"],
		"hp": 1.5, "dmg": 1.8, "rate": 0.6, "range": 360.0, "speed": 56.0, "place": ["The Last Berth", "Saint Orrery", "The Tolling Bell", "Plot Forty"],
		"desc": "Someone has been burying the Graveyard's dead a second time, and salvagers with them. The Gravekeeper walks %s in a Revenant suit, with a black lever rifle he calls Last Rites.",
		"line": "There's a plot with your name on it."},
	"malo": {"name": "Rask \"Two-Coat\" Malo", "set": "bull", "gun": "turncoat", "culture": ["rust"], "theme": "", "kinds": ["camp"], "need": 3, "tier": 2, "foes": ["rust", "bandit"],
		"hp": 1.6, "dmg": 1.4, "rate": 0.7, "range": 250.0, "speed": 50.0, "place": [],
		"desc": "Rask Malo has sold the clans to the Concord and the Concord to the clans, twice each. He is camped at %s on %s in Minotaur plate, with a saw gun called Turncoat whose blades come back.",
		"line": "Which side are you? Doesn't matter."},
	"vale": {"name": "Orrin Vale", "set": "shade", "gun": "hushmoney", "culture": ["traders"], "theme": "outpost", "need": 7, "tier": 3, "foes": ["guard", "bandit"],
		"hp": 1.1, "dmg": 1.1, "rate": 2.4, "range": 300.0, "speed": 92.0, "place": ["The Quiet Ledger", "Vale and Partners", "The Back Office", "Paid in Full"],
		"desc": "Orrin Vale fixes things for the free ports: judges, prices, people. The ports have had enough. He is at %s behind hired guards, in a Shade suit, with a pistol called Hush Money that nobody hears.",
		"line": "Name your price. Everyone has one."},
	"marshal": {"name": "The Glass Marshal", "set": "mirage", "gun": "clearday", "culture": ["concord"], "theme": "facility", "need": 9, "tier": 4, "foes": ["guard"],
		"hp": 1.4, "dmg": 2.2, "rate": 0.45, "range": 520.0, "speed": 60.0, "place": ["Clearwater Annex", "The Lens House", "Station Meridian", "The Glassworks"],
		"desc": "A Concord marshal who kept the badge and stopped answering calls. She holds %s with her own guard, in a Mirage suit, and Clear Day, a rail rifle that goes through walls of people.",
		"line": "I saw you an hour ago."},
	"greenwing": {"name": "Greenwing", "set": "mantis", "gun": "firefly", "near": ["outlaw_port", "haven"], "theme": "cave", "need": 8, "tier": 4, "foes": ["bandit", "husk"],
		"hp": 1.3, "dmg": 0.7, "rate": 3.4, "range": 300.0, "speed": 84.0, "place": ["The Green Dark", "Moth Hollow", "Dustwing Deep", "The Lantern Trap"],
		"desc": "On the edge of the South Dust Bank, Greenwing leaves a light on in %s, and crews who follow it don't come out. Expect an ambush. A Mantis suit, quick feet and Firefly, a needle rifle whose rounds hunt you.",
		"line": "Closer. The light's in here."},
	"thorn": {"name": "Thornmother", "set": "talon", "gun": "bitterroot", "culture": ["vharr"], "theme": "", "kinds": ["cave", "ore", "camp", "crash"], "beasts": 3, "need": 10, "tier": 4, "foes": ["husk"],
		"hp": 1.6, "dmg": 1.2, "rate": 1.5, "range": 280.0, "speed": 80.0, "place": [],
		"desc": "Even the Swarm wants Thornmother gone: she stole the scent its hunters obey, and wears it. She hunts with her pack around %s on %s and keeps what she kills. Thornback armour, and Bitterroot, a pistol that spits pools of acid.",
		"line": "Run. They like it when you run."},
	"warden": {"name": "The Brood Warden", "set": "carapace", "gun": "lullaby", "culture": ["concord", "rust"], "theme": "", "warbase": "vharr", "post": "Hatchery", "need": 14, "tier": 5, "foes": ["husk"],
		"hp": 2.0, "dmg": 0.8, "rate": 3.0, "range": 320.0, "speed": 46.0, "place": [],
		"desc": "The Brood Warden was bred never to sleep, and tends the hatchery inside %s, the Vharr war base. Come at it from behind, where its guns can't turn, and board at the tail. Nobody will know you're there until you fire. Hive carapace, and Lullaby, the biggest Maw ever grown.",
		"line": "Hush. You'll wake them."},
	"doukas": {"name": "Theron Doukas", "set": "strategos", "gun": "", "near": ["haven"], "theme": "", "kinds": ["camp"], "need": 10, "tier": 4, "foes": ["bandit"],
		"hp": 1.6, "dmg": 1.2, "rate": 1.0, "range": 300.0, "speed": 78.0, "place": [],
		"desc": "General Theron Doukas was told the war was over and didn't believe it. He holds the road at %s on %s from a chariot, and nobody's ore gets past him. Strategos armour, a round shield, and a spear that comes back to his hand.",
		"line": "This road is closed. It has been closed since before you were born."},
}
const GUN_R := 3                 # a named gun is Relic grade
const PAY := 1.5                 # times an ordinary bounty
const PAY_ALL := 3.0             # nothing left to win but money: it pays like it
const SIZE := 1.25               # how big a boss stands (acts.gd size_of)
const TINTS := 17                # their suit colours sit this many tint slots below yours
const COLS := {40: "#3a3f48", 41: "#c99a78", 42: "#2a2622", 43: "#6a7078", 44: "#6a7078"}

var g
var store_key := "bosses"
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.randomize()

func store_default() -> Dictionary:
	return {"wins": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func wins(key: String) -> int:
	return int(st().wins.get(key, 0))

# ------------------------------------------------------- what they carry

## Is this set (or gun) never sold or found: won from a named boss, or made
## from a giant's parts (suits.gd "made", and "boss" for a set whose boss isn't in TABLE yet)?
static func earned(set_key: String) -> bool:
	var sd: Dictionary = Suits.SETS.get(set_key, {})
	if sd.get("made", false) or sd.get("boss", false):
		return true
	for k in TABLE:
		if str(TABLE[k].set) == set_key:
			return true
	return false

static func earned_gun(gun: String) -> bool:
	if gun == "":
		return false
	for k in TABLE:
		if str(TABLE[k].gun) == gun:
			return true
	return false

## May shops in this region sell a set? With no region: only what's sold anywhere.
static func sold(set_key: String, region := "") -> bool:
	return not earned(set_key) and Suits.region_of(set_key) in ["", region]

## The sets shops may sell in a region.
static func sold_sets(region := "") -> Array:
	return Suits.SET_ORDER.filter(func(k): return sold(k, region))

## The set only this region sells.
static func local_set(region: String) -> String:
	for k in Suits.SET_ORDER:
		if region != "" and Suits.region_of(k) == region:
			return k
	return ""

## What they hold where a gun has to be named.
static func gun_of(key: String) -> String:
	return str(TABLE[key].gun) if str(TABLE[key].gun) != "" else "pistol"

## The look personal.gd draws them in. gun: the one in their hands.
static func look(key: String) -> Dictionary:
	var d: Dictionary = TABLE[key]
	return {"helmet": str(d.set), "torso": str(d.set), "legs": str(d.set), "pack": "", "guns": [{"key": gun_of(key)}], "gun": 0}

## Armour pieces of their set you have nowhere: not owned, in your pack, in
## the ship's lockers or in a body box.
func missing(key: String) -> Array:
	var s := str(TABLE[key].set)
	return Suits.SLOTS.filter(func(sl): return not g.personal.owns(sl, s) and not _carried("suit:%s:%s" % [sl, s]))

func _carried(k: String) -> bool:
	var lo = g.loadout
	return g.once.owes(k) or lo.pack_count(k) > 0 or int(lo.locker().get(k, 0)) > 0 or int(g.losses.safe().get(k, 0)) > 0 or lo.boxes().any(func(b): return (b.items as Array).any(func(it): return str(it.k) == k))

func has_gun(key: String) -> bool:
	var gun := str(TABLE[key].gun)
	return gun == "" or g.once.owes("gun:%s" % gun) or g.crafting.owns_gun(gun) or g.loadout.boxes().any(func(b): return (b.items as Array).any(func(it): return str(it.k).begins_with("gun:%s:" % gun)))

func all_won(key: String) -> bool:
	return missing(key).is_empty() and has_gun(key)

# ------------------------------------------------------------- contracts

## Who is wanted in system si: its region's own, and those of whoever runs it.
func here(si: int) -> Array:
	if g.get("regions") == null:
		return []
	var rk: String = g.regions.key_of_system(si)
	var cu: String = g.galaxy.culture_key(si)
	var sy := str(g.galaxy.sys(si).get("key", ""))
	return TABLE.keys().filter(func(k): return _close(k, si) and ( str(TABLE[k].get("region", "-")) == rk or (TABLE[k].get("culture", []) as Array).has(cu) or (TABLE[k].get("near", []) as Array).has(sy)))

## A boss inside a war base is posted only near that base (galaxy.LOCAL), one
## with a home only near that.
func _close(key: String, si: int) -> bool:
	if TABLE[key].has("warbase"):
		var b: Dictionary = g.mothers.by_id("base:" + str(TABLE[key].warbase))
		return not b.is_empty() and g.brokers.around(si, g.galaxy.LOCAL).has(int(b.si))
	return not g.haunts.HOMES.has(key) or g.legacy.jumps_to(si, g.db.system_of(g.haunts.planet(key))) <= g.haunts.JUMPS

## Every system whose boards may post them.
func homes(key: String) -> Array:
	return range(g.db.systems.size()).filter(func(si): return here(si).has(key))

## The board in system si has changed: a named boss's contract, or {}.
func offer(si: int) -> Dictionary:
	var keys := here(si).filter(func(k): return not g.once.dead(k) and (g.once.led(k) or int(g.ground.st().done) >= int(TABLE[k].need)) and str(g.ground.active().get("named", "")) != k and g.runs.current() != k)
	if keys.is_empty():
		return {}
	var sure := keys.filter(g.once.led)       # you hold a clue to them
	if not sure.is_empty():
		keys = sure
	var key: String = keys[rng.randi() % keys.size()]
	return make(key, si)

## A contract for this boss in system si: a new place, new guards and a new
## twist each time. {} when there is nowhere for it.
func make(key: String, si: int) -> Dictionary:
	var d: Dictionary = TABLE[key]
	var gr = g.ground
	var tier := int(d.tier)
	var foe := str(d.foes[rng.randi() % d.foes.size()])
	var pay := (PAY_ALL if all_won(key) else PAY)
	gr.st().seq = int(gr.st().seq) + 1
	var m := {"id": "g%d" % int(gr.st().seq), "type": "bounty", "illegal": false, "foe": foe, "tier": tier, "seed": rng.randi(),
		"named": key, "boss": str(d.name), "name": "Wanted: %s" % str(d.name)}
	if d.has("beasts"):
		m.beasts = int(d.beasts)
	if d.has("warbase"):
		var b: Dictionary = g.mothers.by_id("base:" + str(d.warbase))
		if b.is_empty() or b.get("war", false) or not g.haunts.stands(key):
			return {}
		m.merge({"wi": int(b.wi), "site": str(b.name), "warbase": str(d.warbase), "post": str(d.post), "home": key})
		m.reward = g.pay.tidy(minf(gr.MAX_PAY, gr.pay_for(tier) * float(gr.TYPES.bounty.pay) * pay))
		m.desc = str(d.desc) % str(b.name)
		return m                     # no twists in there: it has its own rules
	if d.has("kinds"):
		var picks: Array = g.sites.sites_in_system(si).filter(func(s): return (d.kinds as Array).has(str(s.kind)) and not s.get("story", false))
		var home: bool = g.haunts.HOMES.has(key)      # where they live, by day or by night (haunts.gd)
		if home:
			picks = [g.haunts.site(key)] if g.haunts.stands(key) else []
		if picks.is_empty():
			return {}
		var s: Dictionary = picks[rng.randi() % picks.size()]
		m.merge({"wi": g.sites.planet_of(s), "site": str(s.name), "site_key": str(s.key), "night": not home})
		m.reward = gr.surface_pay(tier, float(gr.SURFACE_TYPES.bounty.pay) * pay)
		m.desc = str(d.desc) % [str(s.name), g.sites.body_name(s)]
	elif g.haunts.HOMES.has(key):                    # the same place, the same guards, every time (strongholds.gd)
		if not g.haunts.stands(key):
			return {}
		m.merge({"wi": g.haunts.planet(key), "site": str(g.haunts.HOMES[key].name), "theme": str(g.haunts.HOMES[key].theme), "home": key,
			"at": g.haunts.spot(key), "seed": hash("home:" + key) & 0x7fffffff, "foe": str(d.foes[0])}, true)
		m.reward = g.pay.tidy(minf(gr.MAX_PAY, gr.pay_for(tier) * float(gr.TYPES.bounty.pay) * pay))
		m.desc = str(d.desc) % str(m.site)
	else:
		var ws: Array = range(g.db.planets.size()).filter(func(i): return g.db.system_of(i) == si and g.progress.planet_open(i))
		if ws.is_empty():
			return {}
		m.merge({"wi": ws[rng.randi() % ws.size()], "site": str(d.place[rng.randi() % d.place.size()]), "theme": str(d.theme)})
		m.reward = g.pay.tidy(minf(gr.MAX_PAY, gr.pay_for(tier) * float(gr.TYPES.bounty.pay) * pay))
		m.desc = str(d.desc) % str(m.site)
	gr.extras(m)
	if str(m.get("mtwist", "")) == "flee":
		m.mtwist = "reinforce"       # they stand and fight, so what they wear stays with you
	return m

# ------------------------------------------------------------- the fight

## Turn a bounty's boss into this contract's named one.
func fit(e: Dictionary, m: Dictionary):
	var key := str(m.get("named", ""))
	if not TABLE.has(key):
		g.leaders.fit(e, m)
		return
	var d: Dictionary = TABLE[key]
	e.named = key
	e.outfit = look(key)
	e.gun = gun_of(key)
	e.line = str(d.line)
	e.hp = float(e.hp) * float(d.hp)
	e.max_hp = e.hp
	e.dmg = float(e.dmg) * float(d.dmg)
	for k in ["rate", "range", "speed"]:
		e[k] = float(d[k])

## They are down, for good: everything of theirs you don't have lies on the
## body, settled once for the contract.
func spoils(e: Dictionary, m: Dictionary) -> Array:
	var key := str(e.get("named", ""))
	if not TABLE.has(key):
		return []
	if not m.has("spoils"):
		st().wins[key] = wins(key) + 1
		var out: Array = missing(key).map(func(sl): return "suit:%s:%s" % [sl, str(TABLE[key].set)])
		if not has_gun(key):
			out.append("gun:%s:%d" % [str(TABLE[key].gun), GUN_R])
		m.spoils = out
		g.once.kill(key)
	# a second trip finds what you left there
	return (m.spoils as Array).filter(func(k): return not has_gun(key) if str(k).begins_with("gun:") else missing(key).has(str(k).split(":")[1])) \
		.map(func(k): return {"k": str(k), "n": 1})

# --------------------------------------------------------------- the look

## Draws a person bigger, flashing when hit and in the boss's own colours
## instead of yours. Stands in for the voxel layer in personal.gd draw().
class Pen:
	var v
	var at := Vector2.ZERO
	var base := 0.0
	var flash := 0.0
	var queue: Array:
		get: return v.queue

	func has_sprite(n: String) -> bool:
		return v.has_sprite(n)

	func sprite(n: String):
		return v.sprite(n)

	func put(n: String, p: Vector2, a: float, sc := 1.0, tint := Color(0, 0, 0, 1), lift := 0.0, order = null):
		v.put(n, at + (p - at) * SIZE, a, sc * SIZE, dyed(tint), base + (lift - base) * SIZE, order)

	## One person's layers, settled together (art/layers.gd).
	func begin_group():
		v.begin_group()

	func end_group():
		v.end_group()

	## Capes and coat tails (cloth.gd).
	func put_cloth(n: String, p: Vector2, a: float, sc: float, tint: Color, lift: float, order: float, slot: int, box: Rect2):
		v.put_cloth(n, at + (p - at) * SIZE, a, sc * SIZE, dyed(tint), base + (lift - base) * SIZE, order, slot, box)

	func dyed(tint: Color) -> Color:
		var slot := int(round(tint.r * 255.0))
		if slot >= TINTS + 40:
			tint.r = float(slot - TINTS) / 255.0
		tint.b = maxf(tint.b, flash)
		return tint

func draw(v, e: Dictionary, lift: float):
	if not v.has_meta("boss_cols"):
		v.set_meta("boss_cols", true)
		for s in COLS:
			v.set_tint(int(s), Color(str(COLS[s])))
	# a light of their own, so the armour reads in a dark cave
	var col := Color(str(g.personal.WEAPONS[e.gun].get("col", "#ffffff")))
	v.add_light((e.p as Vector2) + Vector2(0, 26), lift + 34.0, 80.0, Color(1.0, 0.94, 0.86), 0.8)
	v.add_light((e.p as Vector2) + Vector2(0, -14), lift + 30.0, 70.0, col, 0.8)
	var pen := Pen.new()
	pen.v = v
	pen.at = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2)
	pen.base = lift
	pen.flash = 0.6 * float(e.hit)
	var pose := FoeLook.pose(e, "").replace("rifle", "aim")
	g.personal.draw(pen, pen.at, float(e.face), lift, (e.p as Vector2).y + 0.1, pose, e.outfit, float(e.get("kick", 0.0)))

## Their name over the health bar, once the fight is on.
func name_tag(ci: CanvasItem, e: Dictionary, top: Vector2, now: float):
	if not (e.has("named") or e.has("leader")) or str(e.state) != "fight" or now < float(e.get("quiet_t", 0.0)):
		return
	var f: Font = g.ui.ui_bold if g.get("ui") != null and g.ui.get("ui_bold") != null else ThemeDB.fallback_font
	# set four times the size and drawn small, so it stays sharp zoomed in
	var w := f.get_string_size(str(e.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	ci.draw_set_transform(top + Vector2(10.0, -4.0), 0.0, Vector2(0.25, 0.25))
	ci.draw_string_outline(f, Vector2(-w * 0.5, 0), str(e.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color(0, 0, 0, 0.8))
	ci.draw_string(f, Vector2(-w * 0.5, 0), str(e.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#e8f6ff"))
	ci.draw_set_transform(Vector2.ZERO)

## The picture on their contract: turn it by dragging.
func portrait(m: Dictionary, px: Vector2) -> Control:
	var key := str(m.get("named", ""))
	if not TABLE.has(key):
		return null
	var doll = preload("res://src/ui/inv_doll.gd").new(g, px)
	doll.look = look(key)
	doll.pose = "aim"
	doll.face = PI * 0.5 - 0.35
	return doll
