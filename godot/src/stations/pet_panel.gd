extends RefCounted
## What you choose for your own cat or dog, at its bed: collar, bed and name
## (PetPanel), and the window that shows it to you (Pic), which the animal
## shelter uses too (pet_shelter.gd). The choices themselves: home_pets.gd.

const HomePets := preload("res://src/stations/home_pets.gd")
const Voxel := preload("res://src/art/voxel.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")

## A little window on one of them (or its bed), so you see what you choose.
## say() gives the pet's choices: {breed, coat, collar, colour, ...}.
class Pic extends Control:
	const TURNS := [["_s", 3.4], ["", 1.6], ["w", 4.0], ["_l", 3.4]]
	var vox
	var say: Callable
	var t := 0.0
	var with_bed := false

	func _init(what: Callable, bed := false, high := 180.0):
		say = what
		with_bed = bed
		custom_minimum_size = Vector2(120, high)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		vox = Voxel.new(null)
		vox.draw_fn = show_it
		vox.view_tan = tan(deg_to_rad(FootZoom.VIEW_DEG))
		vox.material.set_shader_parameter("amb_col", Color(0.62, 0.62, 0.64))
		add_child(vox)

	func _process(dt: float):
		t += dt
		var a: Dictionary = say.call()
		var small: bool = HomePets.BREEDS[str(a.breed)] != "dog"
		var tall := 58.0 if with_bed and str(a.bed) == "tree" else ((18.0 if small else 24.0) if with_bed else (19.0 if small else 26.0))
		var z := minf(size.x / (30.0 if small else 44.0), size.y / tall)
		vox.scale = Vector2(z, z * cos(deg_to_rad(FootZoom.VIEW_DEG)))
		vox.position = Vector2(size.x * 0.5, size.y * ((0.56 if with_bed else 0.76) if not with_bed or str(a.bed) != "tree" else 0.84))
		vox.queue_redraw()

	func show_it(v):
		var a: Dictionary = say.call()
		var kind: Array = HomePets.KINDS[HomePets.BREEDS[str(a.breed)]]
		var pre := "vx_own_%s" % a.breed
		var wear := HomePets.dressed(a).trim_prefix(str(a.breed))
		if with_bed:
			var m := HomePets.bed_model(a)
			var man = v.sprite(m)
			v.put(m, Vector2.ZERO, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, 0.0)
			v.put(pre + "_z" + wear, Vector2(2.1, -3.0) if str(a.bed) == "tree" else Vector2.ZERO, 0.0, kind[7], Color(0, 0, 0, 1), float(man.lie) * 1.5 if man != null else 0.0, 9.0)
			return
		var sum := 0.0
		for q in TURNS:
			sum += float(q[1])
		var u := fmod(t, sum)
		var pose := ""
		for q in TURNS:
			if u < float(q[1]):
				pose = "_w%d" % (int(t * 7.0) % 4) if q[0] == "w" else q[0]
				break
			u -= float(q[1])
		v.put(pre + pose + wear, Vector2.ZERO, 0.75 + 0.5 * sin(t * 0.5), kind[7])

class PetPanel extends CharPanels.Base:
	var tab := "collar"
	var sort: String
	var sure := false

	func _init(game, r, which: String):
		sort = which
		super(game, r)

	func accent() -> Color:
		return Color("#e0a060")

	func icon_name() -> String:
		return "home"

	func leave_text() -> String:
		return "Done"

	func kiosk_tabs() -> Array:
		return [["collar", "Collar"], ["bed", "Bed"], ["name", "Name"]]

	func kiosk_tab() -> String:
		return tab

	func pick_tab(id: String):
		tab = id
		sure = false
		rebuild()

	func pet() -> Dictionary:
		return room.pets.mine().get(sort, HomePets.START[sort])

	func rebuild():
		if not room.pets.mine().has(sort):
			return                     # it has just gone to a new home
		var keep := scroll.scroll_vertical
		clear()
		var a := pet()
		var pal: String = HomePets.PetCrew.pal_name(g, a)
		heading(str(a.name).to_upper(), "%s, %s" % [HomePets.BREED_NAMES[sort][a.breed], str(HomePets.COAT_NAMES[sort][a.coat]).to_lower()] + ("" if pal == "" else ". Follows %s about" % pal))
		box.add_child(Pic.new(pet, tab == "bed"))
		match tab:
			"collar":
				choices("collar")
				if str(a.collar) != "none":
					choices("colour")
			"bed":
				for part in ["bed", "cloth", "spot"]:
					choices(part)
			"name":
				name_row(a)
		if tab == "name":
			action("Press again to say goodbye" if sure else "Take %s back to the shelter" % a.name, goodbye, false, "", false)
		(func(): scroll.scroll_vertical = keep).call_deferred()

	func choices(part: String):
		var others: Array = room.pets.mine().keys().filter(func(k): return k != sort).map(func(k): return str(room.pets.mine()[k].spot))
		var opts := {}
		for key in HomePets.PARTS[part]:
			if HomePets.has_choice(sort, part, key) and not (part == "spot" and str(key) in others):
				opts[key] = HomePets.PARTS[part][key]
		choice_row(str(HomePets.PART_NAMES[part]), opts, str(pet()[part]), HomePets.COLOURS.get(part, {}), func(key): pick(part, key))

	func pick(part: String, key: String):
		var a := pet()
		if str(a[part]) == key:
			return
		a[part] = key
		room.pets.restyle(sort, part)
		g.audio.play("tick", Vector2.ZERO)
		rebuild()

	func name_row(a: Dictionary):
		box.add_child(Kiosk.caps(g, "Name", accent().lightened(0.35)))
		var ed := LineEdit.new()
		ed.text = str(a.name)
		ed.max_length = HomePets.NAME_LEN
		ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ed.add_theme_font_size_override("font_size", g.ui.fs(9))
		if g.touch:
			ed.custom_minimum_size.y = 44
		var keep := func(_x = null):
			call_it(ed.text)
		ed.text_submitted.connect(func(_t): ed.release_focus())
		ed.focus_exited.connect(keep)
		var other: Button = g.ui.btn("Another", func(): call_it(HomePets.NAMES[randi() % HomePets.NAMES.size()]))
		if g.touch:
			other.custom_minimum_size.y = 44
		row([ed, other])
		if g.ui.lettered():
			box.add_child(g.ui.keypad(ed))

	func call_it(t: String):
		var nm := HomePets.clean(t)
		if nm == "" or nm == str(pet().name) or not room.pets.mine().has(sort):
			return
		pet().name = nm
		room.pets.restyle(sort, "name")
		rebuild.call_deferred()

	func goodbye():
		if not sure:
			sure = true
			rebuild()
			return
		var nm := str(pet().name)
		room.pets.part_with(sort)
		g.notify("%s has gone to a new home" % nm, Color("#8fe07a"))
		close()
