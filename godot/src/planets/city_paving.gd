extends RefCounted
## What the ground of each capital city is paved with: a kind of
## shaders/paving.gdshaderinc. It covers the open deck, the raised terraces and
## the plazas; landing pads, taxiways, stairs and the market's six levels keep
## their own floors. A city that isn't named here has the plain metal deck.

enum {DECK, FANS, BASALT, FACETS, FLAGS, IRON, CLOISTER, STAR, WAVES, WEAVE, CHEVRON, SETTS, CORES, STRAKES,
	RESIN, SCALES, CIRCUIT, COMB, GATE, BOARDS, CHIPS, SCRAP, BLOCKS, LINO, RINGS, HEATED}

const OF_CITY := {
	"city_terra": FANS,                # Meridian
	"city_smeltmoor": BASALT,          # Smeltgate
	"city_lumen": FACETS,              # Prism Reach
	"city_boreal": FLAGS,              # Hearthmoor
	"city_forgeheart": IRON,           # Anvilgate
	"city_terminus": CLOISTER,         # Last Light
	"city_prime": STAR,                # Concordia
	"city_mercato": WAVES,             # Port Mercato
	"city_sovereign": WEAVE,           # Bankside
	"city_warhall": CHEVRON,           # Bannerhold
	"city_slagfall": SETTS,            # Ashport
	"city_grindstone": CORES,          # Grindhollow
	"city_keelhaven": STRAKES,         # Keelyard
	"city_crownmother": RESIN,         # Thousandvoice
	"city_resinhold": SCALES,          # Kethmaw
	"city_glasswake": CIRCUIT,         # Prismhollow
	"city_nestmoon": COMB,             # Warmcomb
	"city_maw": GATE,                  # Gatecomb
	"city_steadfast": BOARDS,          # Shaftside
	"city_waymark": CHIPS,             # Lanesend
	"city_gibbet": SCRAP,              # Lowtown
	"city_tollgate": BLOCKS,           # Tollmarket
	"city_lastshift": LINO,            # Lights-On
	"city_hollowlight": RINGS,         # Archfoot
	"city_vigil": HEATED,              # Earshot
}

static func of(site: Dictionary) -> int:
	return int(OF_CITY.get(str(site.get("key", "")), DECK))
