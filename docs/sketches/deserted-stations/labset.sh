# picture copy of the game for the deserted station sketches
set -e
S=/home/user/spaceminer/godot; Lb=/tmp/lab/godot; mkdir -p $Lb
for d in assets .godot; do [ -e $Lb/$d ] || ln -s $S/$d $Lb/$d; done
tar -C $S --exclude=./assets --exclude=./.godot --exclude=./build -cf - . | tar -C $Lb -xf -
cp /tmp/sk/sk_dead.gd $Lb/src/stations/; cp /tmp/sk/sk_shot.gd $Lb/tools/
python3 - <<'P'
p='/tmp/lab/godot/src/stations/derelict.gd'; s=open(p).read()
def r(a,b,n=1):
    global s
    assert a in s,a; s=s.replace(a,b,n)
r('	plan = SiteBeam.plan(self) if','	if OS.get_environment("DPLAN") != "":\n		sk = load("res://src/stations/sk_dead.gd").make(OS.get_environment("DPLAN"))\n		plan = sk.b\n	else: plan = SiteBeam.plan(self) if')
r('var plan := {}','var sk = null\nvar plan := {}')
r('		SiteFurnish.floors(self, str(plan.theme))','		if sk != null: sk.floors(self)\n		else: SiteFurnish.floors(self, str(plan.theme))')
r('	# airlock\n	props.append(["vx_int_bulkhead"','	if sk != null:\n		sk.furnish(self)\n		objective = {"kind": "clear", "p": room_centre(goal_room), "done": false, "taken": false}\n		vox.set_tint(RUST_SLOT, sk.tint)\n		return\n	# airlock\n	props.append(["vx_int_bulkhead"')
r('	match theme():\n		"ship":\n			if DeadShip','	if sk != null: return sk.lamp_at(p)\n	match theme():\n		"ship":\n			if DeadShip')
r('func draw_room(v):\n','func draw_room(v):\n	if sk != null: sk.draw(v, RUST_SLOT)\n')
r('		cam = Vector2(mw, mh) * T * 0.5\n','		cam = Vector2(mw, mh) * T * 0.5\n		if OS.has_environment("AT"):\n			var q := OS.get_environment("AT").split_floats(",")\n			cam = Vector2(q[0], q[1]) * T\n')
open(p,'w').write(s)
p='/tmp/lab/godot/src/stations/site_depth.gd'; s=open(p).read()
r('			if not prison:\n','			if not prison and s.sk == null:\n'); r('			_channels()','			if s.sk == null: _channels()')
r('		var k := Vary.cell_hash(q.x, q.y, 5)\n','		var k := Vary.cell_hash(q.x, q.y, 5)\n		if s.sk != null and s.sk.is_open(Vector2(q) + Vector2(0.5, 0.5)): continue\n')
open(p,'w').write(s)
p='/tmp/lab/godot/src/onfoot/foot_map.gd'; s=open(p).read()
r('func shown() -> bool:\n','func shown() -> bool:\n	if OS.has_environment("DPLAN"): return false\n')
open(p,'w').write(s)
P
