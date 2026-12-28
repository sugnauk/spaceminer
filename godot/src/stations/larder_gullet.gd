extends "res://src/stations/larder_site.gd"
## The gullet under the Larder: the second leg of the way out (larder.gd). What
## they grew from your blood comes down after you HEAD_START seconds behind,
## faster than you walk. Muscle doors across the way open on the heartbeat
## (BEAT_FAST, for OPEN_T): be through one when it shuts and it has to wait on
## the other side. Bile pools slow you and burn; it wades them as well as you.
## At the far end the shell is split open (larder_split.gd).
## Scene mode "larder_gullet".

const K := {"w": 122, "h": 44, "rooms": [["The gullet", Vector2(8, 10), Vector2(5.2, 4.8)], ["The crop", Vector2(37, 13), Vector2(8.6, 6.2)], ["The bend", Vector2(62, 31), Vector2(6.0, 5.0)], ["The crop", Vector2(85, 16), Vector2(8.4, 6.4)], ["The split", Vector2(112, 28), Vector2(6.4, 5.4)]],
	"links": [[0, 1, [Vector2(15, 17), Vector2(25, 16)], true], [1, 2, [Vector2(47, 17), Vector2(52, 28)], true], [2, 3, [Vector2(70, 32), Vector2(75, 24)], true], [3, 4, [Vector2(96, 17), Vector2(104, 22)], true]]}
const HEAD_START := 2.6
const OUT := Vector2(115.4, 28.6)
const PUDDLES := [[34.4, 13.0, 3], [39.8, 15.4, 2], [82.4, 13.4, 2], [87.6, 17.6, 3], [81.4, 19.4, 2]]
const RIBS := [[16.4, 16.2], [24.0, 17.0], [45.4, 19.4], [53.0, 25.4], [70.6, 31.0], [75.4, 26.0], [97.0, 18.2], [103.4, 22.8], [31.6, 15.4], [90.4, 13.6]]
const WADE := 0.6
const BURN := 7.0                # a second

var bile: Array = []             # [p, half size]
var burn_t := 0.0

func plan_map() -> Dictionary:
	return K

func furnish():
	for q in [[0, [["stalk", 1]]], [1, [["bones", 1], ["stalk_amber", 1]]], [2, [["stalk", 2], ["heap", 1]]], [3, [["bones", 2], ["stalk_amber", 1]]], [4, [["stalk_v2", 1], ["polyp", 1]]]]:
		deco(q[0], q[1])
	for q in RIBS:                             # what it ate before you: vault it
		thing("vx_vn_bones", q[0], q[1])
	for q in PUDDLES:
		var c := Vector2(q[0], q[1]) * T
		for k in range(int(q[2]) * 2 + 1):
			var o := Vector2.from_angle(k * 2.4) * T * (0.0 if k == 0 else 0.8 + 0.12 * k) * Vector2(1.3, 0.8)
			statics.append(["vx_vl_drip", c + o, 0.0, RUST_SLOT, 0.3 + 0.02 * k, -9500.0 + k])
		bile.append([c, Vector2(2.5 + 0.25 * q[2], 1.5 + 0.15 * q[2]) * T])
		glow(q[0], q[1], 4.4, BILE, 0.4)
	glow(OUT.x, OUT.y, 4.0, Color(0.5, 0.7, 1.0), 1.2)
	player.p = Vector2(7.0, 10.0) * T
	player.face = 0.4

func beat_t() -> float:
	return BEAT_FAST

func in_bile(p: Vector2) -> bool:
	return bile.any(func(b): return ((p - (b[0] as Vector2)) / (b[1] as Vector2)).length() < 1.0)

func pace_mult() -> float:
	return super() * (WADE if in_bile(player.p) else 1.0)

func step_double(dt: float):
	super(dt * (WADE if not dbl.is_empty() and in_bile(dbl.p) else 1.0))

func step_site(dt: float):
	super(dt)
	if leaving or dead:
		return
	if dbl.is_empty() and t > HEAD_START:
		set_double(Vector2(5.6, 9.0) * T)
		g.notify("It is coming down after you", Color("#ff6b4a"))
	burn_t = burn_t + dt if in_bile(player.p) else 0.0
	if burn_t > 0.5:
		burn_t = 0.0
		hurt_player(BURN * 0.5, player.p + Vector2(0, 8), true)
	if (player.p as Vector2).distance_to(OUT * T) < 36.0:
		leaving = true
		g.audio.play("break", Vector2.ZERO)
		g.scenes.switch(law().SPLIT_MODE, {"label": "OUTSIDE", "sub": "The Larder"})

func how_down() -> String:
	return "it dragged you back up"

func can_use(_u: Dictionary) -> bool:
	return false

func step_text() -> Array:
	return ["Out through the split", OUT * T]

func objective_text() -> String:
	return "Run: the split in the shell, %d m" % metres(OUT * T)

func hint() -> String:
	if in_bile(player.p):
		return "The bile slows you: go round it"
	if not dbl.is_empty() and dbl.get("beats", false):
		return "It has to wait for the next beat. Go"
	return "The doors open on the heartbeat. Get through and let them shut behind you"

func draw_fx():
	super()
	for b in bile:
		if visible_at(b[0], 80.0):
			for i in range(4):
				var u := fposmod(t * 0.7 + i * 0.27 + b[0].x, 1.0)
				var q: Vector2 = (b[0] as Vector2) + Vector2(sin(i * 2.7 + b[0].y), cos(i * 1.9)) * (b[1] as Vector2) * 0.6
				fx_node.draw_circle(up_at(q, 2.0 + 10.0 * u), 1.2 + 1.6 * u, Color(1.0, 0.8, 0.35, 0.5 * (1.0 - u)))
