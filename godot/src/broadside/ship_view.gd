extends Button
## One ship card on the table (board.gd): its picture, its special move, its hull,
## and to the right the place for its cards, with the name of the hand they make.
## Yours look the way you chose in the album (edition.gd).

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Card := preload("res://src/broadside/card.gd")
const Look := preload("res://src/broadside/look.gd")
const Edition := preload("res://src/broadside/edition.gd")

const TINTS := {"S": Color("#7fd9e6"), "M": Color("#7fe3b4"), "L": Color("#e8b25a"), "XL": Color("#ee7654")}
const HEAD := 17.0
var g
var s: Rules.Ship
var d := {}                      # its card (ships.gd)
var foe := false
var lane := 0
var ed := "standard"             # its edition
var t := 0.0
var beat := 0.0
var mood := ""                   # "can": takes what you hold, "no": does not
var hot := false                 # the pointer is over it, with cards
var to := Vector2.ZERO
var hit := 0.0                   # shaken by fire, 1 to 0
var flash := 0.0
var dead := false                # sunk
var glow := 0.0
var hull := 2                    # as shown: hits land one by one
var kind := ""                   # the hand its cards make
var tag := ""                    # raised, folded, or what its move does this round
var ready_ := false              # its special move can be made now
var k := 1.0                     # how much larger the table is drawn (board.gd)
var at_ := Vector2.ZERO
var bare := false                # not in a match yet (draft.gd): its move is written out
var goal := Vector2.ZERO         # the size it is on its way to

func _init(game, ship: Rules.Ship, theirs: bool, at: int):
	g = game
	foe = theirs
	lane = at
	d = Ships.card(ship.id)
	s = ship
	hull = ship.hull
	dead = hull <= 0
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	if not foe and g.get("broadside") != null:
		ed = g.broadside.album.look(ship.id)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	clip_contents = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func glide(dt: float):
	if goal != Vector2.ZERO and size != goal:
		size = goal if size.distance_to(goal) < 0.7 else size.lerp(goal, 1.0 - exp(-dt * 9.0))
		queue_redraw()
	if position != to:
		position = to if position.distance_to(to) < 0.5 else position.lerp(to, 1.0 - exp(-dt * 9.0))
	if ed in Edition.SHINY and mood != "no" and not dead:
		var was := int(t * 20.0)
		t += dt
		if int(t * 20.0) != was:
			queue_redraw()
	if ready_:
		beat += dt
		queue_redraw()
	if hit > 0.0 or flash > 0.0:
		hit = maxf(0.0, hit - dt * 2.2)
		flash = maxf(0.0, flash - dt * 3.5)
		queue_redraw()

func set_mood(m: String):
	if m != mood:
		mood = m
		queue_redraw()

## How wide a card lies on it, of a ship card this large.
static func card_w(big: Vector2) -> float:
	return minf(floorf((big.x - 14.0) * 0.28), floorf((big.y - HEAD - 24.0) * Card.W / float(Card.H + Card.SIDE)))

## Where card i of n lies, from its corner; at least two have their place.
func slot(i: int, n := 2, big := size) -> Rect2:
	var w := card_w(big)
	var step := w + 3.0 if n <= 2 else (w + 3.0) / (n - 1)
	return Rect2(Vector2(big.x - w * 2.0 - 9.0 + step * i, HEAD + 3.0), Vector2(w, w * (Card.H + Card.SIDE) / Card.W).round())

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
	Look.shade(self, r, 6.0 if not dead else 2.0)
	Look.plate(self, Rect2(0, 3, size.x, size.y), body.darkened(0.5), Color(0, 0, 0, 0), 0, 10)
	if mood == "can":
		edge = Look.col("go").lightened(0.2) if hot or is_hovered() else Look.col("mine")
		Look.plate(self, r.grow(3), Color(edge, 0.28), Color(0, 0, 0, 0), 0, 13)
	Look.plate(self, r, body, edge, 1 if not (bare and mood == "can") else 2, 10)
	var art := Rect2(4, HEAD, size.x - 8, size.y - HEAD - 4)
	var foot := 17.0                 # the line along its foot
	if bare:
		foot = Look.FACE.get_multiline_string_size(str(d.text), HORIZONTAL_ALIGNMENT_LEFT, (size.x - 14.0) * k, roundi(8.5 * k)).y / k + 5.0
	if ed == "standard":
		Edition.place(self, Rect2(art.position, art.size - Vector2(0, foot)), d)
	else:
		Edition.back(self, art, d, ed)
	if glow > 0.0:
		draw_rect(art, Color(tint, 0.3 * glow))
	var free := art.size.x if bare else slot(0).position.x - 6.0       # its picture, beside the cards
	var tall := art.size.y - foot
	var pw := minf(free + (8.0 if not bare else 0.0), tall / 0.6)
	var own_ := Rect2(art.position + Vector2((free - pw) * 0.5, (tall - pw * 0.6) * (0.5 if not bare else 0.3)), Vector2(pw, pw * 0.6))
	if ed != "blueprint":            # it stands off its card
		Edition.ship(self, g, Rect2(own_.position + Vector2(3.0, 6.0), own_.size), d, "standard", Color(0, 0, 0, 0.42), foe)
	Edition.ship(self, g, own_, d, ed, Color(0.5, 0.36, 0.34) if dead else Color.WHITE, foe)
	if not dead:
		Edition.over(self, g, art, d, ed, t)
	draw_rect(Rect2(art.position.x, art.end.y - foot, art.size.x, foot), Color(0.05, 0.065, 0.11, 0.8))
	var big := clampf(tall * 0.36, 17.0, 30.0)      # its move, as a thing
	var at := Rect2(5, art.end.y - foot - big - 1.0, big, big)
	if ready_:
		draw_circle(at.get_center(), big * (0.62 + 0.05 * sin(beat * 5.0)), Color(Look.col("go"), 0.42), true, -1.0, true)
	Look.icon(self, str(d.icon), at, tint if not s.spent else Color("#7c8290"), 0.4 if dead or s.spent else 1.0)
	if bare:
		Look.shout(self, Vector2(9.0 + big, art.end.y - foot - 5.0), str(d.short), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.fit(Look.FACE, str(d.short), size.x - 14.0 - big, 11.0), Look.col("head"), k, at_)
		Card.ink(self, Look.FACE, Vector2(8, art.end.y - foot + 10.0), str(d.text), HORIZONTAL_ALIGNMENT_LEFT, size.x - 14.0, 8.5, Color("#dde2ec"), k, at_)
	elif not dead:
		for i in range(2):
			Look.plate(self, slot(i), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.2), 1, 5)
	if not bare:
		var low := art.end.y - 5.0
		var words := "Sunk" if dead else kind
		Card.ink(self, Look.FACE, Vector2(size.x * 0.4, low), words, HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.6 - 9.0, Look.fit(Look.FACE, words, size.x * 0.6 - 12.0, 10.5), Look.col("ink") if not dead else Look.col("dim"), k, at_)
		if tag == "":
			Card.ink(self, Look.FACE, Vector2(8, low), str(d.short) if not s.spent else "Used", HORIZONTAL_ALIGNMENT_LEFT, -1, Look.fit(Look.FACE, str(d.short), size.x * 0.4 - 6.0, 8.5, 6.0), Look.col("dim") if not ready_ else Look.col("head"), k, at_)
		else:
			var w := minf(size.x * 0.4, Look.FACE.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10.0)
			Look.plate(self, Rect2(5, low - 9.5, w, 12.5), Look.col("go") if tag != "Folded" else Look.col("dim"), Color(0, 0, 0, 0), 0, 6)
			Card.ink(self, Look.FACE, Vector2(5, low), tag, HORIZONTAL_ALIGNMENT_CENTER, w, Look.fit(Look.FACE, tag, w - 5.0, 9.0, 6.0), Look.col("go_ink"), k, at_)
	Look.corners(self, art, body, 7.0)
	var px := Look.fit(Look.FACE, str(d.name), size.x - (14.0 if bare else 40.0), 9.5)
	Card.ink(self, Look.FACE, Vector2(8, 8.5 + px * 0.33), _short(Look.FACE, str(d.name), size.x - (11.0 if bare else 36.0), px), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Look.col("ink"), k, at_)
	for i in range(Rules.HULL if not bare else 0):      # what it can still take
		var on := i < hull
		Look.plate(self, Rect2(size.x - 18.0 - i * 13.0, 5.0, 11.0, 7.0), (Look.col("mine") if hull > 1 else Look.col("theirs")) if on else Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.5), 1, 4)
	if mood == "no" or dead:
		Look.plate(self, r, Color(Look.col("line"), 0.5), Color(0, 0, 0, 0), 0, 10)
	if flash > 0.0:
		Look.plate(self, r, Color(1.0, 0.9, 0.72, flash * 0.7), Color(0, 0, 0, 0), 0, 10)
	if has_focus():
		Look.plate(self, r.grow(2), Color(0, 0, 0, 0), Color.WHITE, 1, 12)
	draw_set_transform(Vector2.ZERO)
