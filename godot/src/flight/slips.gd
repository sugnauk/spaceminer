extends RefCounted
## What you did wrong on the way to losing a ship (g.damage.spread.slips): kept
## as you fly, wiped once she is mended, and read out on the loss screen
## (ui/loss_screen.gd). A ship is never lost for no reason, and this is where
## the reason is written down.
##
## State: `log` in the damage store, kept with its ship: slip -> {n, v, t}. n
## how many times or seconds, v a figure for the text, t the play time it began.

## slip: [icon, how much of it counts, weight (the heaviest are shown), text, what
## to do instead]. {n} is a count, {t} a time, {v} the figure.
const SLIPS := {
	"reactor": ["alert", 6.0, 9.0, "A fire burnt at the reactor for {t}", "A fire at the reactor gives you half a minute. Vent the ship or shut the reactor down."],
	"noshut": ["alert", 6.0, 8.0, "You never shut the reactor down in {t} of countdown", "When the reactor goes critical, get clear of the guns and shut it down."],
	"fire": ["alert", 12.0, 7.0, "You flew on with a fire aboard for {t}", "Put a fire out while it is in one room: vent the ship, or go aft with the extinguisher."],
	"crash": ["ship", 0.05, 6.5, "You hit something at speed: {v}% of the hull", "Let go of the boost near rocks and stations."],
	"blowout": ["alert", 1.0, 6.2, "You let {n} hot rocks blow up beside you", "Let go of the trigger when a rock turns red, and it cools down."],
	"strike": ["alert", 2.0, 5.8, "{n} bolts from a storm rock came down your beam", "Let go of the trigger when a storm rock flares, and go on once it has struck."],
	"cargo": ["alert", 1.0, 5.9, "You let {n} dangerous loads go off aboard", "Watch the card on the left: fly the way the load needs, or leave it at the station."],
	"burst": ["alert", 1.0, 6.1, "You were beside {n} molten rocks when they burst", "A molten rock bursts a few seconds after it breaks. Get outside the ring, then come back for the ore."],
	"low": ["alert", 6.0, 6.0, "You kept fighting for {t} with the hull under 30%", "Under a third of the hull, run. She patches herself up once nobody is shooting."],
	"vents": ["gear", 1.0, 5.5, "You never used the {n} vent charges you had left", "Venting puts out every fire at once. The charges are filled again when you dock."],
	"shield": ["shield", 4.0, 5.0, "You took {n} hits through a shield that was already down", "When a shield face is down, turn the other one to them."],
	"missile": ["alert", 2.0, 4.5, "{n} missiles hit you with flares still in the rack", "Drop flares when a missile is inbound."],
	"dock": ["ship", 0.15, 4.0, "You left the dock with {v}% of the hull missing", "Have her mended before you undock."],
	"holes": ["ship", 60.0, 3.5, "You flew on for {t} with holes in the hull", "Weld the holes between fights: get up from the seat once it is quiet."],
}
const SHOWN := 4
const LOW := 0.3
const STALE := 600.0            # a slip from a fight this long ago didn't cost you this one

var g
var sp                           # flight/spread.gd
var was_docked := false
var counted := 0.0               # seconds of this countdown
var tried := false               # to shut it down

func _init(spread):
	sp = spread
	g = spread.g

func book() -> Dictionary:
	var d: Dictionary = sp.st()
	if not d.get("log") is Dictionary:
		d.log = {}
	return d.log

## More of a slip: n seconds or times, v its figure (the worst one counts).
func add(k: String, n: float, v := 0.0):
	var b := book()
	if not b.has(k):
		b[k] = {"n": 0.0, "v": 0.0, "t": float(g.S.play_time), "l": 0.0}
	b[k].n = float(b[k].n) + n
	b[k].l = float(g.S.play_time)
	b[k].v = maxf(float(b[k].v), v)

func step(dt: float):
	var dm = sp.dm
	var hp: float = dm.hull_frac()
	if hp > 0.95 and dm.open_wounds().is_empty() and not sp.trouble():
		if not book().is_empty():
			book().clear()
		return
	var burning: Array = dm.fires()
	if not burning.is_empty() and sp.vent_t <= 0.0:
		add("fire", dt)
		if sp.eta() <= 0.0:
			add("reactor", dt)
	if hp < LOW and g.pilot.engaged() and not sp.dark():
		add("low", dt)
	elif dm.open_wounds().size() >= 2 and not g.pilot.engaged():
		add("holes", dt)

func critical():
	counted = 0.0
	tried = false

func counting(dt: float):
	counted += dt

func did(what: String):
	if what == "shut":
		tried = true

## A hit reached the hull: past a face that was already down?
func struck(down: bool, share: float):
	if down and share > 0.004:
		add("shield", 1.0)

func crashed(share: float):
	add("crash", share, share * 100.0)

func missile():
	if int(g.pilot.st().flares) > 0:
		add("missile", 1.0)

## Out of the dock with work undone (exchange_dock.gd launch).
func undocked():
	var gone: float = maxf(sp.dm.scar(), 1.0 - sp.dm.hull_frac())
	if gone > 0.0:
		add("dock", gone, gone * 100.0)

static func clock(s: float) -> String:
	return "%d s" % roundi(s) if s < 60.0 else "%d:%02d" % [int(s) / 60, int(s) % 60]

## What went wrong, in the order it happened: [{icon, text, ago}], and the
## advice for the worst of it. Read before the ship is cleared away.
func story(ejected := false) -> Dictionary:
	var b := book().duplicate(true)
	var now := float(g.S.play_time)
	if not tried and not ejected and counted > 0.0:
		b["noshut"] = {"n": counted, "v": 0.0, "t": now - counted}
	if b.has("fire") and float(b.fire.n) >= float(SLIPS.fire[1]) and sp.vents() > 0:
		b["vents"] = {"n": float(sp.vents()), "v": 0.0, "t": now}
	var ks: Array = b.keys().filter(func(k): return SLIPS.has(k) and float(b[k].n) >= float(SLIPS[k][1]) and (k == "dock" or now - float(b[k].get("l", now)) < STALE))
	if ks.has("reactor"):
		ks.erase("fire")                    # the same fire
	ks.sort_custom(func(x, y): return float(SLIPS[x][2]) > float(SLIPS[y][2]))
	ks = ks.slice(0, SHOWN)
	var tip := str(SLIPS[ks[0]][4]) if not ks.is_empty() else "She took more fire than she could hold. Break off sooner, or bring more shield."
	ks.sort_custom(func(x, y): return float(b[x].t) < float(b[y].t))
	var out: Array = []
	for k in ks:
		var e: Dictionary = b[k]
		var n := roundi(float(e.n))
		out.append({"k": k, "icon": SLIPS[k][0], "ago": maxf(0.0, now - float(e.t)),
			"text": str(SLIPS[k][3]).format({"n": n, "t": clock(float(e.n)), "v": roundi(float(e.v))})})
	return {"slips": out, "tip": tip}
