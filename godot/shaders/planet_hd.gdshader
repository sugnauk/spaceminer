shader_type canvas_item;
// HD planet. Samples the cube-sphere atlases baked once per planet by
// planet_hd_bake.gdshader (albedo, normals, clouds / emissive) and
// lights them smoothly every frame: terrain relief under a soft day/night
// terminator with a warm scattering band, Rayleigh-style atmosphere (blue
// limb haze on the day side, an outer glow that reddens at the terminator),
// a cloud deck that floats above the ground with parallax and casts shadows,
// ocean sun glint, real cities that glow on the night side, emissive lava or
// aurora, and the asteroid ring's shadow. Close up (photo mode, flying low,
// future landings) procedural detail fades in under the baked texels.

#include "res://shaders/planet_noise.gdshaderinc"

uniform sampler2D surf : filter_linear_mipmap, repeat_disable;
uniform sampler2D nrm : filter_linear_mipmap, repeat_disable;
uniform sampler2D misc : filter_linear_mipmap, repeat_disable;
uniform sampler2D hmax : filter_nearest, repeat_disable;       // max height per 16x16 misc texels (+ neighbours)
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;   // tiling bump noise for close-ups
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;    // tiling smooth noise: albedo and cloud detail
uniform sampler2D fine_tex : filter_linear_mipmap, repeat_enable, hint_default_white;    // four tiling noises: see fine_at()
uniform float F = 512.0;          // atlas texels per face edge
uniform float G = 8.0;            // gutter texels around each face
uniform float ready = 0.0;        // 0 until the atlas is baked
uniform float body = 0.88;        // planet radius / quad half-size
uniform int kind = 0;
uniform vec4 hi : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 cloud : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float cloud_amt = 0.0;
uniform float spin = 0.006;       // how fast the weather drifts round (radians a second)
uniform float turning = 0.0;      // 1: the ground turns too. 0 keeps one face to you, so sites stay put
uniform mat3 pose = mat3(1.0);    // view directions to planet directions: how the axis leans
uniform vec3 light_dir = vec3(-0.55, -0.6, 0.58);
uniform float ring_in = 1.7;
uniform float ring_out = 2.3;
uniform float ring_h = 1.3;
uniform float ring_seed = 0.0;
uniform float clear = 0.0;
uniform float tilt = 0.0;         // view tilt (radians): 0 = looking down the pole
uniform float atmo = 1.0;         // atmosphere thickness
uniform float fade = 1.0;         // overall opacity (backdrop giant sits behind haze)
uniform int quality = 2;          // 0 web-lite, 1 web, 2 desktop: close-up detail octaves
// v0.60 voxel planets (style B): the ground is ray-marched through a block
// grid fixed to the planet, the block size scaled to the screen (about
// vox_px pixels a block, stepping by powers of two), so a planet reads as
// voxel terrain at every zoom and its blocks subdivide as you close in,
// under the same soft HD atmosphere, clouds and lights.
uniform float voxel_on = 1.0;
uniform float vox_amp = 0.07;     // relief height, fraction of the radius
uniform float vox_px = 5.0;
// Less than 1 for the planet you fly beside: the disc then shows only the
// middle of the globe, out to this share of its radius. At the true limb you
// look along the ground, and every coast and cloud is squeezed into a streak.
uniform float face_k : hint_range(0.5, 1.0) = 1.0;
uniform float vox_relief_px = 90.0;   // tallest relief on screen, in pixels

// The real places on this world (planets/ground_places.gd): each a plan of
// small blocks on one sheet, stood up on the ground at its landing site.
uniform sampler2D place_tex : filter_nearest_mipmap, repeat_disable, hint_default_transparent;   // colour, height
uniform sampler2D place_lit : filter_nearest_mipmap, repeat_disable, hint_default_black;         // what glows
uniform int place_n = 0;
uniform vec4 place_at[12];        // up at the place (planet space), radii per block
uniform vec4 place_east[12];      // which way its plan lies, tallest block
uniform sampler2D place_halo : filter_linear, repeat_disable, hint_default_black;     // how much of the place is near, a quarter the size
uniform vec4 place_hot[12];       // the colour it is picked out in, and how strongly
uniform vec4 place_part[12];      // where its plan is on the sheet: x, y, width, height
uniform float place_city[12];     // 1 for a city: only those are lit after dark

float rh1(float x) {
	return fract(sin(x * 127.1 + ring_seed * 3.7) * 43758.5453);
}

float rn1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(rh1(i), rh1(i + 1.0), f);
}

// Same radial lanes as ring.gdshader, so the shadow matches the dust.
float ring_density(float d) {
	float x = (d - ring_in) / (ring_out - ring_in);
	if (x < -0.06 || x > 1.06) {
		return 0.0;
	}
	float v = rn1(x * 6.0) * 0.4 + rn1(x * 28.0) * 0.4 + rn1(x * 95.0) * 0.25;
	v *= smoothstep(-0.06, 0.08, x) * (1.0 - smoothstep(0.92, 1.06, x));
	v *= smoothstep(0.08, 0.2, abs(fract(x * 4.3 + 0.37) - 0.5));
	return v;
}

vec3 turn(vec3 n, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec3(c * n.x - s * n.y, s * n.x + c * n.y, n.z);
}

// View direction to planet direction and back; ang spins about the axis.
vec3 to_planet(vec3 v, float ang) {
	return turn(pose * v, ang);
}

vec3 to_view(vec3 p, float ang) {
	return turn(p, -ang) * pose;
}

// Triplanar slope of the tiling detail noise at p (3 taps, no seams).
vec3 detail_grad(vec3 p, vec3 w) {
	vec2 a = texture(detail_tex, p.yz).rg - 0.5;
	vec2 b = texture(detail_tex, p.xz).rg - 0.5;
	vec2 c = texture(detail_tex, p.xy).rg - 0.5;
	return w.x * vec3(0.0, a.x, a.y) + w.y * vec3(b.x, 0.0, b.y) + w.z * vec3(c.x, c.y, 0.0);
}

// Triplanar scalar of the detail noise at p, about 0..1 (0.5 average).
float detail_val(vec3 p, vec3 w) {
	return w.x * texture(grain_tex, p.yz).r + w.y * texture(grain_tex, p.xz).r + w.z * texture(grain_tex, p.xy).r;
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
	float t = -b - sqrt(hd);
	float hs = b * b - (dot(ro, ro) - 1.0);
	float ts = hs > 0.0 ? -b - sqrt(hs) : -b + sqrt(hd);
	float levels = max(floor(k * nf + 0.5), 1.0);
	float cellw = 12.0 / F;                 // a bit under half an hmax cell, in radii
	float eps = 0.03 / nf;
	vec3 pid = vec3(-1.0);
	float fine_top = 0.5 * ROUGH * smoothstep(500.0, 1500.0, nf);
	for (int i = 0; i < 48; i++) {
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
		// above the highest ground nearby: stride down to it, at most half a cell
		float hm = textureLod(hmax, auv, 0.0).r;
		hm += fine_top * (0.45 + hm);
		float tmax = 1.0 + k * (ceil(hm * levels + 0.5) / levels) + 1.0 / nf;
		if (r > tmax + eps) {
			t += max(min((r - tmax) / max(down, 0.02), cellw), eps);
			pid = vec3(-1.0);
			continue;
		}
		vec4 fine = col_fine(id, nf, auv);
		float top = col_top(auv, k, levels, hl, fine);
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

// Height in blocks of a place's plan at q (blocks): 0 none, 1 flat ground.
float place_up(vec2 q, vec4 part, float lod) {
	if (q.x < 0.0 || q.y < 0.0 || q.x >= part.z || q.y >= part.w) return 0.0;
	return floor(texelFetch(place_tex, ivec2(part.xy + q) >> int(lod), int(lod)).a * 42.5 + 0.5);
}

// What a ray (planet space) meets of the places: x = 0 nothing, 1 a roof or
// the ground, 2 a wall; y = how built-up it is round there (thins the
// clouds). halo: the glow of one picked out. uv: the block on the sheet; fn: its face; sh: sunlight on it.
vec2 place_hit(vec3 ro, vec3 rd, vec3 L, float relief, float rpx, out ivec2 uv, out vec3 fn, out vec3 hp, out float sh, out int lodi, out float storey, out vec4 halo, out float city, out float air) {
	city = 0.0; air = 0.0; storey = 0.0; halo = vec4(0.0); uv = ivec2(0); fn = vec3(0.0, 0.0, 1.0); hp = fn; sh = 1.0; lodi = 0;
	float b = dot(ro, rd);
	float near = 0.0;
	for (int i = 0; i < place_n; i++) {
		vec3 up = place_at[i].xyz;
		float cell = place_at[i].w;
		vec4 part = place_part[i];
		float rc = 1.0 + relief * textureLod(misc, atlas_uv(up), 2.0).a;     // it stands on the ground there
		float hs = b * b - (dot(ro, ro) - rc * rc);
		if (hs < 0.0) continue;
		vec3 p = ro + rd * (-b - sqrt(hs));
		vec3 e = place_east[i].xyz;
		vec3 s = cross(up, e);
		vec2 q = vec2(dot(p, e), dot(p, s)) / cell;
		vec2 half_size = part.zw * 0.5;
		float tall = place_east[i].w;
		if (dot(p, up) < 0.0) continue;
		near = max(near, 1.0 - smoothstep(0.75, 1.5, length(q / half_size)));
		if (any(greaterThan(abs(q), half_size + tall * 2.0))) continue;
		// nothing out there is laid with a ruler: its streets bend with the land
		vec2 turnp = vec2(float(i) * 1.7 + up.x * 9.0, up.y * 9.0);
		vec2 way = q / part.z * 6.2832;
		vec2 bend = vec2(sin(way.y * 1.9 + turnp.y) + 0.5 * sin(way.y * 4.1 + way.x), sin(way.x * 0.9 + turnp.x) + 0.45 * sin(way.x * 2.3 + turnp.y)) * part.z * 0.014;
		q += bend + half_size;
		vec4 hot = place_hot[i];
		city = place_city[i];
		if (hot.a > 0.01 || city > 0.0) {
			vec2 hq = clamp(q, vec2(2.0), part.zw - 2.0);
			float f = textureLod(place_halo, (part.xy + hq) / vec2(textureSize(place_tex, 0)), 0.0).r;
			vec2 rim_d = min(q, part.zw - q);
			f *= smoothstep(0.0, 12.0, min(rim_d.x, rim_d.y));
			air = f * city;      // the sky glow over its streets
			// a line round the edge of town, a wash over it, and a wave of light
			// running out from the middle
			float edge = smoothstep(0.1, 0.17, f) * (1.0 - smoothstep(0.19, 0.32, f));
			float out_ = length((q - half_size) / part.z) * 2.0;
			float wave = 1.0 - smoothstep(0.0, 0.12, abs(out_ - fract(TIME * 0.3) * 1.3));
			halo = vec4(hot.rgb, hot.a * (edge * 0.85 + f * 0.16 + wave * f * 0.35));
		}
		float lod = clamp(floor(log2(max(1.0 / (cell * rpx), 1.0)) + 0.3), 0.0, 4.0);
		// blocks the ray crosses for every block it drops
		vec2 lean = -vec2(dot(rd, e), dot(rd, s)) / max(-dot(rd, up), 0.25);
		vec3 lp = vec3(dot(L, e), dot(L, s), max(dot(L, up), 0.3));
		vec2 to_sun = lp.xy / lp.z;
		// several storeys at a time among the towers, which are never thin
		for (float h = tall - 1.0; h > -0.5; h -= h > 21.5 ? 4.0 : (h > 7.5 ? 2.0 : 1.0)) {
			vec2 c = q + lean * h;
			float u = place_up(c, part, lod);
			if (u < 0.5 || u - 1.0 < h) continue;
			if (h > 6.5) {
				float u1 = place_up(c + lean, part, lod);
				if (u1 - 1.0 >= h + 1.0) {
					h += 1.0;
					c += lean;
					u = u1;
				}
			}
			// a coast cuts the plan off (never its middle, where the pads are),
			// unless the whole place stands in the sea
			vec2 off = (floor(c) + 0.5 - half_size - bend) * cell;
			vec3 at = normalize(up + e * off.x + s * off.y);
			if (rc > 1.0 && length(off) > max(0.17 * part.z * cell, 0.04) && textureLod(misc, atlas_uv(at), 1.0).a < 0.004) continue;
			lodi = int(lod);
			uv = ivec2(part.xy + c);
			hp = p;
			storey = h;
			vec2 roof = q + lean * (u - 1.0);
			bool wall = u > 1.5 && floor(roof) != floor(c) && place_up(roof, part, lod) < u;
			vec2 f = fract(c) - 0.5;
			vec3 side = abs(lean.x) > abs(lean.y) ? e * sign(lean.x) : s * sign(lean.y);
			fn = wall ? side : normalize(p);
			for (int k = 1; k <= 6; k++) {
				float up_k = float(k * k + k) * 0.5;
				if (place_up(c + to_sun * up_k, part, lod) - 1.0 > h + up_k) {
					sh = 0.58;
					break;
				}
			}
			return vec2(wall ? 2.0 : 1.0, 1.0);
		}
	}
	return vec2(0.0, near);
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

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q) / body;
	float aa = max(fwidth(r), 1e-4);
	vec3 L0 = normalize(light_dir);
	float ct = cos(tilt);
	float st = sin(tilt);
	vec3 L = vec3(L0.x, L0.y * ct + L0.z * st, -L0.y * st + L0.z * ct);
	vec3 V = vec3(0.0, st, ct);
	float aw = 0.07 * atmo;
	vec4 outc = vec4(0.0);
	// outer atmosphere: a soft glow past the limb, bright on the sunward side,
	// warm where the terminator meets the limb
	if (r > 1.0 - aa * 2.0 && atmo > 0.0) {
		vec3 ln = vec3(q / max(length(q), 1e-4), 0.0);
		ln = vec3(ln.x, ln.y * ct + ln.z * st, -ln.y * st + ln.z * ct);
		float ld = dot(ln, L);
		float side = smoothstep(-0.35, 0.55, ld);
		float h = max(r - 1.0, 0.0) / aw;
		float g = exp(-h * 2.6) * (1.0 - smoothstep(0.7, 1.0, h));
		vec3 warm = vec3(1.0, 0.55, 0.32);
		vec3 ac = mix(warm, rim.rgb, smoothstep(-0.05, 0.4, ld));
		outc = vec4(ac * (1.0 + exp(-h * 9.0) * 0.6), g * 0.85 * side * min(atmo, 1.0));
	}
	bool vox = voxel_on > 0.5 && ready > 0.5;   // a gas giant's blocks are its cloud decks
	float vamp = kind == 3 ? 0.0 : vox_amp;
	// planet radius in screen pixels. Close in (the planet under your ship at
	// play zoom), full relief would stand hundreds of pixels tall at the limb
	// and the march could not cross it, so relief is capped in pixels
	float rpx = body / (max(length(fwidth(q)) * 0.7071, 1e-5) * face_k);
	vamp = min(vamp, vox_relief_px / rpx);
	// on a planet that fills the screen, ground at the very edge is seen so
	// flat that the march runs out of steps and leaves peaks hanging in space:
	// ease the relief down to a low, even horizon there
	float whole = smoothstep(0.9, 1.0, face_k);       // 1: the disc ends at the true limb
	vamp *= mix(1.0, 0.14, smoothstep(0.86, 0.985, r) * smoothstep(350.0, 1100.0, rpx) * whole);
	float rcap = 1.0 + aa + (vox ? (vamp * 1.15 + 0.01) * whole : 0.0);
	if (r < rcap) {
		vec2 qk = q / body * face_k;
		vec3 nv = vec3(qk, sqrt(max(0.0, 1.0 - min(r * r, 1.0) * face_k * face_k)));
		float edge = sqrt(max(0.0, 1.0 - min(r * r, 1.0)));      // 0 at the edge of the disc
		vec3 n = vec3(nv.x, nv.y * ct + nv.z * st, -nv.y * st + nv.z * ct);
		float ang = TIME * spin * turning;
		vec3 s = to_planet(n, ang);
		// texels per screen pixel: pick the mip, and fade in detail when magnified
		float pix = max(length(fwidth(s)), 1e-5);
		float tpp = pix * F * 0.5;
		float lod = clamp(log2(max(tpp, 1.0)), 0.0, 3.0);
		bool vhit = false;
		vec3 vfn = n;
		float vhk = 0.0;
		float vsh = 1.0;
		vec2 vf2 = vec2(0.5);
		float vbev = 0.0;
		float vside = 0.0;                  // 1 on the side face of a block
		float nblk = 64.0;
		vec4 fine = vec4(0.0);
		// a city, base or camp stands here: then the land under it needs no march
		vec3 place_glow = vec3(0.0);
		vec2 place = vec2(0.0);
		ivec2 puv = ivec2(0);
		vec3 pfn = n;
		vec3 php = n;
		float psh = 1.0;
		float storey = 0.0;
		int plod = 0;
		vec4 halo = vec4(0.0);
		float city = 0.0;                   // 1 in a city: only cities are lit after dark
		float air = 0.0;
		float over = 0.0;                   // how much of the ground is built over
		if (place_n > 0 && vox && r < 1.0) {
			vec3 po = vec3(qk, 2.0);
			place = place_hit(to_planet(vec3(po.x, po.y * ct + po.z * st, -po.y * st + po.z * ct), ang), to_planet(vec3(0.0, -st, -ct), ang), to_planet(L, ang), vamp, rpx, puv, pfn, php, psh, plod, storey, halo, city, air);
		}
		if (vox) {
			// blocks per radius: about vox_px screen pixels a block, in powers of two
			// (a small far-off globe gets finer ones, or its lands turn to noise)
			float nb_ = exp2(floor(log2(max(rpx / mix(2.6, vox_px, smoothstep(250.0, 900.0, rpx)), 16.0)) + 0.5));
			vec3 o = vec3(qk, 2.0);
			vec3 ot = vec3(o.x, o.y * ct + o.z * st, -o.y * st + o.z * ct);
			vec3 dt = vec3(0.0, -st, -ct);
			vec3 cdir;
			vec3 fnp;
			vec3 hpp;
			nblk = nb_;
			float nf = nb_ * 1.5;                 // columns per cube face edge
			float hl = clamp(log2(max(F / nf, 1.0)), 0.0, 6.0);
			// a gas giant has no ground to stand up: its blocks are laid on the
			// smooth sphere and only its light has relief, so nothing is marched
			int kind_hit = 0;
			if (kind == 3) {
				vec2 guv;
				hpp = s;
				cdir = col_dir(col_id(s, nf, vf2, guv), nf);
				fnp = cdir;
				kind_hit = r <= 1.0 + aa ? 1 : 0;
			} else if (place.x > 0.5) {
				// the land there keeps its own blocks, so it shows through whole
				vec2 guv;
				hpp = php;
				cdir = col_dir(col_id(php, nf, vf2, guv), nf);
				fnp = cdir;
				kind_hit = 1;
			} else {
				kind_hit = vox_march(to_planet(ot, ang), to_planet(dt, ang), nf, vamp, hl, cdir, fnp, hpp, vf2, vhk);
			}
			vhit = kind_hit > 0;
			bool fell_back = kind_hit == 4;   // no shadow: it sits under the block tops
			kind_hit = min(kind_hit, 3);
			if (vhit) {
				// cast block shadows on the day side (web: only onto blocks)
				vec3 Lp = to_planet(L, ang);
				bool want_sh = !fell_back && kind != 3 && place.x < 0.5 && dot(hpp, Lp) > -0.05 && (quality > 1 || kind_hit < 3);
				vsh = want_sh ? vox_shadow(hpp, Lp, nf, vamp, hl) : 1.0;
				s = cdir;                       // one colour per column
				n = normalize(to_view(hpp, ang));
				vfn = to_view(fnp, ang);
				vbev = kind_hit < 3 ? 1.0 : 0.0;
				vside = kind_hit == 2 ? 1.0 : 0.0;
				lod = kind_hit < 3 ? hl : lod;
				if (kind_hit == 3) s = hpp;     // the smooth ground keeps full detail
				if (fell_back) {
					// land out of the march's reach is tiled and shaded like the
					// blocks beside it, so no line shows where they stop
					vec2 fuv;
					vec3 fid = col_id(hpp, nf, vf2, fuv);
					vec4 fine_ = col_fine(fid, nf, fuv);
					float lv = max(floor(vamp * nf + 0.5), 1.0);
					vhk = floor(rough(textureLod(misc, fuv, hl).a, fine_) * lv + 0.5) / lv;
					if (vhk > 0.0) {
						s = col_dir(fid, nf);
						vfn = to_view(s, ang);
						vbev = 1.0;
						lod = hl;
					}
				}
			}
		}
		vec2 auv = atlas_uv(s);
		if (vhit && kind != 3) {
			vec3 fc = cube_uv(s);
			fine = fine_at(fc.xy * 0.5 + 0.5, fc.z, nblk * 1.5);
			auv += fine.xy * WARP / (vec2(3.0, 2.0) * (F + 2.0 * G));
		}
		vec4 A = textureLod(surf, auv, lod);
		vec4 N = textureLod(nrm, auv, lod);
		vec4 M = textureLod(misc, auv, lod);
		vec3 col = A.rgb;
		float shine = N.a;                          // specular strength; 1.0 = open water
		float water = smoothstep(0.84, 0.97, shine);   // crystal and metal top out lower
		vec3 nb = to_view(normalize(N.xyz * 2.0 - 1.0), ang);
		if (vhit && vbev > 0.5) {
			// a block top leans with the slope it stands on, so ranges and
			// valleys catch the light as whole shapes and not only at the steps
			vec3 slope = to_view(normalize(textureLod(nrm, auv, lod + 0.7).xyz * 2.0 - 1.0), ang);
			if (fine != vec4(0.0) && water < 0.5) {
				// ... and the small knolls between them
				vec3 fc = cube_uv(s);
				vec2 fu = fc.xy * 0.5 + 0.5;
				float st_ = 1.5 / (nblk * 1.5);
				vec2 dh = vec2(fine_at(fu + vec2(st_, 0.0), fc.z, nblk * 1.5).z, fine_at(fu + vec2(0.0, st_), fc.z, nblk * 1.5).z) - fine.z;
				vec3 tx = cube_dir(fc.z, fc.xy + vec2(0.01, 0.0)) - s;
				vec3 ty = cube_dir(fc.z, fc.xy + vec2(0.0, 0.01)) - s;
				slope = normalize(slope - to_view(tx * dh.x + ty * dh.y, ang) * 100.0 * 3.0);
				col *= 1.0 + fine.w * 0.4 + fine.z * 0.3;
			}
			nb = vside > 0.5 ? vfn : normalize(mix(vfn, slope, 0.8));
			// hollows sit in shade and crests stand clear: height against the
			// ground around it
			float about = textureLod(misc, auv, lod + 3.0).a;
			col *= clamp(1.0 + (M.a - about) * 2.6, 0.62, 1.3);
			// each block a tile: a bevelled rim, so blocks read even on flats
			float e = min(min(vf2.x, 1.0 - vf2.x), min(vf2.y, 1.0 - vf2.y));
			col *= 1.0 - (1.0 - smoothstep(0.0, 0.14, e)) * (kind == 3 ? 0.04 : 0.08) * vbev * (1.0 - water);
			vec2 bf;
			vec2 ba;
			vec3 bid = col_id(s, nblk * 1.5, bf, ba);
			col *= 0.94 + 0.12 * block_rand(bid);
			// stony, uneven ground below what the atlas holds, for close views
			float near = kind == 3 ? 0.0 : smoothstep(400.0, 1500.0, rpx) * (1.0 - water);
			if (near > 0.0) {
				vec2 gp = bid.yz / (nblk * 1.5);
				col *= 1.0 + ((textureLod(grain_tex, gp * 14.0 + bid.x * 0.37, 0.0).r - 0.5) * 0.32 + (textureLod(grain_tex, gp.yx * 47.0, 0.0).r - 0.5) * 0.24) * near;
			}
			// cut banks: bare earth and rock, or deep blue in ice
			if (vside > 0.5) {
				float grey = dot(col, vec3(0.3, 0.5, 0.2));
				vec3 cut = kind == 0 ? vec3(grey) * vec3(1.35, 1.02, 0.74) : (kind == 2 ? vec3(0.25, 0.55, 0.78) : col * 0.8);
				col = mix(col, cut, 0.55 - 0.3 * smoothstep(500.0, 1500.0, nblk * 1.5)) * (vf2.y > 0.8 ? 1.2 : 0.95);
			}
		}
		float water_was = water;
		if (place.x > 0.5) {
			vec4 pc = texelFetch(place_tex, puv >> plod, plod);
			vec4 pl = texelFetch(place_lit, puv >> plod, plod);
			// windows every other storey of a wall; a roof is dark but for its signs
			float shown = place.x > 1.5 ? step(0.5, mod(storey, 2.0)) : smoothstep(0.6, 0.95, pl.a);
			place_glow = pl.rgb * (plod > 0 ? max(shown, 0.45) : shown);
			// how much of it is built over: worn ground lets the land through
			bool flat_ = place.x < 1.5 && pc.a * 42.5 < 1.5;
			over = flat_ ? pl.a : 1.0;
			water_was *= 1.0 - over;
			if (over > 0.1) over = max(over, water * 0.85);      // a yard over a stream is bridged
			if (flat_) place_glow = pl.rgb * smoothstep(0.05, 0.5, pl.a);
			// dust and light of the place it stands in tint every wall and roof
			float gl = dot(A.rgb, vec3(0.33));
			vec3 tint = mix(vec3(1.0), A.rgb / max(gl, 0.04), 0.35) * mix(1.0, clamp(gl / 0.33, 0.65, 1.35), 0.5);
			col = mix(col, pc.rgb * tint * (place.x > 1.5 ? 0.8 : 1.0), over);
			nb = normalize(mix(nb, to_view(pfn, ang), flat_ ? over * 0.4 : (place.x > 1.5 ? 1.0 : 0.6)));
			vside = place.x > 1.5 ? 1.0 : 0.0;
			vsh = psh;
			shine *= 1.0 - over;
			water = 0.0;
			M.gb *= 1.0 - over;
		}
		// open water: the smooth sphere (8-bit baked normals would band the glint)
		nb = normalize(mix(nb, n, water));
		float mag = 1.0 / tpp;
		float det = smoothstep(1.2, 3.0, mag) * (quality > 0 ? 1.0 : 0.0) * (vox ? 0.0 : 1.0);
		if (det > 0.0) {
			// close up: one or two octaves of fine relief below the texel
			vec3 w = pow(abs(s), vec3(4.0));
			w /= w.x + w.y + w.z;
			vec3 dp = s * F / 96.0;
			vec3 gr = detail_grad(dp, w) * 6.0;
			if (quality > 1) {
				gr += detail_grad(dp * 3.7 + 0.31, w) * 3.0;
			}
			// albedo breakup at two scales, so ground keeps texture below the texel
			float d0 = (detail_val(dp * 0.37, w) - 0.5) * 2.0 + (detail_val(dp * 1.9 + 0.5, w) - 0.5) * 1.2;
			gr = to_view(gr, ang);
			float k = mix(0.2, 0.012, water) * det;
			nb = normalize(nb - (gr - nb * dot(gr, nb)) * k);
			col *= 1.0 + d0 * 0.18 * det * (1.0 - water);
		}
		float ndl_s = dot(n, L);
		float term = smoothstep(-0.18, 0.12, ndl_s);
		float dif = clamp(dot(nb, L) * 0.85 + 0.15, 0.0, 1.0) * term;
		// open sky lights a bank that faces away from the sun
		dif = mix(dif, max(dif, 0.58 * term), vside);
		// where the sun is setting, banks that still face it catch no more than
		// a little of it, or their edges shine like rows of lamps
		dif = min(dif, clamp(ndl_s * 0.85 + 0.15, 0.0, 1.0) * term * 1.5 + 0.05);
		vsh = mix(vsh, max(vsh, 0.75), vside);
		// clouds: a deck floating above the ground (parallax), with shadows
		float cl = 0.0;
		float csh = 0.0;
		float cl_lit = 1.0;
		float cdv = 0.0;
		if (cloud_amt > 0.0) {
			float ch = 0.018;
			float ca = TIME * spin * (turning + 0.6);
			vec3 cdir = to_planet(normalize(n + V * ch / max(dot(n, V), 0.25)), ca);
			vec2 cuv = atlas_uv(cdir);
			if (!vox) {
				cl = textureLod(misc, cuv, lod).r;
			}
			if (det > 0.0 && cl > 0.0) {
				// close up: wispy, crisp edges and billows instead of a blurred texel
				vec3 cw = pow(abs(cdir), vec3(4.0));
				cw /= cw.x + cw.y + cw.z;
				vec3 cp = cdir * F / 160.0;
				float dv = detail_val(cp, cw) * 0.7 + detail_val(cp * 2.7 + 0.7, cw) * 0.3;
				float edge = cl * (1.0 - cl) * 4.0;
				cl = clamp(cl + (dv - 0.5) * 1.6 * edge * det, 0.0, 1.0);
				cl = mix(cl, smoothstep(0.25, 0.75, cl), det * 0.6);
				cdv = (dv - 0.5) * 0.35 * det;
			}
			vec3 sdir = to_planet(normalize(n + L * ch * 1.6 / max(ndl_s, 0.2)), ca);
			csh = textureLod(misc, atlas_uv(sdir), lod + 1.0).r;
			vec3 Lc = to_planet(L, ca);
			if (!vox) {
				// self-shadowing: thicker cloud toward the sun darkens this side
				float toward = textureLod(misc, atlas_uv(normalize(cdir + Lc * 0.012)), lod).r;
				cl_lit = clamp(0.8 + (cl - toward) * 1.6, 0.45, 1.15) * (1.0 + cdv);
			}
			if (vox) {
				// clouds are built of blocks too: banks up to three deep, found from
				// the top layer down, with lit tops, shaded sides and thin edges
				float cn = nblk * mix(1.0, 1.5, smoothstep(600.0, 1200.0, nblk));
				float chl = clamp(log2(max(F / cn, 1.0)), 0.0, 6.0);
				vec2 cf;
				// clear sky all round: nothing to look for
				int top = textureLod(misc, cuv, chl + 3.0).r > 0.004 ? 4 : 0;
				for (int k = top; k >= 1; k--) {
					float kh = 0.009 + 0.0045 * float(k);
					vec3 cp = to_planet(normalize(n + V * kh / max(dot(n, V), 0.25)), ca);
					vec2 lv = cloud_col(cp, cn, chl, cf);
					if (lv.x < float(k)) continue;
					// thin at the edges, so banks fray into haze; solid in the middle
					cl = mix(0.22, 0.97, smoothstep(0.06, 0.5, lv.y));
					// round billows: lit where the cloud falls away toward the sun
					float dn = textureLod(misc, atlas_uv(normalize(cp + Lc * 0.016)), chl + 0.8).r;
					float df = textureLod(misc, atlas_uv(normalize(cp + Lc * 0.05)), chl + 2.0).r;
					cl_lit = clamp(0.9 + (lv.y - dn) * 0.5 + (lv.y - df) * 0.35, 0.55, 1.12);
					vec3 cu = cube_uv(cp);
					cl_lit += fine_at(cu.xy * 0.5 + 0.5, cu.z, cn).z * 0.5;       // billows on billows
					if (lv.x > float(k) + 0.5) cl_lit *= 0.86;       // the side of a taller block
					float ce = min(min(cf.x, 1.0 - cf.x), min(cf.y, 1.0 - cf.y));
					cl_lit *= 1.0 - (1.0 - smoothstep(0.0, 0.12, ce)) * 0.04;
					break;
				}
				csh = smoothstep(0.25, 0.5, csh);
			}
		}
		// weather breaks up over a place, so you can find it
		cl *= 1.0 - 0.75 * place.y;
		// the ring casts its lanes across the planet: trace toward the sun
		float t = (ring_h * (1.0 - tilt / 1.2) - n.z) / max(L.z, 0.05);
		vec2 hit = n.xy + L.xy * t;
		float rsh = ring_density(length(hit)) * (1.0 - clear * 0.85) * step(0.0, t);
		float shadow = (1.0 - csh * 0.5 * (1.0 - cl)) * (1.0 - rsh * 0.5) * vsh;
		// warm light along the terminator (sunlight through more air)
		float band = exp(-pow((ndl_s - 0.04) / 0.16, 2.0)) * atmo;
		vec3 sun = mix(vec3(1.0, 0.98, 0.94), vec3(1.0, 0.6, 0.38), clamp(band * 0.8, 0.0, 1.0));
		vec3 night = vec3(0.035, 0.045, 0.08);
		vec3 lit = col * (sun * dif * shadow * 1.1 + night);
		// ocean and ice: sun glint with a fresnel edge
		if (shine > 0.01) {
			vec3 hv = normalize(L + V);
			float fres = pow(1.0 - max(dot(n, V), 0.0), 5.0);
			// water: one tight glint; crystal, metal and ice: broader sheen that
			// follows their facets and tints with the surface colour
			// swell crossing the open sea breaks the glint up and keeps it moving
			vec3 swell = vec3(0.0);
			if (water > 0.5) {
				vec3 sw = pow(abs(s), vec3(4.0));
				sw /= sw.x + sw.y + sw.z;
				swell = detail_grad(s * 9.0 + TIME * 0.0015, sw) * 0.5 + detail_grad(s.yzx * 23.0 - TIME * 0.003, sw.yzx) * 0.35;
			}
			float nh = max(dot(normalize(nb + swell), hv), 0.0);
			float sp = water > 0.5 ? pow(nh, 260.0) * 0.75 + pow(nh, 30.0) * 0.1 : pow(nh, 60.0) * 1.4 + pow(nh, 8.0) * 0.15;
			vec3 sc = water > 0.5 ? vec3(1.0, 0.95, 0.85) : mix(vec3(1.0, 0.95, 0.85), col * 1.6 + 0.2, 0.5);
			lit += sc * sp * shine * term * shadow * (1.0 - cl);
			lit = mix(lit, rim.rgb * 0.5 * term, fres * 0.5 * water);
		}
		// cloud deck
		if (cl > 0.0) {
			vec3 cc = cloud.rgb * mix(vec3(0.72, 0.84, 1.08), vec3(1.0), smoothstep(0.55, 0.95, cl_lit)) * (sun * clamp(dot(n, L) * 0.9 + 0.2, 0.0, 1.0) * term * cl_lit * (1.0 - rsh * 0.45) + night * 2.0);
			lit = mix(lit, cc, cl);
		}
		// emissive: lava, crystal seams, aurora, anomalies
		float em = M.b;
		if (em > 0.0) {
			float pulse = 0.8 + 0.2 * sin(TIME * 1.7 + s.x * 20.0 + s.y * 13.0);
			vec3 glow = hi.rgb * em + hi.rgb.grr * vec3(1.0, 0.8, 0.4) * pow(em, 4.0) * (kind == 1 ? 0.9 : 0.0);
			lit += glow * pulse * mix(1.3, 0.8, term) * (1.0 - cl * 0.8);
		}
		// a city's lamps, windows and signs: faint by day, bright after dark.
		// Nothing else on a world is lit, but a place you are over or aim for
		float dusk = 1.0 - smoothstep(-0.1, 0.35, ndl_s);
		halo.a *= mix(1.0, 0.06, water_was);
		lit += (halo.rgb + col * halo.rgb * over * 2.2) * halo.a * (0.55 + 0.35 * dusk) * (1.0 - cl * 0.6);
		// picked out: every lamp and window turned up
		lit += place_glow * min(halo.a * 2.0, 1.0) * 0.6;
		lit += (place_glow * mix(0.12, 1.5, dusk) * city + col * vec3(0.3, 0.23, 0.2) * dusk * over) * (1.0 - cl * 0.85);
		// and the light of its streets spills onto the land and cloud round it
		lit += (col * 0.8 + 0.06) * vec3(1.0, 0.74, 0.5) * air * air * dusk * (1.0 - over) * (1.0 - water_was * 0.85) * 1.4;
		// atmosphere seen through the limb: blue haze on the day side
		// the same haze over sea and blocks, or coasts near the limb look torn
		float limb = pow(1.0 - edge, 2.2) * (vox ? 0.5 : 1.0);
		float day = smoothstep(-0.2, 0.45, ndl_s);
		lit = mix(lit, rim.rgb * mix(0.25, 1.0, day), clamp(limb * (0.15 + 0.6 * day) * atmo, 0.0, 0.8));
		lit += rim.rgb * pow(1.0 - edge, 5.0) * day * 0.35 * atmo * (vox ? 0.35 : 1.0);
		float body_a = vox && kind != 3 ? (vhit ? 1.0 : 0.0) : 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
		body_a *= ready * mix(1.0 - smoothstep(1.0 - aa, 1.0 + aa, r), 1.0, whole);
		float oa = outc.a * (1.0 - body_a);
		float ta = body_a + oa;
		outc = vec4((lit * body_a + outc.rgb * oa) / max(ta, 1e-4), ta);
		if (ready < 0.5) {
			outc.a = 0.0;
		}
	}
	COLOR = vec4(outc.rgb, outc.a * fade);
}
