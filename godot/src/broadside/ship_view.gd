extends Button
## One ship card on the table (board.gd), printed like the playing cards (stock.gd):
## its picture, its special move, its hull, and to the right the place for its
## cards, with the name of the hand they make. Upright while you pick (draft.gd).
## Yours look the way you chose in the album (edition.gd).

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Card := preload("res://src/broadside/card.gd")
const Look := preload("res://src/broadside/look.gd")
const Stock := preload("res://src/broadside/stock.gd")
const Edition := preload("res://src/broadside/edition.gd")

const TINTS := {"S": Color("#7fd9e6"), "M": Color("#7fe3b4"), "L": Color("#e8b25a"), "XL": Color("#ee7654")}
const HEAD := 17.0
const TEXT := 8.5
const SLIM := 125.0              # a narrower one has its words right across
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
var hull := 3                    # as shown: hits land one by one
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
	var big_ := goal if goal != Vector2.ZERO else size       # drawn for the size it is on its way to
	var line := Edition.edge(ed, d, Stock.GOLD)
	var slim := bare and big_.x < SLIM
	var wide := big_.x * (0.9 if slim else 0.65) - 7.0
	var tx := TEXT if not slim else 7.5
	var foot := 17.0                 # the line along its foot, or what its move does
	if bare:
		foot = Look.FACE.get_multiline_string_size(str(d.text), HORIZONTAL_ALIGNMENT_LEFT, wide * k, roundi(tx * k)).y / k + 18.0
	var st: Dictionary = Stock.upright(d.cls, big_, line, foot + 2.0 if slim else 0.0, foe) if bare else Stock.lying(d.cls, big_, HEAD, 4.0, Vector2(0.21, 0.44), line, false, foe)
	Look.shade(self, r, 6.0 if not dead else 2.0)
	if mood == "can":
		var edge: Color = Look.col("go").lightened(0.2) if hot or is_hovered() else Look.col("mine")
		Look.plate(self, r.grow(5), Color(edge, 0.28), Color(0, 0, 0, 0), 0, 13)
		Look.plate(self, r.grow(2.5), edge, Color(0, 0, 0, 0), 0, 11)
	var kk := size / big_
	draw_texture_rect(st.tex, Rect2(Vector2.ZERO, st.size * kk), false)
	var art := Rect2(st.panel.position * kk, st.panel.size * kk)
	if ed != "standard":
		Edition.back(self, art, d, ed)
	if glow > 0.0:
		draw_rect(art, Color(tint, 0.3 * glow))
	var free := art.size.x if bare else slot(0).position.x - 6.0       # its picture, beside the cards
	var words_: Rect2 = st.box if slim else Rect2(art.position.x, art.end.y - foot, art.size.x, foot)
	var tall := art.size.y - (foot if not slim else 0.0)
	var pw := minf(free + (8.0 if not bare else 5.0), tall / 0.6)
	var own_ := Rect2(art.position + Vector2((free - pw) * 0.5, (tall - pw * 0.6) * (0.5 if not bare else (0.56 if not slim else 0.75))), Vector2(pw, pw * 0.6))
	if ed != "blueprint":            # it stands off its card
		Edition.ship(self, g, Rect2(own_.position + Vector2(3.0, 6.0), own_.size), d, "standard", Color(0, 0, 0, 0.42), foe)
	Edition.ship(self, g, own_, d, ed, Color(0.5, 0.36, 0.34) if dead else Color.WHITE, foe)
	if not dead:
		Edition.over(self, g, art, d, ed, t)
	if bare and not slim:
		draw_rect(Rect2(art.position.x, art.end.y - foot - st.p, art.size.x, st.p), line)
	if not slim:
		draw_rect(words_, Color(Stock.hue(Stock.WORDS, foe), 1.0 if bare else 0.86))
	var big := clampf(tall * 0.36, 17.0, 30.0)      # its move, as a thing
	var at := Rect2(5, art.end.y - foot - big - 1.0, big, big)
	if bare:                         # where a playing card has its suit
		big = 13.0 * st.p
		at = Rect2(st.icon - Vector2(big, big) * 0.5, Vector2(big, big))
	if ready_:
		draw_circle(at.get_center(), big * (0.62 + 0.05 * sin(beat * 5.0)), Color(Look.col("go"), 0.42), true, -1.0, true)
	Look.icon(self, str(d.icon), at, Stock.INK if not s.spent else Color("#7c8290"), 0.4 if dead or s.spent else 1.0)
	if bare:
		var x := words_.position.x + 4.0
		Card.ink(self, Look.FACE, Vector2(x, words_.position.y + 12.0), str(d.short), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.fit(Look.FACE, str(d.short), wide, 12.0), Stock.INK, k, at_)
		Card.ink(self, Look.FACE, Vector2(x, words_.position.y + 22.5), str(d.text), HORIZONTAL_ALIGNMENT_LEFT, wide, tx, Color("#e2e8f4"), k, at_)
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
	var nx: float = art.position.x + 4.0 if bare else st.name * kk.x
	var nw: float = art.size.x - 6.0 if bare else size.x - nx - 32.0
	var px := Look.fit(Look.FACE, str(d.name), nw, 9.5, 6.0)
	Look.shout(self, Vector2(nx, art.position.y + 10.0 if bare else 8.5 + px * 0.33), _short(Look.FACE, str(d.name), nw, px), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Look.col("ink"), k, at_, 3 if bare else 0)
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
