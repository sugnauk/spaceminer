// The ground and clouds of the HD planet as blocks: the atlases baked by
// planet_hd_bake.gdshaderinc, cut into columns and marched. Shared by the globe
// (planet_hd.gdshader) and the flight down to it (planet_fly.gdshader, which
// defines FLOWN: its camera can be anywhere, down among the hills). Include
// planet_noise.gdshaderinc first.

#ifndef MARCH_STEPS
#define MARCH_STEPS 48
#endif

uniform sampler2D surf : filter_linear_mipmap, repeat_disable;
uniform sampler2D nrm : filter_linear_mipmap, repeat_disable;
uniform sampler2D misc : filter_linear_mipmap, repeat_disable;
uniform sampler2D hmax : filter_nearest, repeat_disable;       // max height per 16x16 misc texels (+ neighbours)
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;   // tiling bump noise for close-ups
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;    // tiling smooth noise: albedo and cloud detail
uniform sampler2D fine_tex : filter_linear_mipmap, repeat_enable, hint_default_white;    // four tiling noises: see fine_at()
uniform float F = 512.0;          // atlas texels per face edge
uniform float G = 8.0;            // gutter texels around each face

#ifdef FLOWN
// the place you fly to: up there, which way its plan lies, blocks (width,
// height, radii to a block). site_h, the height of its ground, is read once a
// frame in vertex().
uniform vec3 site_up = vec3(0.0, 0.0, 1.0);
uniform vec3 site_east = vec3(1.0, 0.0, 0.0);
uniform vec3 site_size = vec3(96.0, 96.0, 0.0005);
varying flat float site_h;

// 1 where the place stands, 0 out in the country.
float level_k(vec3 u) {
	if (dot(u, site_up) < 0.0) return 0.0;
	vec2 q = vec2(dot(u, site_east), dot(u, cross(site_up, site_east))) / (site_size.xy * site_size.z * 0.5);
	return 1.0 - smoothstep(1.0, 1.6, length(q));
}

// How far from there the ground stays level, radii.
float level_room(vec3 u) {
	vec2 half_ = site_size.xy * site_size.z * 0.5;
	vec2 q = vec2(dot(u, site_east), dot(u, cross(site_up, site_east))) / half_;
	return dot(u, site_up) < 0.0 ? 0.0 : (1.0 - length(q)) * min(half_.x, half_.y) * 0.95;
}
#endif

// Triplanar slope of the tiling detail noise at p (3 taps, no seams).
vec3 detail_grad(vec3 p, vec3 w) {
	vec2 a = texture(detail_tex, p.yz).rg - 0.5;
	vec2 b = texture(detail_tex, p.xz).rg - 0.5;
	vec2 c = texture(detail_tex, p.xy).rg - 0.5;
	return w.x * vec3(0.0, a.x, a.y) + w.y * vec3(b.x, 0.0, b.y) + w.z * vec3(c.x, c.y, 0.0);
}

vec2 atlas_uv(vec3 d) {
	vec3 c = cube_uv(d);
	float S = F + 2.0 * G;
	vec2 local = clamp(c.xy * 0.5 + 0.5, 0.0, 1.0) * F + G;
	vec2 cell = vec2(mod(c.z, 3.0), floor(c.z / 3.0));
	return (cell * S + local) / (vec2(3.0, 2.0) * S);
}

// Close by, a texel of the atlas is several blocks wide. This fills in what it
// can't hold: xy pull the atlas about, so shores and clouds fray instead of
// running smooth, z is rough ground, w its colour (each -0.5..0.5). fuv: where
// on its cube face (0..1). All zero while the globe is small.
const float ROUGH = 0.26;
const float WARP = 7.0;           // how far, in texels (the gutter is 8)
const float FINE = 16.0;          // tiles of it along a face
vec4 fine_at(vec2 fuv, float face, float nf) {
	float k = smoothstep(500.0, 1500.0, nf);
	if (k <= 0.0) return vec4(0.0);
	return (textureLod(fine_tex, fuv * FINE + face * 0.37, max(log2(FINE * 256.0 / nf), 0.0)) - 0.5) * k;
}

// Voxel terrain columns on the cube-sphere: each cube face is cut into
// nf x nf columns, and a column of land stands up in whole blocks (about as
// tall as they are wide) by its terrain height. Sea level stays a smooth HD
// sphere, so oceans read smooth and every mountain, mesa and canyon is built
// of blocks.
// Column at point p: (face, column x, column y); f = where in the column
// (0..1); auv = the column centre in the atlas.
vec3 col_id(vec3 p, float nf, out vec2 f, out vec2 auv) {
	vec3 c = cube_uv(p);
	vec2 g = (c.xy * 0.5 + 0.5) * nf;
	vec2 gi = floor(g);
	f = g - gi;
	float S = F + 2.0 * G;
	vec2 cell = vec2(mod(c.z, 3.0), floor(c.z / 3.0));
	auv = (cell * S + (gi + 0.5) / nf * F + G) / (vec2(3.0, 2.0) * S);
	return vec3(c.z, gi);
}

// fine_at() for that column, and pulls its place in the atlas about by it.
vec4 col_fine(vec3 id, float nf, inout vec2 auv) {
	vec4 fine = fine_at((id.yz + 0.5) / nf, id.x, nf);
	auv += fine.xy * WARP / (vec2(3.0, 2.0) * (F + 2.0 * G));
	return fine;
}

vec3 col_dir(vec3 id, float nf) {
	return normalize(cube_dir(id.x, (id.yz + 0.5) / nf * 2.0 - 1.0));
}

float rough(float h, vec4 fine) {
	return h <= 0.004 ? h : max(h + fine.z * ROUGH * (0.45 + h), 0.01);
}

float col_top(vec2 auv, float k, float levels, float hl, vec4 fine) {
	float h = rough(textureLod(misc, auv, hl).a, fine);
	float q = floor(h * levels + 0.5);
	return q < 0.5 ? 0.0 : 1.0 + k * q / levels;
}

// March a ray (planet space, radius 1) to the ground, column by column.
// Returns 0 miss, 1 a block top, 2 a block side, 3 the smooth ground sphere,
// 4 the smooth ground as a fallback when the march ran out of steps.
// cdir: the column's centre; fn: face normal; hp: hit point; f2: where on
// the face (0..1); hk: the block's height (0..1).
int vox_march(vec3 ro, vec3 rd, float nf, float k, float hl, out vec3 cdir, out vec3 fn, out vec3 hp, out vec2 f2, out float hk) {
	cdir = vec3(0.0, 0.0, 1.0); fn = cdir; hp = cdir; f2 = vec2(0.5); hk = 0.0;
	float rmax = 1.0 + k + 1.0 / nf;
	float b = dot(ro, rd);
	float hd = b * b - (dot(ro, ro) - rmax * rmax);
	if (hd < 0.0) return 0;
	float hs = b * b - (dot(ro, ro) - 1.0);
#ifdef FLOWN
	// from inside the relief: start where you are, and look up as well as down
	float t = max(-b - sqrt(hd), 0.0);
	if (b >= 0.0) hs = -1.0;
	float ts = hs > 0.0 ? -b - sqrt(hs) : -b + sqrt(hd);
	if (ts < 0.0) return 0;
#else
	float t = -b - sqrt(hd);
	float ts = hs > 0.0 ? -b - sqrt(hs) : -b + sqrt(hd);
#endif
	float levels = max(floor(k * nf + 0.5), 1.0);
	float cellw = 12.0 / F;                 // a bit under half an hmax cell, in radii
	float eps = 0.03 / nf;
	vec3 pid = vec3(-1.0);
	float fine_top = 0.5 * ROUGH * smoothstep(500.0, 1500.0, nf);
	for (int i = 0; i < MARCH_STEPS; i++) {
		if (t >= ts) {
			if (hs <= 0.0) return 0;
			hp = normalize(ro + rd * ts);
			cdir = hp; fn = hp;
			return 3;
		}
		vec3 p = ro + rd * t;
		float r = length(p);
		vec3 u = p / r;
		float down = max(-dot(rd, u), 1e-3);
		vec2 f;
		vec2 auv;
		vec3 id = col_id(p, nf, f, auv);
#ifdef FLOWN
		// over the level ground of the place: down to it in one go
		float room = level_room(u);
		float flat_top = 1.0 + k * site_h * 0.98;
		if (room > 1.0 / nf && r > flat_top) {
			t += min((r - flat_top) / down + 0.01 / nf, room);
			pid = vec3(-1.0);
			continue;
		}
#endif
		// above the highest ground nearby: stride down to it, at most half a cell
		float hm = textureLod(hmax, auv, 0.0).r;
		hm += fine_top * (0.45 + hm);
#ifdef FLOWN
		hm = max(hm, site_h);
#endif
		float tmax = 1.0 + k * (ceil(hm * levels + 0.5) / levels) + 1.0 / nf;
		if (r > tmax + eps) {
			t += max(min((r - tmax) / max(down, 0.02), cellw), eps);
			pid = vec3(-1.0);
			continue;
		}
		vec4 fine = col_fine(id, nf, auv);
		float top = col_top(auv, k, levels, hl, fine);
#ifdef FLOWN
		float lv_ = level_k(u);                 // built on: level ground
		if (lv_ > 0.0) top = mix(max(top, 1.0), 1.0 + k * site_h * 0.98, lv_);
#endif
		if (r < top) {
			cdir = col_dir(id, nf);
			hp = p;
			hk = (top - 1.0) / max(k, 1e-4);
			if (pid.x >= 0.0 && pid != id && r < top - 0.12 / nf) {
				// came in through the side of the block
				vec3 c0 = col_dir(pid, nf);
				fn = normalize(c0 - cdir * dot(c0, cdir));
				f2 = vec2(fract(dot(u, cross(fn, cdir)) * nf * 0.5), fract((r - 1.0) * nf));
				return 2;
			}
			fn = cdir; f2 = f;
			return 1;
		}
		// drop to this column's top, or cross into the next column, whichever
		// comes first
		float st = (r - max(top, 1.0)) / down + 0.01 / nf;
		vec3 c1 = cube_uv(p + rd * (0.25 / nf));
		if (c1.z == id.x) {
			vec2 dg = ((c1.xy * 0.5 + 0.5) * nf - (id.yz + f)) * nf * 4.0;   // columns per unit t
			vec2 tx = vec2(1e3);
			if (abs(dg.x) > 1e-3) tx.x = (dg.x > 0.0 ? 1.0 - f.x : f.x) / abs(dg.x);
			if (abs(dg.y) > 1e-3) tx.y = (dg.y > 0.0 ? 1.0 - f.y : f.y) / abs(dg.y);
			st = min(st, min(tx.x, tx.y) + eps);
		} else {
			st = min(st, 0.25 / nf);
		}
		pid = id;
		t += max(st, eps);
	}
	// out of steps: a grazing ray near the limb crosses more columns than
	// the loop allows when the blocks are small (zoomed in). Fall back to
	// the smooth ground rather than a miss, which left see-through strips.
	if (hs > 0.0) {
		hp = normalize(ro + rd * ts);
		cdir = hp; fn = hp;
		return 4;
	}
	return 0;
}

// Taller columns between a point and the sun shade it.
float vox_shadow(vec3 p, vec3 L, float nf, float k, float hl) {
	float levels = max(floor(k * nf + 0.5), 1.0);
	vec3 q = p + normalize(p) * (1.2 / nf);   // a single step casts none: only banks and peaks do
	float t = 0.0;
	for (int i = 0; i < 6; i++) {
		vec3 s = q + L * t;
		float r = length(s);
		if (r > 1.0 + k) break;
		vec2 f;
		vec2 auv;
		vec3 id = col_id(s, nf, f, auv);
		vec4 fine = col_fine(id, nf, auv);
		if (r < col_top(auv, k, levels, hl, fine)) return 0.55;
		vec3 c1 = cube_uv(s + L * (0.25 / nf));
		float st = 0.25 / nf;
		if (c1.z == id.x) {
			vec2 dg = ((c1.xy * 0.5 + 0.5) * nf - (id.yz + f)) * nf * 4.0;
			vec2 tx = vec2(1e3);
			if (abs(dg.x) > 1e-3) tx.x = (dg.x > 0.0 ? 1.0 - f.x : f.x) / abs(dg.x);
			if (abs(dg.y) > 1e-3) tx.y = (dg.y > 0.0 ? 1.0 - f.y : f.y) / abs(dg.y);
			st = min(tx.x, tx.y) + 0.05 / nf;
		}
		t += max(st, 0.05 / nf);
	}
	return 1.0;
}

// One random number per block.
float block_rand(vec3 id) {
	return fract(sin(dot(id, vec3(17.13, 127.1, 311.7))) * 43758.5453);
}

// Cloud over one column: x = how many blocks deep it stands (0 none .. 4),
// y = its thickness, 0..1.
vec2 cloud_col(vec3 p, float nf, float hl, out vec2 f) {
	vec2 auv;
	vec3 id = col_id(p, nf, f, auv);
	vec4 fine = col_fine(id, nf, auv);
	float d = textureLod(misc, auv, hl).r;
	d = clamp(d + fine.z * 1.1 * smoothstep(0.0, 0.3, d), 0.0, 1.0);
	return vec2(d < 0.06 ? 0.0 : 1.0 + step(0.4, d) + step(0.7, d) + step(0.92, d), d);
}

