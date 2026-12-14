extends RefCounted
## Plans (v0.66): research is gone; what it used to unlock is bought in
## shops. Reached as g.plans.
##
## A plan (content.json PLANS) is a one-time purchase: a schematic unlocks
## factory recipes or crafting gear, a retrofit is a lasting bonus, a charter
## licenses megastructure projects. Each is sold by one shop (zone) in some
## places (sold); a few are never sold and come only from the unique
## blueprints found in rare cores.
##
## Gear, vehicles and base kits are sold directly; their "sold" tag says
## where, and sold_lock() is the one check the shops, the remote windows
## and the purchase code all use:
##   ""        every station
##   "capital" capitals and your home system (the broad range)
##   culture   any station in that culture's space ("rust", "concord",
##             "traders", "vharr"): the specialist lines worth the trip
##
## Owned plans live in S.plans {key: true}. Saves from before v0.66 kept
## researched technology in S.research; migrate() turns it into plans and
## refunds the rest as credits.

var g
var by_key := {}

const WHERE := {"capital": "capitals", "rust": "Rustbanner space", "concord": "Concord space",
	"traders": "Free Port systems", "vharr": "Vharr space"}

func _init(game):
	g = game
	for p in g.db.data.get("PLANS", []):
		by_key[str(p.key)] = p

func def(key: String) -> Dictionary:
	return by_key.get(key, {})

func has(key: String) -> bool:
	return g.S.get("plans", {}).get(key, false)

func owned_count() -> int:
	return g.S.get("plans", {}).size()

## Plans a shop (zone) offers, unique ones excluded.
func for_zone(zone: String) -> Array:
	var out: Array = []
	for p in g.db.data.get("PLANS", []):
		if str(p.get("zone", "")) == zone and not p.has("unique"):
			out.append(str(p.key))
	return out

# ------------------------------------------------------------- where sold

## The culture of the system you are in ({} before the galaxy exists).
func _culture() -> Dictionary:
	var gx = g.get("galaxy")
	if gx == null or not gx.has_method("culture") or g.S.is_empty():
		return {}
	return gx.culture(g.db.system_of(int(g.S.current)))

func sold_here(tag: String) -> bool:
	if tag == "":
		return true
	var cu := _culture()
	if cu.is_empty():
		return true
	if tag == "capital":
		return bool(cu.get("capital", false))
	return str(cu.get("key", "")) == tag

## "" when it is sold where you are, otherwise where to find it.
func sold_lock(tag: String) -> String:
	if sold_here(tag):
		return ""
	return "Sold in " + where_text(tag)

func where_text(tag: String) -> String:
	return "every station" if tag == "" else str(WHERE.get(tag, tag))

# ------------------------------------------------------------- buying

func price(key: String) -> float:
	return float(def(key).get("price", 0.0))

func lock(key: String) -> String:
	var p := def(key)
	if p.is_empty():
		return "Unknown"
	if has(key):
		return "Owned"
	if p.has("unique"):
		return "Found only as a unique blueprint"
	var sl := sold_lock(str(p.get("sold", "")))
	if sl != "":
		return sl
	if float(g.S.credits) + 0.01 < price(key):
		return "Not enough credits"
	return ""

func buy(key: String) -> bool:
	if lock(key) != "":
		return false
	g.S.credits = float(g.S.credits) - price(key)
	grant(key, "bought")
	return true

func grant(key: String, how := "bought"):
	if has(key) or def(key).is_empty():
		return
	if not g.S.has("plans"):
		g.S.plans = {}
	g.S.plans[key] = true
	var p := def(key)
	if how != "migrated":
		g.notify(("Unique blueprint: " if how == "found" else "Bought: ") + str(p.name), Color("#a6c8ff"))
		g.audio.play("purchase", Vector2.ZERO)
	if g.ship != null:
		g.ship.compute()
	if g.industry != null:
		g.industry.refresh_needed()
	if owned_count() >= 12 and g.progress != null:
		g.progress.unlock_achievement("research20")

## A unique blueprint turned up: grant the plan it carries.
func found_unique(ukey: String):
	for p in g.db.data.get("PLANS", []):
		if str(p.get("unique", "")) == ukey:
			grant(str(p.key), "found")

func kind_name(key: String) -> String:
	return {"schematic": "Schematic", "retrofit": "Retrofit", "charter": "Charter"}.get(str(def(key).get("kind", "")), "Plan")

# ------------------------------------------------------------- old saves

## Turn a pre-v0.66 save's research into plans and credits: technologies
## that are now plans are granted; the research points spent on the rest
## (now plain shop stock), plus banked research and blueprint points, come
## back as credits. Unique blueprints already found grant their plans.
## Returns the credits refunded. Safe to call on any save.
func migrate(s: Dictionary) -> float:
	if not s.has("plans") or not s.plans is Dictionary:
		s.plans = {}
	var refund := 0.0
	var rf: Dictionary = g.db.data.get("REFUND", {})
	var rp_cr := float(rf.get("rp", 5))
	var old: Dictionary = rf.get("tech", {})
	if s.has("research") and s.research is Dictionary:
		for k in s.research:
			if not s.research[k]:
				continue
			if by_key.has(k) and not by_key[k].has("unique"):
				s.plans[k] = true
			elif not by_key.has(k):
				refund += float(old.get(k, 0)) * rp_cr
		s.erase("research")
	for ukey in s.get("uniques", {}):
		if s.uniques[ukey]:
			for p in g.db.data.get("PLANS", []):
				if str(p.get("unique", "")) == str(ukey):
					s.plans[str(p.key)] = true
	if s.has("rp"):
		refund += maxf(0.0, float(s.rp)) * rp_cr
		s.erase("rp")
	if s.has("blueprints"):
		refund += maxf(0.0, float(s.blueprints)) * float(rf.get("bp", 1500))
		s.erase("blueprints")
	refund = roundf(refund)
	if refund > 0.0:
		s.credits = float(s.get("credits", 0.0)) + refund
		s["plans_refund"] = float(s.get("plans_refund", 0.0)) + refund
	return refund
