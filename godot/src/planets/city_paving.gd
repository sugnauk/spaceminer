extends RefCounted
## What the ground of each capital city is paved with: a kind of
## shaders/paving.gdshaderinc. It covers the open deck, the raised terraces and
## the plazas; landing pads, taxiways, stairs and the market's six levels keep
## their own floors. A city that isn't named here has the plain metal deck.

enum {DECK, FANS, BASALT, FACETS, FLAGS}

const OF_CITY := {
	"city_terra": FANS,             # Meridian
	"city_smeltmoor": BASALT,       # Smeltgate
	"city_lumen": FACETS,           # Prism Reach
	"city_boreal": FLAGS,           # Hearthmoor
}

static func of(site: Dictionary) -> int:
	return int(OF_CITY.get(str(site.get("key", "")), DECK))
