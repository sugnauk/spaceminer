extends RefCounted
## Broadside's ship cards. Every ship of the game has one: the hulls you can buy
## come from content.json (name, maker, class, model and words), the ships of the
## fleets, the outlaws and the police from OTHERS here. A card's strength has
## nothing to do with the ship's own numbers: it is an ability and the base
## power that goes with it, so all cards are worth about the same.
##
## A new hull gets a card by itself, from its role (ROLE_AB). To give it one of
## its own, add its key to a row of CARDS. Test: broadside.test_cards.
##
## Base powers (ABILITIES[..].base, by the ability's number) come from
## tools/broadside_sim.gd: change an ability, run it, and set the base until the
## card wins half its battles.

const FStyle := preload("res://src/factions/faction_style.gd")

## What a ship can do. `text` is on the card: %d is its number, $ its suit.
## `short` is its name, `base` {number: base power}.
const ABILITIES := {
	"plain": {"short": "Reliable", "icon": "badge", "text": "No tricks, no limits.", "base": {0: 17}},
	"low": {"short": "Nimble", "icon": "dash", "text": "2s to 5s gain +%d each.", "base": {2: 11, 3: 9}},
	"ore": {"short": "Prospector", "icon": "pick", "text": "2s, 3s and 4s are worth %d each.", "base": {8: 7, 10: -2}},
	"suit": {"short": "Specialist", "icon": "module", "text": "$ gain +%d each.", "base": {3: 12}},
	"ignore": {"short": "Evasive", "icon": "ghost", "text": "Once a match, takes a card of a suit it has.", "base": {0: 36}},
	"pair": {"short": "Twin guns", "icon": "bolt", "text": "A pair played here gains +%d.", "base": {4: 4, 6: 8}},
	"few": {"short": "Heavy", "icon": "ingot", "text": "Takes only %d plays in a match.", "base": {2: 54, 3: 47}},
	"single": {"short": "Ponderous", "icon": "gear", "text": "Takes one card at a time, never a pair or more.", "base": {0: 47}},
	"carrier": {"short": "Flight deck", "icon": "drone", "text": "+1 each time you play on another of your ships, up to +%d.", "base": {7: 31, 10: 36}},
	"raid": {"short": "Boarders", "icon": "grenade", "text": "+2 for a card whose rank lies on the ship opposite, up to +%d.", "base": {4: 24, 6: 24}},
	"free": {"short": "Surveyor", "icon": "scan", "text": "Takes any number of $.", "base": {0: 37}},
	"variety": {"short": "Explorer", "icon": "galaxy", "text": "+%d for each suit it holds.", "base": {2: 5, 3: -1}},
	"court": {"short": "Command", "icon": "factions", "text": "Jacks, queens and kings gain +%d each.", "base": {2: 9, 3: 4}},
	"first": {"short": "Alpha strike", "icon": "missile", "text": "Its first card gains +%d.", "base": {6: 2, 9: 6}},
	"cargo": {"short": "Deep hold", "icon": "crate", "text": "+%d once it holds four cards.", "base": {6: 9, 9: 3}},
	"proud": {"short": "Proud", "icon": "trophy", "text": "Takes only cards worth %d or more.", "base": {5: 43, 7: 51}},
	"smuggle": {"short": "Contraband", "icon": "backroom", "text": "+2 each time you discard, up to +%d.", "base": {6: 14, 8: 13}},
	"salvage": {"short": "Salvager", "icon": "salvage", "text": "+1 for each card thrown away or shot off, up to +%d.", "base": {6: 19, 9: 19}},
	"underdog": {"short": "Underdog", "icon": "fist", "text": "+%d if the ship opposite starts stronger.", "base": {5: 8, 6: 10}},
	"swarm": {"short": "Swarm", "icon": "fleet", "text": "+%d for each of your ships not sunk.", "base": {2: 9}},
	"grow": {"short": "Resonance", "icon": "burst", "text": "+%d with every play here, up to +6.", "base": {2: 6}},
	"ties": {"short": "Hold the line", "icon": "shield", "text": "Wins a level battle.", "base": {0: 14}},
	"late": {"short": "Ambush", "icon": "mine", "text": "The card that fills it gains +%d.", "base": {5: 9, 8: 3}},
}
const SUITS := ["Hearts", "Diamonds", "Clubs", "Spades"]

## [ability, its number, its suit, the ships]
const CARDS := [
	["plain", 0, -1, "packhorse halyard concord.cruiser war.cruiser rust.cruiser vharr.cruiser unit.hauler outrider sparrow"],
	["low", 2, -1, "cruiser skiff prospector kestrel concord.fighter war.fighter gaff barnacle unit.shuttle sirocco"],
	["low", 3, -1, "rust.fighter vharr.fighter vharr.sliver tern"],
	["ore", 8, -1, "cutter badger quarryman mattock unit.barge"],
	["ore", 10, -1, "dreadminer dragline forge derrick"],
	["suit", 3, 3, "swift vharr.interceptor stiletto"],
	["suit", 3, 2, "talon concord.interceptor broadsword"],
	["suit", 3, 0, "petrel war.interceptor rust.interceptor"],
	["suit", 3, 1, "buckler police.exciseman"],
	["ignore", 0, -1, "halberd concord.frigate war.frigate rust.frigate drover cataphract turbot"],
	["pair", 4, -1, "concord.destroyer war.destroyer lancer partisan katar"],
	["pair", 6, -1, "rust.destroyer vharr.destroyer gemini"],
	["few", 2, -1, "concord.battleship war.battleship palatine"],
	["few", 3, -1, "warhammer bastion rust.battleship"],
	["single", 0, -1, "concord.dreadnought war.dreadnought margrave claymore titan.concord titan.rust"],
	["carrier", 10, -1, "concord.carrier war.carrier monarch seneschal rust.carrier mother.concord"],
	["carrier", 7, -1, "pilgrim tender unit.carrier chamberlain vharr.cradle mother.rust"],
	["raid", 6, -1, "pirate.flenser pirate.grapnel rust.gunship pirate.undertow pirate.marlinspike scythe"],
	["raid", 4, -1, "ghostrunner rust.corvette vharr.shrike"],
	["free", 0, 0, "seeker condor"],
	["free", 0, 1, "heron lifeline"],
	["free", 0, 2, "vharr.mantle wraith eclipse"],
	["free", 0, 3, "kingfisher aurelia"],
	["variety", 2, -1, "nomad albatross sojourn arbour"],
	["variety", 3, -1, "chorale unit.refinery cauldron"],
	["court", 2, -1, "tusker consul war.gunship concord.gunship mace police.magistrate"],
	["court", 3, -1, "culverin poleaxe pirate.gallowglass vharr.gunship police.truncheon"],
	["first", 6, -1, "samara war.corvette concord.corvette vharr.corvette vesper glaive"],
	["first", 9, -1, "flint hawkmoth merlin bombard"],
	["cargo", 6, -1, "mule bullock percheron unit.freighter rust.hauler concord.hauler vharr.hauler"],
	["cargo", 9, -1, "leviathan dray teamster clydesdale stevedore"],
	["proud", 5, -1, "paragon gyrfalcon vharr.battleship"],
	["proud", 7, -1, "worldbreaker titan.vharr vharr.dreadnought rust.dreadnought"],
	["smuggle", 6, -1, "cuttle starling goshawk mistral"],
	["smuggle", 8, -1, "blackcap"],
	["salvage", 6, -1, "scrapjaw limpet trawler capstan war.repair rust.repair"],
	["salvage", 9, -1, "dredger unit.crusher unit.titan"],
	["underdog", 6, -1, "oruun.skiff lodestar floe"],
	["underdog", 5, -1, "hound police.bailiff hunter.headsman"],
	["swarm", 2, -1, "vharr.frigate vharr.carrier mother.vharr harrow"],
	["grow", 2, -1, "cantor sixth fermata unit.tanker"],
	["ties", 0, -1, "castellan"],
	["late", 5, -1, "nightjar duskwing strix"],
	["late", 8, -1, "nocturne cormorant"],
]
## A hull with no row of its own: the first word its role holds decides.
const ROLE_AB := [["miner", "ore", 8], ["haul", "cargo", 6], ["freight", "cargo", 6], ["transport", "cargo", 9], ["salvag", "salvage", 6], ["smuggl", "smuggle", 6], ["interceptor", "suit", 3], ["fighter", "low", 2],
	["bomber", "first", 6], ["gunship", "court", 2], ["carrier", "carrier", 7], ["explor", "variety", 2], ["survey", "free", 0], ["scan", "free", 0], ["battle", "few", 2], ["dreadnought", "single", 0]]

const FLEETS := {"concord": ["Concord", "Aurelian Concord"], "rust": ["Clan", "Rustbanner Clans"], "vharr": ["Vharr", "Vharr Swarm"], "war": ["Company", "Your company"]}
const CLS := {"fighter": "S", "interceptor": "S", "gunship": "S", "corvette": "S", "frigate": "M", "destroyer": "M", "repair": "M", "hauler": "M", "cruiser": "L", "battleship": "XL", "carrier": "XL", "dreadnought": "XL"}
const SIZES := {"S": "Small", "M": "Medium", "L": "Large", "XL": "Capital", "X": "Colossal"}
## The words on the fleets' ships.
const FLEET_WORDS := {
	"concord": {"fighter": "Flown by the book. The book is very good.", "interceptor": "First to the scene, first to file the report.", "gunship": "Turns up when the letter was ignored.", "corvette": "Small enough for a gate queue, armed enough to skip it.",
		"frigate": "The hull most Concord captains learn on.", "destroyer": "Two batteries, one order.", "cruiser": "Patrols the same lane for thirty years and likes it.", "battleship": "Seldom moves. Seldom has to.",
		"carrier": "An academy, a harbour and a warning.", "dreadnought": "The Senate votes before it turns round.", "hauler": "Relief grain, sealed and stamped twice."},
	"rust": {"fighter": "Welded on Monday, flown on Tuesday.", "interceptor": "All engine, and somebody's cousin.", "gunship": "Paid for by whoever it met last.", "corvette": "Carries a boarding ladder and good manners.", "frigate": "Three clans built it. Four claim it.",
		"destroyer": "Two hulls that used to disagree.", "cruiser": "Older than its captain, and tougher.", "battleship": "Armour on armour on armour.", "carrier": "A scrapyard that launches fighters.", "dreadnought": "Every plate has a name on it.", "hauler": "What falls off a Concord freighter lands here.",
		"repair": "It mends what it finds, then keeps it."},
	"vharr": {"fighter": "Grown in an hour, spent in a minute.", "interceptor": "It smells an engine from half a system away.", "gunship": "The teeth came first, the ship round them.", "corvette": "It doesn't dock. It latches.", "frigate": "Where there is one, count again.",
		"destroyer": "Two mouths, one hunger.", "cruiser": "It hums, and the others answer.", "battleship": "Shell thicker than a station wall.", "carrier": "Not a hangar. A womb.", "dreadnought": "The Hive leans on it, and it leans back.", "hauler": "Carries flesh out and shell home."},
	"war": {"fighter": "Your colours, your payroll.", "interceptor": "Launched before the alarm has finished.", "gunship": "For arguments with pirates.", "corvette": "The workhorse of a young company.", "frigate": "Holds a line while the freighters run.", "destroyer": "Bought second, regretted never.",
		"cruiser": "The day a company becomes a power.", "battleship": "Your name in letters ten metres high.", "carrier": "It brings the whole company along.", "dreadnought": "Nobody asks what it cost.", "repair": "The best-loved ship in any fleet."},
}
## Ships nobody sells: id -> [name, model, who flies it, size, role, words]
const OTHERS := {
	"pirate.flenser": ["Flenser", "vx_pirate_flenser", "Pirates", "S", "Pirate cutter", "It takes the cargo off in strips."],
	"pirate.grapnel": ["Grapnel", "vx_pirate_grapnel", "Pirates", "M", "Pirate boarder", "Four hooks, and no brakes to speak of."],
	"pirate.marlinspike": ["Marlinspike", "vx_pirate_marlinspike", "Pirates", "M", "Pirate gunship", "Made for undoing other people's work."],
	"pirate.undertow": ["Undertow", "vx_pirate_undertow", "Pirates", "L", "Pirate raider", "By the time you feel it, you are moving."],
	"pirate.gallowglass": ["Gallowglass", "vx_pirate_gallowglass", "Pirates", "L", "Pirate flagship", "Its captain has never once been introduced."],
	"police.exciseman": ["Exciseman", "vx_police_exciseman", "System Security", "S", "Customs inspector", "Open the hold, please. All of it."],
	"police.bailiff": ["Bailiff", "vx_police_bailiff", "System Security", "M", "Police cutter", "It has a list, and time."],
	"police.truncheon": ["Truncheon", "vx_police_truncheon", "System Security", "M", "Police gunship", "Asks once."],
	"police.magistrate": ["Magistrate", "vx_police_magistrate", "System Security", "L", "Police flagship", "A courthouse with engines, and guns for the appeal."],
	"hunter.headsman": ["Headsman", "vx_hunter_headsman", "The guild", "M", "Bounty hunter", "It has your picture on the wall."],
	"vharr.sliver": ["Sliver", "vx_vharr_sliver", "Vharr Swarm", "S", "Vharr dart", "You never see the first one."],
	"vharr.shrike": ["Shrike", "vx_vharr_shrike", "Vharr Swarm", "M", "Vharr hunter", "It keeps what it catches."],
	"vharr.mantle": ["Mantle", "vx_vharr_mantle", "Vharr Swarm", "M", "Vharr stealth ship", "A patch of dark that breathes."],
	"vharr.cradle": ["Cradle", "vx_vharr_cradle", "Vharr Swarm", "L", "Vharr carrier", "It hatches as it flies."],
	"oruun.skiff": ["Oruun Skiff", "vx_oruun_skiff", "The Oruun", "S", "Singer's boat", "One note, held until somebody answers."],
	"sixth": ["The Sixth Ship", "vx_sixth_ship", "The Oruun", "XL", "Lost ship", "Nine left, five arrived. This one kept singing."],
	"fermata": ["The Fermata", "vx_fermata", "Oruun and Thessil", "XL", "Home ship", "No guns, no owner, and anybody may dock."],
	"titan.concord": ["Concord Titan", "vx_titan_concord", "Aurelian Concord", "XL", "Titan", "Four batteries, two hangars, one trench nobody mentions."],
	"titan.rust": ["Clan Titan", "vx_titan_rust", "Rustbanner Clans", "XL", "Titan", "A dozen banners, and for once one heading."],
	"titan.vharr": ["Vharr Titan", "vx_titan_vharr", "Vharr Swarm", "XL", "Titan", "It was a moon's worth of hunger once."],
	"mother.concord": ["Concord Mothership", "vx_mother_concord", "Aurelian Concord", "XL", "Mothership", "A city that votes on where to go."],
	"mother.rust": ["Clan Mothership", "vx_mother_rust", "Rustbanner Clans", "XL", "Mothership", "Home, market and oath stone."],
	"mother.vharr": ["Vharr Mothership", "vx_mother_vharr", "Vharr Swarm", "XL", "Mothership", "Everything the Swarm knows, it knows here."],
}
const UNITS := {"shuttle": "S", "barge": "M", "freighter": "L", "crusher": "L", "carrier": "L", "refinery": "XL", "titan": "XL", "hauler": "M", "tanker": "S"}      # your fleet's ships in content.json UNITS

## The decks: [name, what it plays like, who is in it]. A rule is "brand:", "id:"
## or "size:" and what to look for; a ship is in when any fits.
const DECKS := {
	"galactic": ["Galactic", "Every ship there is.", ["*"]],
	"frontier": ["Frontier", "Small ships that make low cards count.", ["brand:Halcyon", "brand:Your company", "id:cruiser skiff prospector cutter badger mule drover packhorse pilgrim halyard sparrow petrel barnacle cuttle limpet turbot lodestar samara unit.shuttle unit.barge unit.tanker unit.hauler hound"]],
	"admiralty": ["Admiralty", "Strong ships with strict rules.", ["brand:Aurelian", "brand:WarTech", "brand:Corvane", "brand:System Security", "id:gyrfalcon bastion"]],
	"outlaw": ["Outlaw", "Ambush, contraband and matching ranks.", ["brand:Umbra", "brand:Pirates", "brand:Unregistered", "id:turbot cuttle hound hunter.headsman scrapjaw rust.fighter rust.gunship rust.corvette eclipse"]],
	"industrial": ["Industrial", "Fill the hold and waste nothing.", ["brand:Optimus", "brand:Atlas", "brand:Tidewright", "id:unit. rust.hauler concord.hauler vharr.hauler war.repair rust.repair"]],
	"explorer": ["Explorer", "Every suit is welcome.", ["brand:Helix", "brand:Halcyon", "brand:The Oruun", "brand:The Thessil", "brand:Oruun and", "id:unit.refinery wraith"]],
	"legends": ["Legends", "The ones people tell stories about.", ["id:titan. mother. fermata sixth paragon worldbreaker gyrfalcon margrave monarch leviathan bastion claymore derrick clydesdale eclipse skiff police.magistrate pirate.gallowglass vharr.cradle vharr.dreadnought rust.dreadnought concord.dreadnought cantor chorale samara arbour hunter.headsman"]],
	"concord": ["Concord Navy", "Order, rank and a flight deck.", ["brand:Aurelian", "brand:System Security", "id:paragon palatine"]],
	"clans": ["Clan Moot", "Raiders, salvage and thick armour.", ["brand:Rustbanner", "id:barnacle scrapjaw limpet dredger capstan trawler mace gaff"]],
	"swarm": ["Vharr Brood", "Many mouths, and one hunger.", ["brand:Vharr", "id:sixth"]],
}

static var _all := {}            # id -> the card
static var _decks := {}
static var _hulls: Array = []

## Read the ships of the game (once): `data` is content.json.
static func load_data(data: Dictionary):
	if not _all.is_empty():
		return
	for h in data.HULLS:
		_add(str(h.key), str(h.name), "vx_ship_" + str(h.key), str(h.brand), str(h.cls), str(h.role), str(h.desc))
		_hulls.append(str(h.key))
	for f in FLEETS:
		for k in FLEET_WORDS[f]:
			var st: Dictionary = FStyle.SHIPS["you" if f == "war" else f]
			_add(f + "." + k, "%s %s" % [FLEETS[f][0], k.capitalize()], str(st[k]), FLEETS[f][1], CLS[k], "Repair ship" if k == "repair" else k.capitalize(), FLEET_WORDS[f][k])
	for k in OTHERS:
		var o: Array = OTHERS[k]
		_add(k, o[0], o[1], o[2], o[3], o[4], o[5])
	for u in data.UNITS:
		if UNITS.has(str(u.key)):
			_add("unit." + str(u.key), str(u.name), "vx_unit_" + str(u.key), "Your company", UNITS[u.key], str(u.name), str(u.desc))
	for r in CARDS:
		for id in str(r[3]).split(" "):
			if _all.has(id):
				_give(_all[id], r[0], r[1], r[2])
	for id in _all:
		if not _all[id].has("ab"):
			var c: Dictionary = _all[id]
			_give(c, "plain", 0, -1)
			for q in ROLE_AB:
				if str(c.role).to_lower().contains(q[0]):
					_give(c, q[1], q[2], id.length() % 4)
					break
	for d in DECKS:
		_decks[d] = _all.keys().filter(func(id): return _fits(_all[id], DECKS[d][2]))

static func _add(id: String, nm: String, model: String, brand: String, cls: String, role: String, words: String):
	_all[id] = {"id": id, "name": nm, "model": model, "brand": brand, "cls": cls, "role": role, "words": words}

static func _give(c: Dictionary, ab: String, n: int, suit: int):
	c.ab = ab
	c.n = n
	c.suit = suit if ab in ["suit", "free"] else -1
	c.base = int(ABILITIES[ab].base[n])
	var tx: String = ABILITIES[ab].text
	c.text = (tx % n if tx.contains("%d") else tx).replace("$", SUITS[c.suit])

static func _fits(c: Dictionary, rules: Array) -> bool:
	for r in rules:
		if r == "*":
			return true
		var kind: String = str(r).get_slice(":", 0)
		var what: String = str(r).substr(kind.length() + 1)
		if kind == "brand" and str(c.brand).begins_with(what):
			return true
		if kind == "id":
			for w in what.split(" "):
				if c.id == w or (w.ends_with(".") and str(c.id).begins_with(w)):
					return true
	return false

static func card(id: String) -> Dictionary:
	return _all[id]

static func has(id: String) -> bool:
	return _all.has(id)

static func ids() -> Array:
	return _all.keys()

static func deck(k: String) -> Array:
	return _decks.get(k, _decks.galactic)
