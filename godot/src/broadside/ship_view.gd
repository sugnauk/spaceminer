extends Button
## One ship card on the table (table.gd): its picture, what it can do, and the
## place for the cards played on it. Yours look
## the way you chose in the album (edition.gd).

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Card := preload("res://src/broadside/card.gd")
const Look := preload("res://src/broadside/look.gd")
const Edition := preload("res://src/broadside/edition.gd")

const TINTS := {"S": Color("#7fd9e6"), "M": Color("#7fe3b4"), "L": Color("#e8b25a"), "XL": Color("#ee7654"), "X": Color("#c79bff")}
const HEAD := 17.0
var g
var s: Rules.Ship
var d := {}                      # its card (ships.gd)
var foe := false
var lane := 0
var ed := "standard"             # its edition
var t := 0.0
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
	if not foe and g.get("broadside") != null:
		ed = g.broadside.album.look(ship.id)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	clip_contents = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func glide(dt: float):
	if position != to:
		position = to if position.distance_to(to) < 0.5 else position.lerp(to, 1.0 - exp(-dt * 9.0))
	if ed in Edition.SHINY and mood != "no" and not dead:
		var was := int(t * 20.0)
		t += dt
		if int(t * 20.0) != was:
			queue_redraw()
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
	var room := size.x - 14.0 - w
	return [Vector2(7.0, size.y - (Card.H + Card.SIDE) * 0.5 - 5.0), minf(17.0, room / maxf(n - 1, 1))]

static func _short(f: Font, t: String, w: float, px: float) -> String:
	w *= 40.0 / px
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x <= w:
		return t
	while t.length() > 2 and f.get_string_size(t + ".", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x > w:
		t = t.left(-1)
	return t.strip_edges() + "."

func _draw():
	var off := Vector2(sin(hit * 40.0) * 3.0, cos(hit * 33.0) * 2.0) * hit if hit > 0.0 else Vector2.ZERO
	at_ = off
	draw_set_transform(off)
	var r := Rect2(Vector2.ZERO, size)
	var tint: Color = Look.CLASS.get(d.cls, Look.CLASS.M)
	var line := Look.col("outline")
	Look.plate(self, Rect2(1, 5, size.x, size.y), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 10)
	if mood == "can":
		Look.plate(self, r.grow(4 if hot else 3), Color("#ffe14d") if hot else Color.WHITE, line, 1, 12)
	Look.plate(self, r, tint, line, 2, 10)
	var art := Rect2(5, HEAD + 1, size.x - 10, size.y - HEAD - 6)
	draw_rect(art.grow(1), line)
	if ed == "standard":
		draw_rect(art, tint.lerp(Look.col("card"), 0.62))
		Look.rays(self, art, art.position + art.size * Vector2(0.62, 0.42), Color(1, 1, 1, 0.3), 11, 0.2)
	else:
		Edition.back(self, art, d, ed)
	if glow > 0.0:
		draw_rect(art, Color(1, 1, 1, 0.45 * glow))
	var wide := size.x > 126.0           # room for the ship beside its cards
	var pw := minf(size.x * (0.86 if wide else 1.0), (size.y - HEAD) * 1.5)
	var ph := pw * 0.6
	Edition.ship(self, g, Rect2(Vector2(size.x - pw - 3 if wide else (size.x - pw) * 0.5, HEAD + 1.0 + (maxf(0.0, size.y - HEAD - ph) * 0.3 if wide else 0.0)), Vector2(pw, ph)), d, ed, Color(0.5, 0.36, 0.34) if dead else Color.WHITE, foe)
	if not dead:
		Edition.over(self, g, art, d, ed, t)
	var top := size.y - (Card.H + Card.SIDE) * 0.5 - 4.0
	if s.count == 0:
		_ability(top - 4.0)
	else:
		Look.shout(self, Vector2(8, top - 4), str(Ships.ABILITIES[s.ab].short), HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 9, Color("#ffe9a8"), k, at_, 4)
	var base := str(s.base)
	var px := Look.fit(Look.BIG, str(d.name), size.x - 36.0, 10.5)
	Look.shout(self, Vector2(8, 8.0 + px * 0.35), _short(Look.BIG, str(d.name), size.x - 34.0, px), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE, k, at_, 4)
	var c := Vector2(size.x - 13.0, 10.0)      # what it is worth by itself
	draw_circle(c + Vector2(0, 1), 11.5, line)
	draw_circle(c, 9.5, Look.col("go"))
	draw_circle(c + Vector2(0, -1.5), 7.5, Look.col("go").lightened(0.25))
	Card.ink(self, Look.BIG, c + Vector2(-11, 4), base, HORIZONTAL_ALIGNMENT_CENTER, 22, 11, Look.col("go_ink"), k, at_)
	# the suits it can't take now
	var x := size.x - 14.0
	for q in range(3, -1, -1):
		if s.lock >> q & 1 and not (s.ab == "free" and s.suit == q):
			var p := Vector2(x, HEAD + 17.0)
			draw_circle(p, 9.0, line)
			draw_circle(p, 7.5, Color("#fff6e2"))
			Card.sign_(self, q, p, 9)
			draw_line(p + Vector2(-5, 5), p + Vector2(5, -5), Color("#e02f3c"), 2.2)
			draw_arc(p, 7.2, 0, TAU, 20, Color("#e02f3c"), 1.8)
			x -= 19.0
	if mood == "no" or dead:
		Look.plate(self, r, Color(Look.col("outline"), 0.5), Color(0, 0, 0, 0), 0, 10)
	if flash > 0.0:
		Look.plate(self, r, Color(1.0, 0.95, 0.8, flash * 0.8), Color(0, 0, 0, 0), 0, 10)
	if has_focus():
		draw_style_box(Look.box(Color(0, 0, 0, 0), Color.WHITE, 2, 12), r.grow(3))
	draw_set_transform(Vector2.ZERO)

func _ability(y: float):
	var r := Rect2(4, y, size.x - 8, size.y - y - 3.0)
	Look.plate(self, r, Look.col("card"), Look.col("outline"), 1, 6)
	Card.ink(self, Look.BIG, Vector2(9, y + 12), str(Ships.ABILITIES[s.ab].short), HORIZONTAL_ALIGNMENT_LEFT, size.x - 14, 10, Color("#c8401f") if Look.wood() else Color("#6a35d6"), k, at_)
	Card.ink(self, Look.TEXT, Vector2(9, y + 21), str(d.text), HORIZONTAL_ALIGNMENT_LEFT, size.x - 17.0, 8, Look.col("card_ink"), k, at_)
