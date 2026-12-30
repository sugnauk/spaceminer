extends RefCounted
## Who sits across a Broadside table: how well and in what way they play (ai.gd
## LEVELS, WAYS), the most they will put on a match, and the little they say. `face` is a picture card of the command
## deck; they themselves have a head of their own (LOOKS), the same at the table and in
## their picture (folk(), picture()).

const CrewLook := preload("res://src/onfoot/crew_look.gd")
const Portrait := preload("res://src/ui/portrait.gd")

## Clothes (folk.gd), their colour, and a head put together (personal.gd HEADS).
const LOOKS := {
	"pip": {"out": "dockhand", "cloth": 1, "lk": {"head": "round", "hair": "shag", "beard": "short", "mouth": "smile", "extra": "goggles", "skin": 1, "hair_col": 1}},
	"oda": {"out": "engineer", "cloth": 6, "lk": {"head": "broad", "lid": "lashes", "nose": "button", "hair": "braids", "detail": "lines", "mouth": "level", "skin": 8, "hair_col": 5}},
	"sable": {"out": "jacket", "cloth": 16, "lk": {"head": "slim", "hair": "undercut", "brow": "stern", "mark": "scar", "extra": "patch", "mouth": "smirk", "skin": 4, "hair_col": 1}},
	"tamsin": {"out": "coat", "cloth": 2, "lk": {"head": "slim", "lid": "lashes", "nose": "button", "hair": "bob", "extra": "headset", "jewel": "hoops", "skin": 6, "hair_col": 0}},
	"halloran": {"out": "officer", "cloth": 7, "head": "peak2"},
	"scan": {"out": "pilot", "cloth": 13, "lk": {"head": "slim", "lid": "lashes", "nose": "button", "hair": "curls", "mark": "freckles", "mouth": "smile", "skin": 9, "hair_col": 0}},
	"mother": {"out": "coat", "cloth": 14, "lk": {"head": "broad", "hair": "tonsure", "beard": "long", "brow": "heavy", "detail": "lines", "skin": 7, "hair_col": 5}},
	"ines": {"out": "pilot", "cloth": 0, "lk": {"head": "round", "lid": "lashes", "nose": "button", "hair": "long", "detail": "lines", "skin": 6, "hair_col": 5}},
	"benno": {"out": "jacket", "cloth": 0, "lk": {"head": "broad", "hair": "pomp", "beard": "stubble", "brow": "heavy", "mouth": "goldtooth", "skin": 3, "hair_col": 0}},
	"auric": {"out": "coat", "cloth": 9, "lk": {"head": "slim", "hair": "slick", "beard": "goatee", "jewel": "stud", "skin": 9, "hair_col": 0}},
	"vesper": {"out": "officer", "cloth": 14, "lk": {"head": "slim", "lid": "lashes", "nose": "button", "hair": "hime", "eyes": "ice", "brow": "stern", "skin": 5, "hair_col": 1}},
	"vane": {"out": "blazer", "cloth": 9, "lk": {"head": "slim", "lid": "lashes", "nose": "button", "hair": "captain", "eyes": "amber", "jewel": "hoops", "mouth": "smirk", "skin": 2, "hair_col": 6}},
}
static var _made := {}

const LIST := {
	"pip": {"folk": "dockhand", "name": "Pip Arlo", "job": "Dock hand", "level": "casual", "way": "even", "face": 9, "most": 100,
		"about": "Learned it last week. Plays the picture cards because they look good, and raises when happy.",
		"hello": "You know the rules? Good. Tell me if I get them wrong.", "ahead": "Wait, am I winning?", "behind": "I had a plan. It was that ship.", "sink": "It sank! Was that me? That was me!",
		"big": "I raise! That's what you say, right?", "won": "I won? I won!", "lost": "Good game. I'll get you next shift.", "even": "Can we both say we won?"},
	"oda": {"folk": "engineer", "name": "Oda Renn", "job": "Asteroid miner", "level": "regular", "way": "miner", "face": 2 * 13 + 10, "most": 250,
		"about": "Patient. Hardly ever bluffs, so listen when a raise comes.",
		"hello": "No hurry. Rock doesn't run away, and neither do I.", "ahead": "Slow and steady fills the hold.", "behind": "Seen worse seams than this.", "sink": "That seam's played out.",
		"big": "There's the vein.", "won": "Good haul. Same time tomorrow?", "lost": "You found more ore than I did.", "even": "Level load. Fair enough."},
	"sable": {"folk": "jacket", "name": "Sable Quist", "job": "Between ships", "level": "regular", "way": "raider", "face": 2 * 13 + 9, "most": 500,
		"about": "Raises on nothing at all and dares you to call it.",
		"hello": "Sit. Hands where I can see them.", "ahead": "You can still jump. I'd let you.", "behind": "Cute. Do it again.", "sink": "Down she goes.",
		"big": "Boarding party.", "won": "Pleasure robbing you.", "lost": "Keep the pot. I know where you dock.", "even": "Nobody walks away from a draw rich."},
	"tamsin": {"folk": "coat", "name": "Tamsin Vole", "job": "Cargo broker", "level": "veteran", "way": "merchant", "face": 13 + 9, "most": 1000,
		"about": "Never wastes a ship. Folds what can't win before you can hurt it.",
		"hello": "Everything on this table has a price. Shall we?", "ahead": "My margins look healthy.", "behind": "A temporary dip.", "sink": "I'll send you the bill.",
		"big": "Bulk discount.", "won": "A pleasure doing business.", "lost": "I'll write it off.", "even": "We break even. How dull."},
	"halloran": {"folk": "officer", "name": "Commander Halloran", "job": "Concord Navy, off duty", "level": "veteran", "way": "officer", "face": 13 + 10, "most": 1000,
		"about": "Holds the line. Raises good hands, and doesn't scare easily.",
		"hello": "Standard rules. Good luck, captain.", "ahead": "The line is holding.", "behind": "Noted.", "sink": "Target down. Next.",
		"big": "All batteries.", "won": "Well fought. The Navy could use you.", "lost": "I'll be studying that one.", "even": "An honourable draw."},
	"scan": {"folk": "pilot", "name": "Ilse Marrow", "job": "Survey pilot", "level": "regular", "way": "even", "face": 3 * 13 + 9, "most": 250,
		"about": "Tries every ship once to see what it does.",
		"hello": "I've played this in eleven systems. The snacks are worst here.", "ahead": "Nice view from up here.", "behind": "Uncharted. I like it.", "sink": "Oh, that left a mark on the map.",
		"big": "Now that's a find.", "won": "Marked on the chart.", "lost": "Lovely. Show me how you did that.", "even": "Same place, same time. Funny."},
	"mother": {"folk": "coat", "name": "Old Marrec", "job": "Forty years at this table", "level": "master", "way": "legend", "face": 2 * 13 + 11, "most": 2500,
		"about": "Works out what you must be holding from the card you let them see.",
		"hello": "I've been waiting for somebody to sit there.", "ahead": "You have three turns to change my mind.", "behind": "Ah. Finally.", "sink": "One less light in the sky.",
		"big": "I was saving those.", "won": "You're close. Come back.", "lost": "Forty years, and you do that. Again.", "even": "Neither of us. I can live with that."},
}
## Those you only meet at a cup (cup.gd).
const CUP := {
	"ines": {"folk": "pilot", "name": "Ines Darro", "job": "Ferry captain", "level": "casual", "way": "even", "face": 10, "most": 0,
		"about": "Thirty years on the same ferry. Plays the way she docks: slowly, and right up against you.",
		"hello": "I have a crossing in an hour. Let's see.", "ahead": "Mind the gap.", "behind": "We may be running late.", "sink": "Everybody off.",
		"big": "Full boat.", "won": "On time, for once.", "lost": "Well sailed. I'll tell the passengers.", "even": "We've arrived together."},
	"benno": {"folk": "jacket", "name": "Benno Hark", "job": "Won the Dockside three times", "level": "regular", "way": "raider", "face": 11, "most": 0,
		"about": "Has won the Dockside three times and will mention it. Raises early, raises often.",
		"hello": "Three times. Just so you know.", "ahead": "This is how I won the second one.", "behind": "This is how I nearly lost the third.", "sink": "Next!",
		"big": "I practised that one.", "won": "They'll need a bigger plate.", "lost": "It's still three times.", "even": "Nobody counts draws."},
	"auric": {"folk": "coat", "name": "Auric Sane", "job": "Ship auctioneer", "level": "veteran", "way": "merchant", "face": 13 + 11, "most": 0,
		"about": "Knows what every ship on the table is worth, and what you will pay to keep it.",
		"hello": "Shall we open the bidding?", "ahead": "Going once.", "behind": "A strong bid. I respect it.", "sink": "Sold.",
		"big": "I'll take the whole lot.", "won": "Going, going, gone.", "lost": "To the captain opposite. Congratulations.", "even": "No sale today."},
	"vesper": {"folk": "officer", "name": "Vesper Dane", "job": "Champion of the lanes", "level": "master", "way": "legend", "face": 3 * 13 + 11, "most": 0,
		"about": "Never looks at the table. Looks at you, and plays what you were afraid of.",
		"hello": "I watched all your matches. All of them.", "ahead": "You did this in the first round, too.", "behind": "That one was new.", "sink": "You liked that ship.",
		"big": "I've been wanting to show you these.", "won": "Come back. I mean it.", "lost": "There it is. Take good care of it.", "even": "Again. Right now."},
}
## Who plays for the casino, for anything you have (casino/casino.gd high_stakes()).
const HOUSE := {
	"vane": {"folk": "blazer", "name": "Corvina Vane", "job": "Plays for the house", "level": "master", "way": "legend", "face": 2 * 13 + 11, "most": 2500, "house": true,
		"about": "The Perihelion's own player. She takes any stake you can cover, one big match at a time.",
		"hello": "Any stake you like. The house is good for it.", "ahead": "The star always wins in the end.", "behind": "The house is patient.", "sink": "That one is ours.",
		"big": "Shall we make it interesting?", "won": "Thank you for your custom.", "lost": "Paid in full. Do stay for a drink.", "even": "The house keeps nothing. Tonight."},
}
const TEACHER := {"name": "Pip Arlo", "job": "Dock hand", "level": "casual", "way": "even", "face": 9}

## Who sits at a great station's table, by the system's key: always the same one.
const AT := {"crossroads": "mother", "kepler": "pip", "ember": "halloran", "glacier": "halloran", "clan_hold": "sable",
	"vharr_hive": "", "silith": "", "keth": "", "broodfall": "", "vharr_gate": ""}     # nobody plays among the Vharr

static func host(key: String) -> String:
	if AT.has(key):
		return AT[key]
	return ["oda", "sable", "tamsin", "scan", "pip"][absi(hash(key)) % 5]

## What the others call them.
static func short(id: String) -> String:
	var l: PackedStringArray = str(who(id).name).split(" ")
	return l[1] if l[0] in ["Old", "Commander"] else l[0]

## Your own crew play too (stations/crew_game.gd): "mate:<id>", made from who
## they are. table.gd sets how to find one.
const MATE := {"hello": "Go easy on me, captain. Or don't.", "ahead": "Is this mutiny? It feels a bit like mutiny.", "behind": "You're the captain in here too, are you?", "sink": "Sorry, captain.",
	"big": "Extra dessert says I have it.", "won": "I'm telling everyone at breakfast.", "lost": "Fine. I'll do the washing up.", "even": "Nobody washes up, then."}
const STYLE := {"brave": "raider", "greedy": "merchant", "easy": "miner", "cards": "legend", "grump": "officer", "neat": "officer"}
const FACES := [9, 10, 11, 22, 23, 24, 35, 36, 37, 48, 49, 50]      # the picture cards
static var find := Callable()    # id -> crew.gd's person, {} if they are gone

static func mate(c: Dictionary) -> String:
	return "mate:%d" % int(c.id)

static func _mate(id: String) -> Dictionary:
	var c: Dictionary = find.call(int(id.get_slice(":", 1))) if find.is_valid() else {}
	var o := {"folk": "jacket", "name": "One of your crew", "job": "Your crew", "level": "regular", "way": "even", "face": 9, "most": 100, "about": "Plays at your table between chores."}
	if not c.is_empty():
		var sharp: bool = (c.traits as Array).has("cards")
		o.name = str(c.name)
		o.level = ["casual", "regular", "veteran", "master"][clampi(int(c.skill) - 1 + (1 if sharp else 0), 0, 3)]
		for x in c.traits:
			o.way = STYLE.get(x, o.way)
		o.face = FACES[absi(hash(c.name)) % FACES.size()]
		o.about = "One of your crew. " + ("Never seems to lose, and nobody has worked out how." if sharp else "Plays at your table between chores.")
	return o.merged(MATE)

## Them as a crew_look.gd person: your crew are themselves.
static func person(id: String) -> Dictionary:
	if id.begins_with("mate:"):
		var c: Dictionary = find.call(int(id.get_slice(":", 1))) if find.is_valid() else {}
		if not c.is_empty():
			return c
	if not _made.has(id):
		var o := who(id)
		_made[id] = Portrait.make((LOOKS.get(id, {"out": str(o.folk), "cloth": 11}) as Dictionary).merged({"name": str(o.name)}))
	return _made[id]

## And as folk.gd draws them, at a table.
static func folk(id: String) -> Dictionary:
	return CrewLook.who(person(id))

static func picture(id: String) -> Texture2D:
	return Portrait.of(person(id))

static func who(id: String) -> Dictionary:
	if id.begins_with("mate:"):
		return _mate(id)
	return LIST.get(id, CUP.get(id, HOUSE.get(id, LIST.pip)))
