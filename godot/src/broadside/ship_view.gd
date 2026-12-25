extends Button
## One ship card on the table (table.gd): its picture, what it can do, and the
## place for the cards played on it. The picture is the ship's own model.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Card := preload("res://src/broadside/card.gd")

const TINTS := {"S": Color("#7fd9e6"), "M": Color("#7fe3b4"), "L": Color("#e8b25a"), "XL": Color("#ee7654"), "X": Color("#c79bff")}
const HEAD := 14.0
const GIANTS := ["titan.concord", "titan.rust", "titan.vharr", "mother.concord", "mother.rust", "mother.vharr", "fermata"]     # many models each: drawn by tools/broadside_giants.gd
const GIANT_CELL := Vector2i(300, 180)
static var _giants := {}

var g
var s: Rules.Ship
var d := {}                      # its card (ships.gd)
var foe := false
var lane := 0
var pic: Texture2D
var mood := ""                   # "can": takes what you hold, "no": does not
var hot := false                 # the pointer is over it, with cards
var to := Vector2.ZERO
var hit := 0.0                   # shaken by fire, 1 to 0
var flash := 0.0
var dead := false
var glow := 0.0
var k := 1.0                     # how much larger the table is drawn (board.gd)
var at_ := Vector2.ZERO

func _init(game, ship: Rules.Ship, theirs: bool, at: int):
	g = game
	foe = theirs
	lane = at
	d = Ships.card(ship.id)
	s = ship
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	pic = picture(g, d, Vector2i(150, 90), PI - 0.42 if foe else -0.42)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	clip_contents = false

## A ship's picture; null where there is no voxel art (tests).
static func picture(g, d: Dictionary, px: Vector2i, angle := -0.42) -> Texture2D:
	var i := GIANTS.find(str(d.id))
	if i >= 0:
		if not _giants.has(i):
			var a := AtlasTexture.new()
			a.atlas = load("res://assets/ui/broadside_giants.png")
			a.region = Rect2(Vector2(i * GIANT_CELL.x, 0), GIANT_CELL)
			_giants[i] = a
		return _giants[i]
	return g.vworld.thumb(str(d.model), px, angle, Color(0, 0, 0, 1), 0.5, 0.66) if g.vworld != null else null

func glide(dt: float):
	if position != to:
		position = to if position.distance_to(to) < 0.5 else position.lerp(to, 1.0 - exp(-dt * 9.0))
	if hit > 0.0 or flash > 0.0:
		hit = maxf(0.0, hit - dt * 2.2)
		flash = maxf(0.0, flash - dt * 3.5)
		queue_redraw()

func set_mood(m: String):
	if m != mood:
		mood = m
		queue_redraw()

## Where the cards on it lie, from its own corner: the first, and the step.
func row(n: int) -> Array:
	var w := Card.W * 0.5
	var room := size.x - 8.0 - w
	return [Vector2(4.0, size.y - (Card.H + Card.SIDE) * 0.5 - 3.0), minf(17.0, room / maxf(n - 1, 1))]

static func _short(f: Font, t: String, w: float) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x <= w:
		return t
	while t.length() > 2 and f.get_string_size(t + ".", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > w:
		t = t.left(-1)
	return t.strip_edges() + "."

func _draw():
	var off := Vector2(sin(hit * 40.0) * 3.0, cos(hit * 33.0) * 2.0) * hit if hit > 0.0 else Vector2.ZERO
	at_ = off
	draw_set_transform(off)
	var r := Rect2(Vector2.ZERO, size)
	var tint: Color = TINTS.get(d.cls, TINTS.M)
	var edge := tint.darkened(0.45)
	var body := Color("#1b2430")
	if mood == "can":
		edge = Color("#ffe14d") if hot else Color("#7fe3b4")
		body = Color("#22372f") if not hot else Color("#3a3a24")
	elif mood == "no":
		body = Color("#151a22")
		edge = Color("#3a3f4a")
	draw_rect(Rect2(Vector2(2, 4), size), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(0, 3, size.x, size.y), Color("#0a0e14"))        # its thickness
	draw_rect(r, body)
	draw_rect(Rect2(1, 1, size.x - 2, HEAD), Color(tint, 0.22 if mood != "no" else 0.08))
	draw_rect(Rect2(1, 1, size.x - 2, 1), Color(1, 1, 1, 0.18))
	# the deck it stands on
	var art := Rect2(2, HEAD + 1, size.x - 4, size.y - HEAD - 3)
	for y in range(int(art.position.y) + 6, int(art.end.y), 8):
		draw_rect(Rect2(art.position.x, y, art.size.x, 1), Color(1, 1, 1, 0.022))
	if glow > 0.0:
		draw_rect(art, Color(tint, 0.25 * glow))
	var dim := Color(1, 1, 1, 0.42) if mood == "no" else (Color(0.5, 0.36, 0.34) if dead else Color.WHITE)
	if pic != null:
		var wide := size.x > 126.0       # room for the ship beside its cards
		var pw := minf(size.x * (0.86 if wide else 1.0), (size.y - HEAD) * 1.5)
		var ph := pw * 0.6
		draw_texture_rect(pic, Rect2(Vector2(size.x - pw if wide else (size.x - pw) * 0.5, HEAD + 1.0 + (maxf(0.0, size.y - HEAD - ph) * 0.3 if wide else 0.0)), Vector2(pw, ph)), false, dim)
	draw_rect(r, edge, false, 2.0 if mood == "can" else 1.0)
	var f: Font = g.ui.ui_bold
	var base := str(s.base)
	var bw := 8.0 + f.get_string_size(base, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	Card.ink(self, f, Vector2(5, 11), _short(f, str(d.name), size.x - bw - 10.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE if mood != "no" else Color("#7d8794"), k, at_)
	draw_rect(Rect2(size.x - bw - 1, 1, bw, HEAD), tint.darkened(0.55))
	Card.ink(self, f, Vector2(size.x - bw - 1, 11), base, HORIZONTAL_ALIGNMENT_CENTER, bw, 8, tint.lightened(0.4), k, at_)
	var amber := Color("#f0c060") if mood != "no" else Color("#7a6a48")
	var top := size.y - (Card.H + Card.SIDE) * 0.5 - 3.0
	if s.count == 0:
		_ability(f, amber, top - 2.0)
	else:
		var word: String = Ships.ABILITIES[s.ab].short
		Card.ink(self, f, Vector2(5, top - 4), word, HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 8, amber, k, at_, 4)
	# the suits it can't take now
	var x := size.x - 10.0
	for q in range(3, -1, -1):
		if s.lock >> q & 1 and not (s.ab == "free" and s.suit == q):
			var p := Vector2(x, HEAD + 10.0)
			draw_circle(p, 8.0, Color(0.06, 0.05, 0.08, 0.86))
			Card.sign_(self, q, p, 9)
			draw_line(p + Vector2(-5, 5), p + Vector2(5, -5), Color("#ff5468"), 1.5)
			draw_arc(p, 7.5, 0, TAU, 20, Color("#ff5468"), 1.0)
			x -= 17.0
	if flash > 0.0:
		draw_rect(r, Color(1.0, 0.85, 0.6, flash * 0.7))
	if has_focus():
		draw_rect(r.grow(2), Color.WHITE, false, 1.0)
	draw_set_transform(Vector2.ZERO)

func _ability(f: Font, col: Color, y: float):
	var h := size.y - y - 2.0
	draw_rect(Rect2(1, y, size.x - 2, h), Color(0.03, 0.05, 0.08, 0.72))
	Card.ink(self, f, Vector2(5, y + 10), str(Ships.ABILITIES[s.ab].short), HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 8, col, k, at_)
	Card.ink(self, f, Vector2(5, y + 20), str(d.text), HORIZONTAL_ALIGNMENT_LEFT, size.x - 9.0, 8, Color("#c4cfd8") if mood != "no" else Color("#66707c"), k, at_)
