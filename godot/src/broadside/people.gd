extends RefCounted
## Who sits across a Broadside table: how well and in what way they play (ai.gd
## LEVELS, WAYS), the ship decks they like, the most they will put on a match,
## and the little they say. `face` is a picture card of the command deck.

const LIST := {
	"pip": {"folk": "dockhand", "name": "Pip Arlo", "job": "Dock hand", "level": "casual", "way": "even", "face": 9, "decks": ["frontier", "industrial"], "most": 100,
		"about": "Learned it last week. Plays the picture cards first because they look good.",
		"hello": "You know the rules? Good. Tell me if I get them wrong.", "ahead": "Wait, am I winning?", "behind": "I had a plan. It was that ship.", "sink": "It sank! Was that me? That was me!",
		"big": "Oh, that's a lot of cards.", "won": "I won? I won!", "lost": "Good game. I'll get you next shift.", "even": "Can we both say we won?"},
	"oda": {"folk": "engineer", "name": "Oda Renn", "job": "Asteroid miner", "level": "regular", "way": "miner", "face": 2 * 13 + 10, "decks": ["industrial", "frontier"], "most": 250,
		"about": "Patient. Saves matching cards and plays them together.",
		"hello": "No hurry. Rock doesn't run away, and neither do I.", "ahead": "Slow and steady fills the hold.", "behind": "Seen worse seams than this.", "sink": "That seam's played out.",
		"big": "There's the vein.", "won": "Good haul. Same time tomorrow?", "lost": "You found more ore than I did.", "even": "Level load. Fair enough."},
	"sable": {"folk": "jacket", "name": "Sable Quist", "job": "Between ships", "level": "regular", "way": "raider", "face": 2 * 13 + 9, "decks": ["outlaw", "clans"], "most": 500,
		"about": "Always wants more ships on the table. Trouble finds them all.",
		"hello": "Sit. Hands where I can see them.", "ahead": "You can still jump. I'd let you.", "behind": "Cute. Do it again.", "sink": "Down she goes.",
		"big": "Boarding party.", "won": "Pleasure robbing you.", "lost": "Keep the pot. I know where you dock.", "even": "Nobody walks away from a draw rich."},
	"tamsin": {"folk": "coat", "name": "Tamsin Vole", "job": "Cargo broker", "level": "veteran", "way": "merchant", "face": 13 + 9, "decks": ["industrial", "galactic"], "most": 1000,
		"about": "Never wastes a card. Throws away the bad ones before you notice.",
		"hello": "Everything on this table has a price. Shall we?", "ahead": "My margins look healthy.", "behind": "A temporary dip.", "sink": "I'll send you the bill.",
		"big": "Bulk discount.", "won": "A pleasure doing business.", "lost": "I'll write it off.", "even": "We break even. How dull."},
	"halloran": {"folk": "officer", "name": "Commander Halloran", "job": "Concord Navy, off duty", "level": "veteran", "way": "officer", "face": 13 + 10, "decks": ["admiralty", "concord"], "most": 1000,
		"about": "Wins each battle by as little as possible, and wins enough of them.",
		"hello": "Standard rules. Good luck, captain.", "ahead": "The line is holding.", "behind": "Noted.", "sink": "Target down. Next.",
		"big": "All batteries.", "won": "Well fought. The Navy could use you.", "lost": "I'll be studying that one.", "even": "An honourable draw."},
	"scan": {"folk": "pilot", "name": "Ilse Marrow", "job": "Survey pilot", "level": "regular", "way": "even", "face": 3 * 13 + 9, "decks": ["explorer", "galactic"], "most": 250,
		"about": "Tries every ship once to see what it does.",
		"hello": "I've played this in eleven systems. The snacks are worst here.", "ahead": "Nice view from up here.", "behind": "Uncharted. I like it.", "sink": "Oh, that left a mark on the map.",
		"big": "Now that's a find.", "won": "Marked on the chart.", "lost": "Lovely. Show me how you did that.", "even": "Same place, same time. Funny."},
	"mother": {"folk": "coat", "name": "Old Marrec", "job": "Forty years at this table", "level": "master", "way": "legend", "face": 2 * 13 + 11, "decks": ["legends", "galactic", "clans"], "most": 2500,
		"about": "Remembers every card and works out what you must be holding.",
		"hello": "I've been waiting for somebody to sit there.", "ahead": "You have three turns to change my mind.", "behind": "Ah. Finally.", "sink": "One less light in the sky.",
		"big": "I was saving those.", "won": "You're close. Come back.", "lost": "Forty years, and you do that. Again.", "even": "Neither of us. I can live with that."},
}
## Those you only meet at a cup (cup.gd).
const CUP := {
	"ines": {"folk": "pilot", "name": "Ines Darro", "job": "Ferry captain", "level": "casual", "way": "even", "face": 10, "decks": ["frontier", "galactic"], "most": 0,
		"about": "Thirty years on the same ferry. Plays the way she docks: slowly, and right up against you.",
		"hello": "I have a crossing in an hour. Let's see.", "ahead": "Mind the gap.", "behind": "We may be running late.", "sink": "Everybody off.",
		"big": "Full boat.", "won": "On time, for once.", "lost": "Well sailed. I'll tell the passengers.", "even": "We've arrived together."},
	"benno": {"folk": "jacket", "name": "Benno Hark", "job": "Won the Dockside three times", "level": "regular", "way": "raider", "face": 11, "decks": ["outlaw", "industrial"], "most": 0,
		"about": "Has won the Dockside three times and will mention it. Goes for the nearest ship and keeps going.",
		"hello": "Three times. Just so you know.", "ahead": "This is how I won the second one.", "behind": "This is how I nearly lost the third.", "sink": "Next!",
		"big": "I practised that one.", "won": "They'll need a bigger plate.", "lost": "It's still three times.", "even": "Nobody counts draws."},
	"auric": {"folk": "coat", "name": "Auric Sane", "job": "Ship auctioneer", "level": "veteran", "way": "merchant", "face": 13 + 11, "decks": ["legends", "galactic"], "most": 0,
		"about": "Knows what every ship on the table is worth, and what you will pay to keep it.",
		"hello": "Shall we open the bidding?", "ahead": "Going once.", "behind": "A strong bid. I respect it.", "sink": "Sold.",
		"big": "I'll take the whole lot.", "won": "Going, going, gone.", "lost": "To the captain opposite. Congratulations.", "even": "No sale today."},
	"vesper": {"folk": "officer", "name": "Vesper Dane", "job": "Champion of the lanes", "level": "master", "way": "legend", "face": 3 * 13 + 11, "decks": ["admiralty", "legends"], "most": 0,
		"about": "Never looks at the table. Looks at you, and plays what you were afraid of.",
		"hello": "I watched all your matches. All of them.", "ahead": "You did this in the first round, too.", "behind": "That one was new.", "sink": "You liked that ship.",
		"big": "I've been wanting to show you these.", "won": "Come back. I mean it.", "lost": "There it is. Take good care of it.", "even": "Again. Right now."},
}
const TEACHER := {"name": "Pip Arlo", "job": "Dock hand", "level": "casual", "way": "even", "face": 9}

## Who sits at a great station's table, by the system's key: always the same one.
const AT := {"crossroads": "mother", "kepler": "pip", "ember": "halloran", "glacier": "halloran", "clan_hold": "sable",
	"vharr_hive": "", "silith": "", "keth": "", "broodfall": "", "vharr_gate": ""}     # nobody plays among the Vharr

static func host(key: String) -> String:
	if AT.has(key):
		return AT[key]
	return ["oda", "sable", "tamsin", "scan", "pip"][absi(hash(key)) % 5]

static func who(id: String) -> Dictionary:
	return LIST.get(id, CUP.get(id, LIST.pip))
