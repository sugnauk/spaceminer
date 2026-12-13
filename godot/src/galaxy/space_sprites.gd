extends RefCounted
## High-definition sprites for the space backdrop, generated once at several
## times their on-screen size and mipmapped, so they draw smooth and crisp at
## any zoom (draw them on a node with TEXTURE_FILTER_LINEAR_WITH_MIPMAPS).
## Replaces the old low-res pixel sprites for ring debris, star glints and
## distant galaxies.

const LIGHT := Vector3(-0.55, -0.6, 0.58)

static func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## A lumpy lit rock: noise-displaced silhouette, smooth normals, soft
## terminator, a rim of light and mineral flecks in `fleck`.
static func rock(seed_v: int, size: int, base: Color, fleck: Color, bump := 1.0) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 1.4
	n.fractal_octaves = 2      # a lumpy but smooth silhouette
	var fine := FastNoiseLite.new()
	fine.seed = seed_v + 17
	fine.frequency = 9.0
	fine.fractal_octaves = 3
	var L := LIGHT.normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var squash := Vector2(rng.randf_range(0.75, 1.0), rng.randf_range(0.75, 1.0))
	var c := size * 0.5
	for y in range(size):
		for x in range(size):
			var q := Vector2((x + 0.5 - c) / (c * 0.92), (y + 0.5 - c) / (c * 0.92)) / squash
			var ang := q.angle()
			var edge := 0.8 + n.get_noise_2d(cos(ang) * 1.3, sin(ang) * 1.3) * 0.22
			var r := q.length() / edge
			if r >= 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var z := sqrt(maxf(0.0, 1.0 - r * r))
			var nrm := Vector3(q.x / edge, q.y / edge, z)
			# bumps: displace the normal with the noise gradient
			var e := 0.02
			var h0 := fine.get_noise_2d(q.x, q.y)
			var hx := fine.get_noise_2d(q.x + e, q.y) - h0
			var hy := fine.get_noise_2d(q.x, q.y + e) - h0
			nrm = (nrm - Vector3(hx, hy, 0.0) / e * 0.06 * bump).normalized()
			var lit := clampf(nrm.dot(L) * 0.9 + 0.12, 0.0, 1.0)
			var col := base.darkened(0.15 - h0 * 0.25 * bump)
			if bump > 0.0 and fine.get_noise_2d(q.x * 2.3 + 9.0, q.y * 2.3) > 0.42:
				col = col.lerp(fleck, 0.7)
			var rim := pow(1.0 - z, 3.0) * clampf(Vector2(nrm.x, nrm.y).normalized().dot(Vector2(L.x, L.y)), 0.0, 1.0)
			var out := col * (0.18 + lit * 1.0) + Color(0.6, 0.7, 0.85) * rim * 0.35
			var a := clampf((1.0 - r) * c * 0.6, 0.0, 1.0)   # anti-aliased edge
			img.set_pixel(x, y, Color(out.r, out.g, out.b, a))
	return _tex(img)

## A bright star: soft round core and halo with two thin diffraction spikes.
static func star(size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x + 0.5 - c, y + 0.5 - c) / c
			var r := d.length()
			var core := exp(-r * r * 60.0)
			var halo := exp(-r * 7.0) * 0.35
			var spike := (exp(-absf(d.y) * 40.0) + exp(-absf(d.x) * 40.0)) * maxf(0.0, 1.0 - r) * 0.5
			var a := clampf(core + halo + spike, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return _tex(img)

## A distant spiral galaxy: smooth glowing arms around a warm core.
static func galaxy(seed_v: int, size: int, col: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var tilt := rng.randf_range(0.35, 0.8)
	var rot := rng.randf() * TAU
	var wind := rng.randf_range(3.5, 5.5)
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 6.0
	var c := size * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2(x + 0.5 - c, y + 0.5 - c).rotated(rot) / c
			p.y /= tilt
			var r := p.length()
			if r > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var ang := p.angle()
			var arm := pow(0.5 + 0.5 * cos(2.0 * (ang - log(maxf(r, 0.02)) * wind)), 3.0)
			var dust := 0.6 + 0.4 * n.get_noise_2d(p.x, p.y)
			var disc := exp(-r * 3.2)
			var core := exp(-r * r * 90.0)
			var a := clampf((arm * disc * 0.9 * dust + disc * 0.25 + core) * (1.0 - smoothstep(0.75, 1.0, r)), 0.0, 1.0)
			var cc := col.lerp(Color(1.0, 0.93, 0.8), clampf(core + exp(-r * 6.0), 0.0, 1.0))
			img.set_pixel(x, y, Color(cc.r, cc.g, cc.b, a))
	return _tex(img)
