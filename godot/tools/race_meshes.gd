extends SceneTree
## Bakes the racing drones and asteroids into real 3D voxel meshes for the
## 3D racing view (race_view3d.gd), from the same volume atlases the 2D voxel
## shader draws. Faces between solid voxels are dropped and coplanar faces of
## one material are merged (greedy meshing), so the meshes stay small.
##   godot --headless --path godot -s res://tools/race_meshes.gd
## Writes godot/assets/race3d/<name>.mesh. Re-run after editing the models.
## Local axes: -Z = the model's nose (+x in the voxel pipeline), +X = its
## right, +Y = up. One unit = one world unit (1.5 per voxel at scale 1).

const SRC := "res://assets/voxel/"
const OUT := "res://assets/race3d/"
const VOXEL := 1.5
## Mineral colours for the rocks' tinted veins and crystals (materials 240+).
const MINERALS := [Color("#3fd0ff"), Color("#ffa53a"), Color("#c45cff"), Color("#ffd65a"), Color("#6ff07a"), Color("#5a8cff")]

var palette: Image

func _initialize():
	palette = Image.load_from_file(ProjectSettings.globalize_path(SRC + "palette.png"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for n in ["vx_race_drone", "vx_race_rust", "vx_race_vharr", "vx_race_concord"]:
		bake(n, 1, Color.WHITE)
	for k in range(6):
		bake("vx_rock_%02d" % k, 2, MINERALS[k])
	quit()

## Voxel grid from a volume atlas, downsampled by `step` (rocks are huge).
func grid(name: String, step: int) -> Dictionary:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + name + ".png"))
	img.convert(Image.FORMAT_RGBA8)
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SRC + name + ".json"))
	var w := int(man.w)
	var h := int(man.h)
	var d := int(man.depth)
	var gx := ceili(float(w) / step)
	var gy := ceili(float(h) / step)
	var gz := ceili(float(d) / step)
	var cells := PackedByteArray()
	cells.resize(gx * gy * gz)
	for z in range(gz):
		for y in range(gy):
			for x in range(gx):
				# majority-ish: first solid voxel in the block, scanning from the top
				var m := 0
				for dz in range(step - 1, -1, -1):
					for dy in range(step):
						for dx in range(step):
							var sx := x * step + dx
							var sy := y * step + dy
							var sz := z * step + dz
							if m == 0 and sx < w and sy < h and sz < d:
								var c := img.get_pixel(sx + w * (1 + sz), sy)
								if c.a > 0.5:
									m = int(round(c.r * 255.0))
				cells[(z * gy + y) * gx + x] = m
	return {"w": gx, "h": gy, "d": gz, "c": cells, "size": float(step) * VOXEL}

func bake(name: String, step: int, tint: Color):
	var gd := grid(name, step)
	var W: int = gd.w
	var H: int = gd.h
	var D: int = gd.d
	var cells: PackedByteArray = gd.c
	var vs: float = gd.size
	var at := func(x: int, y: int, z: int) -> int:
		if x < 0 or y < 0 or z < 0 or x >= W or y >= H or z >= D:
			return 0
		return cells[(z * H + y) * W + x]
	# local position of a voxel corner: image column x -> -Z, row y -> +X, layer z -> +Y
	var origin := Vector3(-H * vs * 0.5, -D * vs * 0.35, W * vs * 0.5)
	var corner := func(x: float, y: float, z: float) -> Vector3:
		return origin + Vector3(y * vs, z * vs, -x * vs)
	var lit := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var glow := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	# six directions in grid space: [axis, sign]
	var dims := [W, H, D]
	for axis in range(3):
		for sgn in [-1, 1]:
			var u_ax := (axis + 1) % 3
			var v_ax := (axis + 2) % 3
			for layer in range(dims[axis]):
				# mask of exposed faces on this layer: material id or 0
				var mw: int = dims[u_ax]
				var mh: int = dims[v_ax]
				var mask := PackedInt32Array()
				mask.resize(mw * mh)
				for b in range(mh):
					for a in range(mw):
						var p := [0, 0, 0]
						p[axis] = layer
						p[u_ax] = a
						p[v_ax] = b
						var m: int = at.call(p[0], p[1], p[2])
						if m == 0:
							continue
						var q := p.duplicate()
						q[axis] += sgn
						if at.call(q[0], q[1], q[2]) == 0:
							mask[b * mw + a] = m
				# greedy merge
				for b in range(mh):
					var a := 0
					while a < mw:
						var m := mask[b * mw + a]
						if m == 0:
							a += 1
							continue
						var wlen := 1
						while a + wlen < mw and mask[b * mw + a + wlen] == m:
							wlen += 1
						var hlen := 1
						var grow := true
						while b + hlen < mh and grow:
							for k in range(wlen):
								if mask[(b + hlen) * mw + a + k] != m:
									grow = false
									break
							if grow:
								hlen += 1
						for bb in range(hlen):
							for k in range(wlen):
								mask[(b + bb) * mw + a + k] = 0
						add_quad(lit, glow, corner, axis, sgn, layer, a, b, wlen, hlen, u_ax, v_ax, m, tint)
						a += wlen
	var mesh := ArrayMesh.new()
	for s in [lit, glow]:
		if s.v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s.v
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_COLOR] = s.c
		arr[Mesh.ARRAY_INDEX] = s.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "glow" if s == glow else "lit")
	var path := OUT + name.replace("vx_", "") + ".mesh"
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d quads lit, %d glow -> %s" % [name, lit.i.size() / 6, glow.i.size() / 6, path])

func add_quad(lit: Dictionary, glow: Dictionary, corner: Callable, axis: int, sgn: int, layer: int, a: int, b: int, wl: int, hl: int, u_ax: int, v_ax: int, m: int, tint: Color):
	var col: Color
	var emit := 0.0
	if m >= 240:
		col = tint if m != 240 and m != 242 else tint.darkened(0.35)
		emit = 0.0      # mineral crystals stay lit by the sun (flat glow reads as paint in 3D)
		if m == 241 or m == 243:
			col = tint.lightened(0.25)
	else:
		col = palette.get_pixel(m, 0)
		emit = palette.get_pixel(m, 1).r * 4.0
	var s: Dictionary = glow if emit > 0.5 else lit
	var plane := float(layer + (1 if sgn > 0 else 0))
	var pts := []
	for c in [[0, 0], [wl, 0], [wl, hl], [0, hl]]:
		var p := [0.0, 0.0, 0.0]
		p[axis] = plane
		p[u_ax] = float(a + c[0])
		p[v_ax] = float(b + c[1])
		pts.append(corner.call(p[0], p[1], p[2]))
	var n: Vector3 = (pts[1] - pts[0]).cross(pts[3] - pts[0]).normalized()
	var gn := [0.0, 0.0, 0.0]
	gn[axis] = float(sgn)
	var want: Vector3 = corner.call(gn[0], gn[1], gn[2]) - corner.call(0.0, 0.0, 0.0)
	var base: int = s.v.size()
	for p in pts:
		s.v.append(p)
		s.n.append(want.normalized())
		s.c.append(Color(col.r, col.g, col.b, clampf(emit / 4.0, 0.0, 1.0)))
	# Godot front faces are clockwise as seen from outside
	if n.dot(want) > 0.0:
		s.i.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
	else:
		s.i.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
