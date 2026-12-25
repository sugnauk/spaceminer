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
var dead := false                # sunk
var glow := 0.0
var sunk_t := -1.0               # s since it was sunk: it goes dark a little later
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
	if sunk_t >= 0.0:
		sunk_t += dt
		if sunk_t > 0.75:
			sunk_t = -1.0
			dead = true
			flash = 1.0
	if hit > 0.0 or flash > 0.0:
		hit = maxf(0.0, hit - dt * 2.2)
		flash = maxf(0.0, flash - dt * 3.5)
		queue_redraw()

func set_mood(m: String):
	if m != mood:
		mood = m
		queue_redraw()

## Its four places, a suit each: where a card of suit q lies, from its corner.
const SMALL := 0.48
func slot(q: int) -> Rect2:
	var z := Vector2(Card.W, Card.H + Card.SIDE) * SMALL
	var step := minf(z.x + 1.6, (size.x - 5.0 - z.x) / 3.0)
	return Rect2(Vector2((size.x - step * 3.0 - z.x) * 0.5 + step * q, size.y - z.y - 4.0), z)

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
	var body: Color = Look.col("card").lerp(tint, 0.16)
	var edge := Edition.edge(ed, d, tint.lerp(body, 0.45))
	Look.plate(self, Rect2(1, 6, size.x, size.y), Color(0, 0, 0, 0.32), Color(0, 0, 0, 0), 0, 11)
	Look.plate(self, Rect2(0, 3, size.x, size.y), body.darkened(0.5), Color(0, 0, 0, 0), 0, 10)
	if mood == "can":
		edge = Look.col("go").lightened(0.2) if hot else Look.col("mine")
		Look.plate(self, r.grow(3), Color(edge, 0.28), Color(0, 0, 0, 0), 0, 13)
	Look.plate(self, r, body, edge, 1, 10)
	var art := Rect2(4, HEAD, size.x - 8, size.y - HEAD - 4)
	if ed == "standard":
		draw_rect(art, Look.col("card").darkened(0.22))
		Look.light(self, art, art.position + art.size * Vector2(0.6, 0.38), art.size * Vector2(1.3, 1.4), Color(tint, 0.42), Edition.soft())
	else:
		Edition.back(self, art, d, ed)
	if glow > 0.0:
		draw_rect(art, Color(tint, 0.3 * glow))
	var top := slot(0).position.y
	var pw := minf(size.x * 0.96, (top - HEAD + 16.0) * 1.72)
	Edition.ship(self, g, Rect2(size.x - pw - 1.0, HEAD - 4.0, pw, pw * 0.6), d, ed, Color(0.5, 0.36, 0.34) if dead else Color.WHITE, foe)
	if not dead:
		Edition.over(self, g, art, d, ed, t)
	draw_rect(Rect2(art.position.x, top - 3.0, art.size.x, art.end.y - top + 3.0), Color(0.05, 0.065, 0.11, 0.8))
	if s.held.is_empty() and mood != "can":
		_ability(top - 3.0)
	else:
		_slots()
		Look.shout(self, Vector2(8, top - 5.5), str(Ships.ABILITIES[s.ab].short), HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 8.5, Look.col("head"), k, at_)
	Look.corners(self, art, body, 7.0)
	var px := Look.fit(Look.FACE, str(d.name), size.x - 38.0, 9.5)
	Card.ink(self, Look.FACE, Vector2(8, 8.5 + px * 0.33), _short(Look.FACE, str(d.name), size.x - 36.0, px), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Look.col("ink"), k, at_)
	var badge := Rect2(size.x - 23.0, 2.5, 19.0, 12.0)      # what it is worth by itself
	Look.plate(self, badge, Color(tint, 0.28), Color(0, 0, 0, 0), 0, 6)
	Card.ink(self, Look.FACE, badge.position + Vector2(0, 9.2), str(s.base), HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 9, tint.lightened(0.45), k, at_)
	if mood == "no" or dead:
		Look.plate(self, r, Color(Look.col("line"), 0.5), Color(0, 0, 0, 0), 0, 10)
	if flash > 0.0:
		Look.plate(self, r, Color(1.0, 0.9, 0.72, flash * 0.7), Color(0, 0, 0, 0), 0, 10)
	if has_focus():
		Look.plate(self, r.grow(2), Color(0, 0, 0, 0), Color.WHITE, 1, 12)
	draw_set_transform(Vector2.ZERO)

## The places still free; the last one glows, for it fires the guns.
func _slots():
	var one := s.suits() == 3 and s.open()
	for q in range(4):
		var r := slot(q).grow(-0.8)
		var here := one and not (s.seen >> q & 1)
		Look.plate(self, r, Color(Look.col("go"), 0.2) if here else Color(1, 1, 1, 0.045), Color(Look.col("go"), 0.95) if here else Color(1, 1, 1, 0.16), 1, 3)
		Card.sign_(self, q, r.get_center(), 13, 1.0, Color(1, 1, 1, 0.95 if here else 0.42))

func _ability(y: float):
	Card.ink(self, Look.FACE, Vector2(9, y + 11.0), str(Ships.ABILITIES[s.ab].short), HORIZONTAL_ALIGNMENT_LEFT, size.x - 14, 9, Look.col("head"), k, at_)
	Card.ink(self, Look.FACE, Vector2(9, y + 20.5), str(d.text), HORIZONTAL_ALIGNMENT_LEFT, size.x - 17.0, 8, Color("#cdd3df"), k, at_)
