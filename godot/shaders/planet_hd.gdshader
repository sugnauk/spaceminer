shader_type canvas_item;
// HD planet. Samples the cube-sphere atlases baked once per planet by
// planet_hd_bake.gdshader (albedo, normals, clouds / cities / emissive) and
// lights them smoothly every frame: terrain relief under a soft day/night
// terminator with a warm scattering band, Rayleigh-style atmosphere (blue
// limb haze on the day side, an outer glow that reddens at the terminator),
// a cloud deck that floats above the ground with parallax and casts shadows,
// ocean sun glint, city lights that glow on the night side, emissive lava or
// aurora, and the asteroid ring's shadow. Close up (photo mode, flying low,
// future landings) procedural detail fades in under the baked texels.

#include "res://shaders/planet_noise.gdshaderinc"

uniform sampler2D surf : filter_linear_mipmap, repeat_disable;
uniform sampler2D nrm : filter_linear_mipmap, repeat_disable;
uniform sampler2D misc : filter_linear_mipmap, repeat_disable;
uniform sampler2D hmax : filter_nearest, repeat_disable;       // max height per 16x16 misc texels (+ neighbours)
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;   // tiling bump noise for close-ups
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;    // tiling smooth noise: albedo and cloud detail
uniform float F = 512.0;          // atlas texels per face edge
uniform float G = 8.0;            // gutter texels around each face
uniform float ready = 0.0;        // 0 until the atlas is baked
uniform float body = 0.88;        // planet radius / quad half-size
uniform int kind = 0;
uniform vec4 hi : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 cloud : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform vec4 city_col : source_color = vec4(1.0, 0.78, 0.45, 1.0);
uniform float cloud_amt = 0.0;
uniform float lights = 0.0;       // city lights from ring clearance (0..1)
uniform float base_lights = 0.0;  // lights the world has before you clear anything
uniform float spin = 0.006;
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
uniform float vox_relief_px = 90.0;   // tallest relief on screen, in pixels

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

vec3 col_dir(vec3 id, float nf) {
	return normalize(cube_dir(id.x, (id.yz + 0.5) / nf * 2.0 - 1.0));
}

float col_top(vec2 auv, float k, float levels, float hl) {
	float h = textureLod(misc, auv, hl).a;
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
		float tmax = 1.0 + k * (ceil(hm * levels + 0.5) / levels) + 1.0 / nf;
		if (r > tmax + eps) {
			t += max(min((r - tmax) / max(down, 0.02), cellw), eps);
			pid = vec3(-1.0);
			continue;
		}
		float top = col_top(auv, k, levels, hl);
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
	vec3 q = p + normalize(p) * (0.25 / nf);
	float t = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 s = q + L * t;
		float r = length(s);
		if (r > 1.0 + k) break;
		vec2 f;
		vec2 auv;
		vec3 id = col_id(s, nf, f, auv);
		if (r < col_top(auv, k, levels, hl)) return 0.5;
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

// How many blocks deep the cloud stands over this column (0 none .. 3).
// Broken up by a tiling noise, so banks have ragged, billowing edges.
float cloud_level(vec3 p, float nf, float hl, out vec2 f, out float thin) {
	vec2 auv;
	vec3 id = col_id(p, nf, f, auv);
	float d = textureLod(misc, auv, hl).r;
	thin = 0.0;
	if (d < 0.05) return 0.0;
	d += (textureLod(grain_tex, (id.yz + 0.5) / nf * 5.0 + id.x * 0.37, 0.0).r - 0.5) * 0.7 + (block_rand(id) - 0.5) * 0.08;
	thin = step(0.2, d) * step(d, 0.32);
	return d < 0.32 ? 0.0 : 1.0 + step(0.5, d) + step(0.68, d);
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
	bool vox = voxel_on > 0.5 && ready > 0.5 && kind != 3;   // gas giants have no ground
	float vamp = kind == 3 ? vox_amp * 0.15 : vox_amp;
	// planet radius in screen pixels. Close in (the planet under your ship at
	// play zoom), full relief would stand hundreds of pixels tall at the limb
	// and the march could not cross it, so relief is capped in pixels
	float rpx = body / max(length(fwidth(q)) * 0.7071, 1e-5);
	vamp = min(vamp, vox_relief_px / rpx);
	float rcap = 1.0 + aa + (vox ? vamp * 1.15 + 0.01 : 0.0);
	if (r < rcap) {
		vec3 nv = vec3(q / body, sqrt(max(0.0, 1.0 - min(r * r, 1.0))));
		vec3 n = vec3(nv.x, nv.y * ct + nv.z * st, -nv.y * st + nv.z * ct);
		float ang = TIME * spin;
		vec3 s = turn(n, ang);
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
		if (vox) {
			// blocks per radius: about vox_px screen pixels a block, in powers of two
			float nb_ = exp2(floor(log2(max(rpx / vox_px, 16.0)) + 0.5));
			vec3 o = vec3(q / body, 2.0);
			vec3 ot = vec3(o.x, o.y * ct + o.z * st, -o.y * st + o.z * ct);
			vec3 dt = vec3(0.0, -st, -ct);
			vec3 cdir;
			vec3 fnp;
			vec3 hpp;
			nblk = nb_;
			float nf = nb_ * 1.5;                 // columns per cube face edge
			float hl = clamp(log2(max(F / nf, 1.0)), 0.0, 6.0);
			int kind_hit = vox_march(turn(ot, ang), turn(dt, ang), nf, vamp, hl, cdir, fnp, hpp, vf2, vhk);
			vhit = kind_hit > 0;
			bool fell_back = kind_hit == 4;   // no shadow: it sits under the block tops
			kind_hit = min(kind_hit, 3);
			if (vhit) {
				// cast block shadows on the day side (web: only onto blocks)
				vec3 Lp = turn(L, ang);
				bool want_sh = !fell_back && dot(hpp, Lp) > -0.05 && (quality > 1 || kind_hit < 3);
				vsh = want_sh ? vox_shadow(hpp, Lp, nf, vamp, hl) : 1.0;
				s = cdir;                       // one colour per column
				n = normalize(turn(hpp, -ang));
				vfn = turn(fnp, -ang);
				vbev = kind_hit < 3 ? 1.0 : 0.0;
				vside = kind_hit == 2 ? 1.0 : 0.0;
				lod = kind_hit < 3 ? hl : lod;
				if (kind_hit == 3) s = hpp;     // the smooth ground keeps full detail
				if (fell_back) {
					// land out of the march's reach is tiled and shaded like the
					// blocks beside it, so no line shows where they stop
					vec2 fuv;
					vec3 fid = col_id(hpp, nf, vf2, fuv);
					float lv = max(floor(vamp * nf + 0.5), 1.0);
					vhk = floor(textureLod(misc, fuv, hl).a * lv + 0.5) / lv;
					if (vhk > 0.0) {
						s = col_dir(fid, nf);
						vfn = turn(s, -ang);
						vbev = 1.0;
						lod = hl;
					}
				}
			}
		}
		vec2 auv = atlas_uv(s);
		vec4 A = textureLod(surf, auv, lod);
		vec4 N = textureLod(nrm, auv, lod);
		vec4 M = textureLod(misc, auv, lod);
		vec3 col = A.rgb;
		float shine = N.a;                          // specular strength; 1.0 = open water
		float water = smoothstep(0.84, 0.97, shine);   // crystal and metal top out lower
		vec3 nb = turn(normalize(N.xyz * 2.0 - 1.0), -ang);
		if (vhit && vbev > 0.5) {
			nb = vfn;
			// valleys sit in the shade of their walls; peaks catch the light
			col *= 0.62 + 0.55 * clamp(vhk, 0.0, 1.0);
			// each block a tile: a bevelled rim, so blocks read even on flats
			float e = min(min(vf2.x, 1.0 - vf2.x), min(vf2.y, 1.0 - vf2.y));
			col *= 1.0 - (1.0 - smoothstep(0.0, 0.14, e)) * 0.11 * vbev * (1.0 - water);
			// ground cover: patches of lusher and drier land at two scales, and
			// every block a shade of its own
			vec3 gw = pow(abs(s), vec3(4.0));
			gw /= gw.x + gw.y + gw.z;
			float broad = (detail_val(s * 2.3, gw) - 0.5) * 2.0;
			float fine_ = (detail_val(s * 11.0 + 0.4, gw) - 0.5) * 2.0;
			float cover = clamp(broad * 0.9 + fine_ * 0.7, -1.0, 1.0) * (1.0 - water);
			// living worlds go from forest to dry grass; the rest only vary in tone
			vec3 dry = kind == 0 ? vec3(1.55, 1.28, 0.85) : vec3(1.2, 1.16, 1.12);
			vec3 lush = kind == 0 ? vec3(0.66, 0.80, 0.84) : vec3(0.8, 0.82, 0.86);
			col *= mix(vec3(1.0), cover > 0.0 ? dry : lush, min(abs(cover) * 1.3, 1.0));
			vec2 bf;
			vec2 ba;
			vec3 bid = col_id(s, nblk * 1.5, bf, ba);
			col *= 0.93 + 0.14 * block_rand(bid);
			// cut banks show layers of bare earth and rock, not shadow
			if (vside > 0.5) {
				float grey = dot(col, vec3(0.3, 0.5, 0.2));
				vec3 earth = mix(col, vec3(grey) * vec3(1.35, 1.02, 0.74), kind == 0 ? 0.6 : 0.15);
				col = earth * (vf2.y > 0.8 ? 1.25 : (0.92 + 0.16 * step(0.4, vf2.y)));
			}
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
			gr = turn(gr, -ang);
			float k = mix(0.2, 0.012, water) * det;
			nb = normalize(nb - (gr - nb * dot(gr, nb)) * k);
			col *= 1.0 + d0 * 0.18 * det * (1.0 - water);
		}
		float ndl_s = dot(n, L);
		float term = smoothstep(-0.18, 0.12, ndl_s);
		float dif = clamp(dot(nb, L) * 0.85 + 0.15, 0.0, 1.0) * term;
		// open sky lights a bank that faces away from the sun
		dif = mix(dif, max(dif, 0.42 * term), vside);
		vsh = mix(vsh, max(vsh, 0.75), vside);
		// clouds: a deck floating above the ground (parallax), with shadows
		float cl = 0.0;
		float csh = 0.0;
		float cl_lit = 1.0;
		float cdv = 0.0;
		if (cloud_amt > 0.0) {
			float ch = 0.018;
			float ca = TIME * spin * 1.6;
			vec3 cdir = turn(normalize(n + V * ch / max(dot(n, V), 0.25)), ca);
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
			vec3 sdir = turn(normalize(n + L * ch * 2.0 / max(ndl_s, 0.2)), ca);
			csh = textureLod(misc, atlas_uv(sdir), lod + 1.0).r;
			// self-shadowing: thicker cloud toward the sun darkens this side
			vec3 Lc = turn(L, ca);
			float toward = textureLod(misc, atlas_uv(normalize(cdir + Lc * 0.012)), lod).r;
			cl_lit = clamp(0.8 + (cl - toward) * 1.6, 0.45, 1.15) * (1.0 + cdv);
			if (vox) {
				// clouds are built of blocks too: banks up to three deep, found from
				// the top layer down, with lit tops, shaded sides and thin edges
				float cn = nblk * 0.75;
				float chl = clamp(log2(max(F / cn, 1.0)), 0.0, 6.0);
				vec2 cf;
				float thin;
				float wisp = 0.0;
				for (int k = 3; k >= 1; k--) {
					float kh = 0.008 + 0.006 * float(k);
					vec3 cp = turn(normalize(n + V * kh / max(dot(n, V), 0.25)), ca);
					float lv = cloud_level(cp, cn, chl, cf, thin);
					if (k == 1) wisp = thin;
					if (lv < float(k)) continue;
					cl = 0.95;
					vec2 nf2;
					float nt;
					float sunward = cloud_level(normalize(cp + Lc * 1.3 / cn), cn, chl, nf2, nt);
					bool side = lv > float(k) + 0.5;
					cl_lit = side ? 0.68 : 0.74 + 0.08 * float(k);
					cl_lit *= sunward > lv ? 0.80 : 1.0;
					float ce = min(min(cf.x, 1.0 - cf.x), min(cf.y, 1.0 - cf.y));
					cl_lit *= 1.0 - (1.0 - smoothstep(0.0, 0.12, ce)) * 0.07;
					break;
				}
				if (cl < 0.5 && wisp > 0.5) {
					cl = 0.34;
					cl_lit = 0.95;
				}
				csh = smoothstep(0.25, 0.5, csh);
			}
		}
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
				vec3 q = s * 46.0;
				float a1 = q.x * 0.9 + q.y * 0.5 + 2.0 * sin(q.z * 0.37 + TIME * 0.21) + TIME * 0.9;
				float a2 = q.y * 1.3 - q.z * 0.8 + 2.0 * sin(q.x * 0.31 - TIME * 0.17) - TIME * 0.7;
				swell = vec3(cos(a1), cos(a2), 0.0) * 0.045 + vec3(cos(a2 * 2.3), cos(a1 * 2.1), 0.0) * 0.025;
			}
			float nh = max(dot(normalize(nb + swell), hv), 0.0);
			float sp = water > 0.5 ? pow(nh, 180.0) * 2.2 + pow(nh, 18.0) * 0.12 : pow(nh, 60.0) * 1.4 + pow(nh, 8.0) * 0.15;
			vec3 sc = water > 0.5 ? vec3(1.0, 0.95, 0.85) : mix(vec3(1.0, 0.95, 0.85), col * 1.6 + 0.2, 0.5);
			lit += sc * sp * shine * term * shadow * (1.0 - cl);
			lit = mix(lit, rim.rgb * 0.5 * term, fres * 0.5 * water);
		}
		// cloud deck
		if (cl > 0.0) {
			vec3 cc = cloud.rgb * (sun * clamp(dot(n, L) * 0.9 + 0.2, 0.0, 1.0) * term * cl_lit * (1.0 - rsh * 0.45) + night * 2.0);
			lit = mix(lit, cc, cl);
		}
		// emissive: lava, crystal seams, aurora, anomalies
		float em = M.b;
		if (em > 0.0) {
			float pulse = 0.8 + 0.2 * sin(TIME * 1.7 + s.x * 20.0 + s.y * 13.0);
			lit += hi.rgb * em * pulse * mix(1.2, 0.55, term) * (1.0 - cl * 0.7);
		}
		// city lights on the night side, with a soft glow from a blurrier mip
		float lights_on = clamp(lights + base_lights, 0.0, 1.0);
		if (lights_on > 0.0) {
			float dark = 1.0 - smoothstep(-0.12, 0.1, ndl_s);
			float cg = M.g + textureLod(misc, auv, lod + 2.5).g * 0.9;
			lit += city_col.rgb * cg * dark * lights_on * (1.0 - cl * 0.85) * 1.3;
		}
		// atmosphere seen through the limb: blue haze on the day side
		// the same haze over sea and blocks, or coasts near the limb look torn
		float limb = pow(1.0 - nv.z, 2.2) * (vox ? 0.5 : 1.0);
		float day = smoothstep(-0.2, 0.45, ndl_s);
		lit = mix(lit, rim.rgb * mix(0.25, 1.0, day), clamp(limb * (0.15 + 0.6 * day) * atmo, 0.0, 0.8));
		lit += rim.rgb * pow(1.0 - nv.z, 5.0) * day * 0.35 * atmo * (vox ? 0.35 : 1.0);
		float body_a = vox ? (vhit ? 1.0 : 0.0) : 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
		body_a *= ready;
		float oa = outc.a * (1.0 - body_a);
		float ta = body_a + oa;
		outc = vec4((lit * body_a + outc.rgb * oa) / max(ta, 1e-4), ta);
		if (ready < 0.5) {
			outc.a = 0.0;
		}
	}
	COLOR = vec4(outc.rgb, outc.a * fade);
}
