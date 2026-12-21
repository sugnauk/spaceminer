extends "res://src/stations/char_panels.gd".Base
## The flight deck console aboard a capital (v0.47, flagship.gd): the ships
## in its hangar, launched from here in space, and stowed from your fleet
## while you're docked. Sits on the right like the base's panels.

func _init(game, r):
	super(game, r)

func accent() -> Color:
	return Color("#e0823a")

func rebuild():
	clear()
	var fs = g.flagship
	var cap: int = fs.flying_capital()
	if cap < 0:
		heading("FLIGHT DECK", "Only capital ships carry other ships.")
		box.add_child(g.ui.btn("Close", close))
		return
	var h: Dictionary = g.db.hull(cap)
	heading("FLIGHT DECK  ·  " + str(h.name).to_upper(), "%d / %d hangar places used%s" % [fs.places_used(cap), fs.places(cap),
		("  ·  room for %d M ship%s" % [int(fs.CAPITALS[str(h.key)].m), "" if int(fs.CAPITALS[str(h.key)].m) == 1 else "s"]) if int(fs.CAPITALS[str(h.key)].m) > 0 else "  ·  S ships only"])
	box.add_child(g.ui.wrap_lbl("In a fight, the ships in the hangar launch with hired pilots as your wingmen.", 8, g.ui.C_DIM, 300))
	var in_space: bool = room != null and room.get("aboard") == true
	box.add_child(g.ui.lbl("IN THE HANGAR", 8, accent().lightened(0.4)))
	var list: Array = fs.stowed(cap)
	if list.is_empty():
		box.add_child(g.ui.wrap_lbl("Empty. Dock at a station or your base and stow ships you own here.", 8, g.ui.C_DIM, 300))
	for i in list:
		var hi := int(i)
		var sh: Dictionary = g.db.hull(hi)
		box.add_child(g.ui.lbl("%s  ·  class %s  ·  %s" % [str(sh.name), str(sh.get("cls", "S")), str(sh.get("role", ""))], 8, g.ui.C_TEXT))
		if in_space:
			var lock: String = fs.launch_lock(hi)
			box.add_child(g.ui.btn("Launch the %s" % str(sh.name) if lock == "" else lock, func():
				if fs.launch(hi):
					close()
					room.launched(), lock != ""))
		else:
			box.add_child(g.ui.btn("Take out of the hangar", func():
				fs.unstow(cap, hi)
				room.refresh_bay()
				rebuild()))
	if not in_space:
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("YOUR FLEET", 8, accent().lightened(0.4)))
		var can: Array = fs.stowable(cap)
		if can.is_empty():
			box.add_child(g.ui.wrap_lbl("No ships you own can go in. The hangar takes S ships%s." % (" and M ships" if int(fs.CAPITALS[str(h.key)].m) > 0 else ""), 8, g.ui.C_DIM, 300))
		for i in can:
			var hj := int(i)
			var lock2: String = fs.stow_lock(cap, hj)
			var nfree: int = g.ownership.free_copies(hj)
			box.add_child(g.ui.btn(("Stow the %s%s" % [str(g.db.hull(hj).name), (" (%d free)" % nfree) if nfree > 1 else ""]) if lock2 == "" else "%s: %s" % [str(g.db.hull(hj).name), lock2], func():
				if fs.stow(cap, hj):
					room.refresh_bay()
				rebuild(), lock2 != ""))
	else:
		box.add_child(g.ui.wrap_lbl("Launched ships leave by the side bay. The %s stays parked here: fly back alongside and slow down to land aboard. Tip ore into its hold with the unload key while it's parked." % str(h.name), 8, g.ui.C_DIM, 300))
	box.add_child(g.ui.btn("Close", close))
