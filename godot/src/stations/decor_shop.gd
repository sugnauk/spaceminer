extends "res://src/stations/char_panels.gd".Base
## GREEN THUMB's full catalogue (v0.25), opened from the catalogue stand in
## the Decor & Plants shop: every plant, piece of furniture, display and
## wall piece with its price and how many you own, and a Buy button. What
## you buy goes into your decor inventory (S.decor); place it from the
## Decorate button aboard your ship or in your home base.

const Ware := preload("res://src/ui/ware_model.gd")
const Decor := preload("res://src/stations/decor.gd")

func accent() -> Color:
	return Color("#5fae4a")

func rebuild():
	clear()
	heading("GREEN THUMB", "Plants, furniture and decor. Place them with Decorate in your ship or home base.")
	var d = g.get("decor")
	if d == null:
		box.add_child(g.ui.btn("Close", close))
		return
	box.add_child(g.ui.lbl("You have %s CR" % g.fmt(float(g.S.credits)), 8, g.ui.C_GOLD))
	list_stage().begin()
	for c in Decor.CATS:
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl(str(c[1]).to_upper(), 8, accent().lightened(0.4)))
		for k in Decor.keys_in(str(c[0])):
			var key: String = k
			var inf: Dictionary = Decor.info(key)
			var name: Label = g.ui.lbl(str(inf.name), 8, Color.WHITE)
			name.custom_minimum_size = Vector2(150, 0)
			name.tooltip_text = str(inf.get("desc", ""))
			name.mouse_filter = Control.MOUSE_FILTER_PASS
			var own := int(d.total(key))
			var pr: Label = g.ui.lbl("%s CR%s" % [g.fmt(d.price(key)), ("  ·  own %d" % own) if own > 0 else ""], 8, g.ui.C_DIM)
			pr.custom_minimum_size = Vector2(100, 0)
			var short: bool = float(g.S.credits) < d.price(key)
			# the piece itself
			var pic := Control.new()
			pic.custom_minimum_size = Vector2(64, 60)
			row([pic, name, pr, g.ui.btn("Buy", func(): buy(key), short)])
			Ware.show(g, row_stage, key, pic, {"kind": "decor", "key": key}, {"model": str(inf.get("model", ""))}, accent(), true)
	row_stage.finish()
	box.add_child(HSeparator.new())
	box.add_child(g.ui.btn("Close", close))

func buy(key: String):
	if g.decor.buy(key):
		g.notify(str(Decor.info(key).name) + " purchased: place it with Decorate in your ship or home base", Color("#8fe07a"))
		g.audio.play("tick", Vector2.ZERO)
	rebuild()
