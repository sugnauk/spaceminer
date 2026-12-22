extends RefCounted
## Ground kit: the Burro mech, an open work frame some of your ships carry
## down to a planet, and the handheld mining tool you drill ore with on foot.
## Reached as g.sites.kit. (The Burro used to be a six-wheel rover: the
## save still calls it "rover", so whoever owned that has the mech.)
##
## Mech: bought at a Drone Fleets counter. The ships in BAYS carry it: miners,
## a salvager, haulers and the dropship. An L hull with it aboard can also set
## down on the rough ground of wild sites (camps, crashes, ore fields, caves,
## bunkers), which otherwise only take S and M hulls (src/planets/landing.gd
## size_lock). On the surface it waits by your ramp (src/planets/mech.gd):
## drill ore into its bin, pull parts off a wreck with its clamp, and unload
## the bin at your ship. It does not fight. If it is wrecked you bail out; the
## crew winch it back aboard and patch it up for a fee when you take off.
##
## Hand tools: everyone starts with the hand drill. Rustbanner Works sells
## better ones: each drills faster and reaches further.
##
## State lives in the "surface" store (src/planets/sites.gd):
##   rover: {owned, hp (0..1), wrecked, hopper: {res index (String): units}}
##   tool: index into TOOLS

const TOOLS := [
	{"key": "hand", "name": "Hand drill", "rate": 1.0, "reach": 40.0, "price": 0.0,
		"desc": "The drill every prospector starts with."},
	{"key": "pulse", "name": "Pulse cutter", "rate": 1.6, "reach": 70.0, "price": 4500.0,
		"desc": "A handheld mining beam: drills 60% faster and reaches twice as far."},
	{"key": "arc", "name": "Arc multitool", "rate": 2.4, "reach": 110.0, "price": 16000.0,
		"desc": "Rustbanner's best handheld beam: drills 140% faster from well back."},
]
const MECH_PRICE := 24000.0
const MECH_REPAIR := 1500.0      # CR (times payscale.cost_mult) to patch up a wrecked mech
const MECH_HP := 420.0
const BAYS := ["dreadminer", "forge", "scrapjaw", "packhorse", "lodestar", "harrow"]      # hulls with a mech bay
const HOPPER_PACKS := 4          # the ore bin holds this many backpacks of ore
const CLAMP_RATE := 2.5          # the clamp frees a part this many times as fast as you do by hand
const ARM_RATE := 5.0            # the drill arm drills this many times the hand drill's base rate
const ARM_REACH := 70.0

var g

func _init(game):
	g = game

func st() -> Dictionary:
	var s: Dictionary = g.sites.st()
	if not s.get("rover") is Dictionary:
		s.rover = {"owned": false, "hp": 1.0, "wrecked": false, "hopper": {}}
	if not s.has("tool"):
		s.tool = 0
	return s

func rv() -> Dictionary:
	return st().rover

# ------------------------------------------------------------------ tools

func tool() -> Dictionary:
	return TOOLS[clampi(int(st().tool), 0, TOOLS.size() - 1)]

func tool_rate() -> float:
	return float(tool().rate)

func tool_reach() -> float:
	return float(tool().reach)

## The next tool up from the one you carry ("" when you have the best).
func next_tool() -> String:
	var i := int(st().tool) + 1
	return str(TOOLS[i].key) if i < TOOLS.size() else ""

func tool_index(key: String) -> int:
	for i in range(TOOLS.size()):
		if str(TOOLS[i].key) == key:
			return i
	return -1

# ------------------------------------------------------------------- mech

func has_mech() -> bool:
	return bool(rv().owned)

## True when the hull you fly has a bay for the mech.
func carries(hid := -1) -> bool:
	if hid < 0:
		hid = int(g.S.hull_id)
	return str(g.db.hull(hid).get("key", "")) in BAYS

## The ships it fits, by name, for the shop and the landing page.
func bay_names() -> String:
	var out: Array = []
	for k in BAYS:
		for h in g.db.data.HULLS:
			if str(h.key) == k:
				out.append(str(h.name))
	return ", ".join(out.slice(0, -1)) + " and " + str(out[-1])

## The mech comes down with you: you own one and your ship has a bay for it.
func deploys(hid := -1) -> bool:
	return has_mech() and carries(hid)

func repair_fee() -> float:
	return float(roundi(MECH_REPAIR * g.pay.cost_mult() / 10.0) * 10)

## Ore bin capacity in units for resource res (HOPPER_PACKS backpacks).
func hopper_cap(res: int) -> int:
	return g.sites.pack_cap(res) * HOPPER_PACKS

func hopper_units() -> int:
	var n := 0
	for k in rv().hopper:
		n += int(rv().hopper[k])
	return n

func hopper_room(res: int) -> int:
	return maxi(0, hopper_cap(res) - hopper_units())

func hopper_add(res: int, n: int) -> int:
	var k := mini(n, hopper_room(res))
	if k <= 0:
		return 0
	var h: Dictionary = rv().hopper
	h[str(res)] = int(h.get(str(res), 0)) + k
	g.sites.st().mined = int(g.sites.st().mined) + k
	return k

func hopper_text() -> String:
	var parts: Array = []
	for k in rv().hopper:
		parts.append("%d %s" % [int(rv().hopper[k]), str(g.db.res(int(k)).name)])
	return ", ".join(parts)

## Empty the ore bin into the ship's hold as far as there's room.
func unload() -> int:
	var moved := 0
	var h: Dictionary = rv().hopper
	for k in h.keys():
		var n: int = mini(int(h[k]), g.sites.hold_room())
		if n <= 0:
			continue
		g.S.cargo[int(k)] = int(g.S.cargo[int(k)]) + n
		h[k] = int(h[k]) - n
		moved += n
		if int(h[k]) <= 0:
			h.erase(k)
	g.sites.st().stowed = int(g.sites.st().stowed) + moved
	return moved

## Taking off: the mech walks (or is winched) back aboard. Unload what
## fits, and patch up a wreck if you can pay. Returns a note for the log.
func recover() -> String:
	var note := ""
	var n := unload()
	if n > 0:
		note = "Mech unloaded %d units of ore" % n
	var r := rv()
	if bool(r.wrecked):
		var fee := repair_fee()
		if float(g.S.credits) >= fee:
			g.S.credits = float(g.S.credits) - fee
			r.wrecked = false
			r.hp = 1.0
			note = ("%s · " % note if note != "" else "") + "Mech patched up (%s CR)" % g.fmt(fee)
	return note

# ------------------------------------------------------------------ shop

## Shop counter entry for a kit item (shop_items.gd kind "groundkit").
func shop_info(key: String) -> Dictionary:
	var d := {"name": "", "desc": "", "price": 0.0, "lock": "", "owned": false, "model": "vx_sh_part_cutter", "scale": -12.0, "verb": "Buy"}
	if key == "mech":
		d.name = "Burro mech"
		d.desc = "Rustbanner's open work frame: a drill arm for ore, a clamp for wrecks and a big ore bin. Rides in the bay of a %s." % bay_names().replace(" and ", " or ")
		d.price = MECH_PRICE
		d.model = "vx_veh_mech"
		d.scale = 1.0
		if has_mech():
			d.owned = true
			if bool(rv().wrecked):
				d.name = "Burro mech repair"
				d.desc = "Patch up your wrecked mech so it comes down with you again."
				d.price = repair_fee()
				d.owned = false
				d.verb = "Repair"
			else:
				d.lock = "Owned"
				d.price = 0.0
		elif not carries():
			d.desc += " The ship you fly now has no bay for it."
		return d
	var i := tool_index(key)
	if i < 0:
		return d
	var tl: Dictionary = TOOLS[i]
	d.name = str(tl.name)
	d.desc = "Handheld mining tool. %s" % str(tl.desc)
	d.price = float(tl.price)
	if int(st().tool) >= i:
		d.owned = true
		d.lock = "Carried" if int(st().tool) == i else "You carry a better one"
		d.price = 0.0
	return d

func buy(key: String) -> bool:
	var d := shop_info(key)
	if str(d.lock) != "" or (bool(d.owned) and str(d.verb) != "Repair"):
		return false
	var price := float(d.price)
	if float(g.S.credits) < price:
		g.notify("You need %s CR" % g.fmt(price), Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - price
	if key == "mech":
		if bool(rv().wrecked):
			rv().wrecked = false
			rv().hp = 1.0
			g.notify("Mech patched up", Color("#8fe07a"))
		else:
			rv().owned = true
			rv().hp = 1.0
			g.notify("Burro mech bought: it comes down with you when you land" if carries() else "Burro mech bought: fly a ship with a mech bay to take it down", Color("#8fe07a"))
		return true
	st().tool = tool_index(key)
	g.notify("%s: now your mining tool" % str(TOOLS[int(st().tool)].name), Color("#8fe07a"))
	return true
