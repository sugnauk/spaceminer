extends RefCounted
## The shops only one great station has: two or three a station, kept by the
## people who live there, among the chains every station has (shop_items.gd
## ZONES). They sell what that trade always sells; the name, the sign
## (shop_signs.py LOCAL), the floor (shop_depth.gd) and the stalls on the deck
## (local_stalls.py vx_ls_<key>) are their own. Aboard fleets, in criminal bases
## and on the Swarm's stations the shops have other names of their own
## (mother_deck.gd, lair_deck.gd, hive_look.gd), and cities keep the chains.
##
## Add one: a row here and one in shop_signs.py LOCAL (test group "station" looks).

const STALL := "vx_ls_"
## System key -> shop zone -> [name, line].
const SHOPS := {
	"kepler": {"cafe": ["FIRST SHIFT", "Coffee before the whistle"], "bar": ["THE OLD DOCK", "Bar · the pilots' table is taken"], "pharmacy": ["DOCK DOCTOR", "Medpens, no queue"]},
	"ember": {"grill": ["OVER THE CUT", "Skewers off the coals"], "bar": ["THE WARM SEAM", "Bar · stout for sore backs"], "rations": ["MINERS' STORES", "Grenades and shield cells"]},
	"glacier": {"cafe": ["THE THAW", "Hot cups, heated seats"], "noodles": ["SHELF SOUP", "Noodles in deep bowls"], "threads": ["WOOL & WADDING", "Warm clothes · wardrobe mirror"]},
	"aurora": {"cafe": ["LIGHTFALL TEA ROOMS", "Tea, coffee and cake by the window"], "bar": ["THE LONG DUSK", "Bar · it is always evening"], "threads": ["SILK & SLIPPERS", "Clothes · wardrobe mirror"]},
	"concord_prime": {"cafe": ["SPIRES TEA HOUSE", "Tea and coffee by the pot"], "grill": ["THE SENATE GRILL", "Fish, cutlets and skewers"], "bar": ["SEVEN STARS", "Bar · open until the vote"]},
	"highbank": {"cafe": ["THE COUNTING HOUSE", "Coffee, to the gram"], "bar": ["THE GOLD RESERVE", "Bar · the good bottles"], "barber": ["CLOSE MARGINS", "Barber · hair styles"]},
	"free_port": {"noodles": ["BROKERS' BOWLS", "Noodles and dumplings"], "bar": ["LUCKY BROKER", "Bar · stout, rum and bad odds"], "threads": ["THE SILK EXCHANGE", "Clothes · wardrobe mirror"]},
	"crossroads": {"noodles": ["FOUR LANES NOODLES", "Fast bowls, four ways"], "bar": ["THE HALFWAY", "Bar · stout and gossip"], "cafe": ["LAYOVER COFFEE", "Coffee to take aboard"]},
	"clan_hold": {"bar": ["THE WAR CUP", "Bar · stout by the horn"], "grill": ["BANNER ROAST", "Whole roasts and skewers"], "barber": ["BRAIDS & BLADES", "Barber · braids and beards"]},
	"anvil": {"noodles": ["SMELTERS' CANTEEN", "Stew, noodles, seconds"], "bar": ["THE QUENCH", "Bar · cold stout, hot shots"], "pharmacy": ["BURNS & BREAKS", "Medpens for both"]},
	"cinder": {"grill": ["FIELD KITCHEN", "Sausage and skewers"], "bar": ["THE FIRE DEVIL", "Bar · stout to put it out"], "rations": ["THE ASH LOCKER", "Grenades and shield cells"]},
	"ironwake": {"bar": ["THE GRINDSTONE", "Bar · stout and banner ale"], "cafe": ["LOOSE PLATES", "Coffee and slab bread"], "pharmacy": ["KNOCKS & SCRAPES", "Medpens, while you wait"]},
	"foundry": {"cafe": ["WELDERS' REST", "Boiler tea and coffee"], "grill": ["HULL AND SPIT", "Cooked on deck plate"], "bar": ["THE SPARE RIVET", "Bar · stout and coolant shots"]},
	"haven": {"cafe": ["THE PITHEAD", "Coffee and fresh buns"], "grill": ["BOTH ENDS", "Skewers, burgers, ribs"], "bar": ["THE DEEP END", "Bar · stout at the bottom"]},
	"narrows": {"cafe": ["SMALL CHANGE", "Coffee for a coin"], "bar": ["THE TOLLKEEPER", "Bar · toll not included"], "noodles": ["QUEUE NOODLES", "Eat while you wait"]},
	"abandoned_works": {"cafe": ["STAFF CANTEEN", "Staff prices, no staff"], "bar": ["SEVERANCE", "Bar · paid in full"], "pharmacy": ["FIRST AID ROOM", "Medpens, still in date"]},
	"eidolon": {"cafe": ["SECOND HELPING", "Coffee, and then coffee"], "noodles": ["LOOP NOODLES", "Noodles without end"], "bar": ["YESTERDAY'S", "Bar · same as tomorrow"]},
	"pale_reach": {"cafe": ["UNDER THE ARCH", "Coffee and starlight"], "bar": ["THE PALE GLASS", "Bar · stout and clear shots"], "noodles": ["DIGGERS' POT", "One pot, all day"]},
	"farwatch": {"cafe": ["NIGHT WATCH", "Coffee round the clock"], "noodles": ["LONG NIGHT NOODLES", "Hot bowls, low light"], "bar": ["STATIC", "Bar · stout and strange radio"]},
	"outlaw_port": {"bar": ["THE LOW LANTERN", "Bar · no names"], "noodles": ["STRING LIGHT NOODLES", "Noodles under the cables"], "pharmacy": ["NO FORMS CLINIC", "Medpens, no forms"]},
}
## What a local shop stands on (shop_depth.py LOCAL), by the hall's kit.
const FLOOR := {"white": "terrazzo", "clan": "brick", "gilt": "mosaic"}
const FLOOR_ELSE := "decking"

## The local shop in this zone of the station at system key, or [].
static func at(key: String, zone: String) -> Array:
	return SHOPS.get(key, {}).get(zone, [])

static func floor_of(kit: String) -> String:
	return str(FLOOR.get(kit, FLOOR_ELSE))

## The stall that stands on this station's decks.
static func stall(key: String) -> String:
	return STALL + key if SHOPS.has(key) else "vx_city_stall"
