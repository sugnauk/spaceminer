shader_type canvas_item;
// The flight down to a place on a planet and back up (planets/descent.gd): the
// same baked world as the globe (planet_hd.gdshader), seen by a real camera
// that can be anywhere from orbit to the rooftops. Ground, clouds and the place
// itself are blocks: the ground is marched column by column, the place's plan
// (planets/ground_places.gd) is walked block by block, eight at a time where
// nothing stands. Drawn into a small picture (descent.gd VIEW_H), so a phone
// keeps up.
//
// Planet space is left-handed (y runs down the page, as on the globe):
// south = cross(up, east), and right = cross(up, forward).

#include "res://shaders/planet_noise.gdshaderinc"
#define FLOWN
#define MARCH_STEPS 96
#include "res://shaders/planet_hd_ground.gdshaderinc"

uniform vec4 hi : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 cloud : source_color = vec4(1.0);
uniform float cloud_amt = 0.0;

uniform vec3 cam = vec3(0.0, 0.0, 2.0);     // from the planet's middle, its ground level at 1
uniform vec3 fwd = vec3(0.0, 0.0, -1.0);
uniform vec3 rgt = vec3(1.0, 0.0, 0.0);
uniform vec3 upv = vec3(0.0, 1.0, 0.0);
uniform float fov_k = 0.6;                  // tan of half the view's height
uniform vec2 px_size = vec2(960.0, 540.0);
uniform vec3 sun = vec3(0.0, 0.0, 1.0);
uniform vec3 haze : source_color = vec3(0.55, 0.72, 0.95);
uniform vec3 dusk : source_color = vec3(1.0, 0.62, 0.38);
uniform float air = 1.0;                    // 0 on a moon
uniform float fog_k = 1.0;
uniform float relief = 0.02;                // tallest ground, in radii
uniform float lamps = 1.0;                  // how brightly the place's windows burn
uniform int cloud_steps = 48;
uniform int plan_steps = 150;

// the place: colour with height, light, and the tallest block of every 8 x 8
uniform sampler2D plan_tex : filter_nearest, repeat_disable, hint_default_transparent;
uniform sampler2D plan_lit : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D plan_max : filter_nearest, repeat_disable, hint_default_white;
uniform float plan_top = 1.0;
// each block cut into 8 x 8 x 8, once it is big enough to see (src/planets/fly_tiles.gd)
uniform sampler2D plan_map : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D sheet : filter_nearest, repeat_disable, hint_default_black;
// a capital's own houses and trees from the front, and its street lamps' light
uniform bool models = false;
uniform sampler2D fronts : filter_nearest, repeat_disable, hint_default_transparent;
uniform sampler2D front_at : filter_nearest, repeat_disable, hint_default_black;
uniform bool lamplit = false;
uniform sampler2D pools : filter_linear, repeat_disable, hint_default_black;
uniform float fine_px = 2.5;                // from how many picture points a block
uniform vec3 town : source_color = vec3(0.0);     // a city's own glow, once the sun is low

const float CL_LO = 0.032;                  // the cloud deck: its floor, a block, blocks round the globe
const float CL_BLK = 0.0022;
const float CL_N = 900.0;

void vertex() {
	site_h = textureLod(misc, atlas_uv(site_up), 2.0).a;
}

float h31(vec3 p) { return fract(sin(dot(p, vec3(17.13, 127.1, 311.7))) * 43758.5453); }

float up_of(vec2 c) {
	return floor(texelFetch(plan_tex, ivec2(clamp(c, vec2(0.0), site_size.xy - 1.0)), 0).a * 42.5 + 0.5) - 1.0;
}

// the height of the small block at c, in blocks of the plan
float fine_up(vec2 c) {
	vec2 b = clamp(floor(c), vec2(0.0), site_size.xy - 1.0);
	vec4 m = texelFetch(plan_map, ivec2(b), 0) * 255.0 + 0.5;
	return floor(m.b) / 8.0 + mod(floor(texelFetch(sheet, ivec2(floor(m.rg)) * 8 + ivec2(clamp((c - b) * 8.0, vec2(0.0), vec2(7.9))), 0).a * 255.0 + 0.5), 128.0) / 8.0;
}

// the sky from inside or above the air
vec3 air_col(vec3 rd, vec3 up, float alt) {
	float e = dot(rd, up);
	float sd = max(dot(rd, sun), 0.0);
	float day = smoothstep(-0.25, 0.35, dot(up, sun));
	float low = 1.0 - smoothstep(0.0, 0.32, alt);
	vec3 zen = mix(vec3(0.02, 0.03, 0.07), haze * vec3(0.22, 0.38, 0.75), day);
	vec3 hor = mix(vec3(0.06, 0.08, 0.16), mix(dusk, haze, smoothstep(0.1, 0.75, day)), max(day, 0.35));
	vec3 c = mix(hor, zen, pow(clamp(e * 1.9 + 0.12, 0.0, 1.0), 0.55));
	c += dusk * pow(sd, 9.0) * 0.4 + vec3(1.0, 0.9, 0.7) * pow(sd, 90.0) * 0.7;
	return c * low;
}

vec3 sun_col(float nl) {
	return mix(vec3(1.0, 0.97, 0.9), mix(dusk, vec3(1.0, 0.97, 0.9), smoothstep(0.05, 0.5, nl)), air);
}

void fragment() {
	vec2 q = (UV - 0.5) * vec2(px_size.x / px_size.y, -1.0) * 2.0 * fov_k;
	vec3 rd = normalize(fwd + rgt * q.x + upv * q.y);
	float pa = 2.0 * fov_k / px_size.y;
	vec3 ro = cam + site_up * site_h * relief;       // the path is measured from the place's own ground
	vec3 upc = normalize(ro);
	float alt = length(ro) - 1.0;
	float b = dot(ro, rd);
	float c0 = dot(ro, ro) - 1.0;
	float dd = b * b - c0;
	float near_r = sqrt(max(dot(ro, ro) - b * b, 0.0));     // closest approach
	vec3 col = vec3(0.0);
	// space
	{
		vec3 g = floor(rd * 420.0);
		float s = step(0.9972, h31(g));
		col = vec3(0.012, 0.016, 0.032) + vec3(0.9, 0.95, 1.0) * s * h31(g + 5.0) * 0.9;
		float sd = max(dot(rd, sun), 0.0);
		col += vec3(1.0, 0.93, 0.8) * (pow(sd, 2600.0) * 3.0 + pow(sd, 60.0) * 0.18);
	}
	float above = b < 0.0 ? near_r - 1.0 : alt;
	if (b < 0.0 && dd < 0.0 || b >= 0.0) {
		vec3 lp = b < 0.0 ? normalize(ro - rd * b) : upc;
		float sun_s = smoothstep(-0.3, 0.45, dot(lp, sun));
		float g = exp(-max(above, 0.0) / 0.022) * 0.95 + exp(-max(above, 0.0) / 0.07) * 0.25;
		vec3 gc = mix(dusk, haze, smoothstep(0.08, 0.5, dot(lp, sun)));
		col += gc * g * sun_s * air * smoothstep(0.02, 0.12, alt) * 0.9;
		col = mix(col, air_col(rd, upc, alt), (1.0 - smoothstep(0.03, 0.13, alt)) * air);
	}
	float T = 1e3;
	vec3 lit = vec3(0.0);
	bool got = false;
	// ---- ground
	float tg = dd > 0.0 && b < 0.0 ? -b - sqrt(dd) : (near_r < 1.0 + relief ? max(-b, 0.02) : 1.0);
	float blk = 1.0 / max(tg * pa, 1e-6);
	float nb = exp2(floor(log2(clamp(blk / 5.0, 16.0, 3000.0)) + 0.5));
	float nf = nb * 1.5;
	float hl = clamp(log2(max(F / nf, 1.0)), 0.0, 6.0);
	vec3 cdir; vec3 fn; vec3 hp; vec2 f2; float hk;
	int kh = near_r < 1.0 + relief * 1.6 || b >= 0.0 ? vox_march(ro, rd, nf, relief, hl, cdir, fn, hp, f2, hk) : 0;
	vec3 n = vec3(0.0);
	float water = 0.0;
	if (kh > 0) {
		if (kh >= 3) hp = normalize(hp);
		T = dot(hp - ro, rd);
		if (T > 0.0) {
			got = true;
			n = normalize(hp);
			vec3 s = kh < 3 ? cdir : n;
			vec2 fu; vec2 auv;
			vec3 id = col_id(s, nf, fu, auv);
			vec4 fine = col_fine(id, nf, auv);
			vec4 A = textureLod(surf, auv, hl);
			vec4 N = textureLod(nrm, auv, hl);
			vec4 M = textureLod(misc, auv, hl);
			float fk = level_k(n);
			vec3 base = A.rgb;
			water = smoothstep(0.84, 0.97, N.a) * (kh >= 3 ? 1.0 : 0.0) * (1.0 - smoothstep(0.2, 0.6, fk));
			vec3 nn = kh == 2 ? fn : normalize(mix(kh < 3 ? fn : n, normalize(N.xyz * 2.0 - 1.0), kh < 3 ? 0.7 : 0.0));
			if (kh < 3) {
				base *= (0.92 + 0.16 * block_rand(id)) * (1.0 + fine.w * 0.4 + fine.z * 0.3);
				float e = min(min(f2.x, 1.0 - f2.x), min(f2.y, 1.0 - f2.y));
				base *= 1.0 - (1.0 - smoothstep(0.0, 0.14, e)) * 0.1;
				if (kh == 2) base = mix(base, vec3(dot(base, vec3(0.33))) * vec3(1.3, 1.02, 0.8), 0.45);
			}
			float nl = dot(n, sun);
			float day = smoothstep(-0.12, 0.3, nl);
			float sh = kh < 3 ? vox_shadow(hp, sun, nf, relief, hl) : 1.0;
			float csh = smoothstep(0.25, 0.6, textureLod(misc, atlas_uv(normalize(n + sun * 0.04)), 1.0).r) * (1.0 - 0.8 * level_k(n));
			vec3 sunc = sun_col(nl);
			float dif = clamp(dot(nn, sun) * 0.85 + 0.15, 0.0, 1.0); if (kh == 2) { dif = max(dif, 0.5 * nl + 0.12); sh = max(sh, 0.8); }
			lit = base * (sunc * dif * day * sh * (1.0 - csh * 0.5) * 1.35 + haze * 0.24 * (0.3 + day) + vec3(0.02, 0.025, 0.045));
			if (water > 0.0) {
				vec3 w3 = pow(abs(n), vec3(4.0)); w3 /= w3.x + w3.y + w3.z;
				vec3 sw = detail_grad(n * 60.0, w3) * 0.5 + detail_grad(n.yzx * 190.0, w3.yzx) * 0.35;
				vec3 nw = normalize(n + sw * 0.10);
				vec3 hv = normalize(sun - rd);
				lit += sunc * (pow(max(dot(nw, hv), 0.0), 180.0) * 1.6 + pow(max(dot(nw, hv), 0.0), 24.0) * 0.12) * day * (1.0 - csh * 0.6) * water;
				float fr = pow(1.0 - max(dot(n, -rd), 0.0), 4.0);
				lit = mix(lit, mix(dusk, haze, smoothstep(0.1, 0.5, nl)) * (0.25 + 0.6 * day), fr * 0.6 * water);
			}
			lit += hi.rgb * M.b * 1.2;
		}
	}
	// ---- the city, walked block by block
	{
		float rc = 1.0 + relief * site_h;
		vec3 S = cross(site_up, site_east);
		float rt = rc + plan_top * site_size.z;
		float h2 = b * b - (dot(ro, ro) - rt * rt);
		if (h2 > 0.0) {
			float t = max(-b - sqrt(h2), 0.0);
			vec2 dq = vec2(dot(rd, site_east), dot(rd, S)) / site_size.z;
			vec2 q0 = vec2(dot(ro, site_east), dot(ro, S)) / site_size.z + site_size.xy * 0.5;
			// clip to the plan
			vec2 inv = 1.0 / mix(dq, vec2(1e-4), lessThan(abs(dq), vec2(1e-4)));
			vec2 a0 = (vec2(0.0) - q0) * inv; vec2 a1 = (site_size.xy - q0) * inv;
			vec2 lo = min(a0, a1); vec2 hi_ = max(a0, a1);
			t = max(t, max(lo.x, lo.y) + 1e-6);
			float t_end = min(min(hi_.x, hi_.y), min(T + 0.02, 6.0));
			if (dot(ro + rd * t, site_up) > 0.0 && t < t_end) {
				float side_ax = 0.0;
				bool in_ = false;                   // came here from a block next to it
				for (int i = 0; i < plan_steps; i++) {
					if (t >= t_end) break;
					vec2 qc = q0 + dq * t;
					vec2 cell_i = clamp(floor(qc), vec2(0.0), site_size.xy - 1.0);
					// nothing this high in these 8 x 8: over them in one go
					vec2 big = floor(cell_i / 8.0);
					vec2 bn = (big * 8.0 + 8.0 * step(vec2(0.0), dq) - q0) * inv;
					float bx = max(min(bn.x, bn.y), t) + 0.02 * site_size.z;
					float low_ = (min(length(ro + rd * bx), length(ro + rd * t)) - rc) / site_size.z;
					if (low_ > floor(texelFetch(plan_max, ivec2(big), 0).r * 255.0 / 6.0 + 0.5) - 0.5) {
						side_ax = bn.x < bn.y ? 0.0 : 1.0;
						t = bx; in_ = true;
						continue;
					}
					vec2 tn = (cell_i + step(vec2(0.0), dq) - q0) * inv;
					float tx = max(min(tn.x, tn.y), t) + 1e-7;
					vec3 p0 = ro + rd * t;
					vec3 p1 = ro + rd * tx;
					float h0 = (length(p0) - rc) / site_size.z;
					float h1 = (length(p1) - rc) / site_size.z;
					if (h0 < -0.3) break;                // under the edge of it: the land there
					ivec2 uv = ivec2(cell_i);
					vec4 pc = texelFetch(plan_tex, uv, 0);
					float up_ = floor(pc.a * 42.5 + 0.5) - 1.0;
					vec4 pl = texelFetch(plan_lit, uv, 0);
					bool fine = up_ >= -0.5 && site_size.z > t * pa * fine_px;
					vec4 pm = fine ? floor(texelFetch(plan_map, uv, 0) * 255.0 + 0.5) : vec4(0.0);
					float tall = up_;                   // of the plan's own block
					if (fine) up_ = pm.b / 8.0;
					float foot = up_;
					bool wall = up_ > 0.5 && h0 < up_ && in_;
					bool roof = up_ >= -0.5 && !wall && h1 <= up_ + pm.a / 8.0;
					vec4 st = vec4(0.0); bool small = false; vec2 sc = vec2(0.0);
					if ((wall || roof) && !wall && up_ < 0.5 && tall < 0.5 && pl.a < 0.12) { t = tx; in_ = true; side_ax = tn.x < tn.y ? 0.0 : 1.0; continue; }
					float th = wall ? t : mix(t, tx, clamp((h0 - up_) / max(h0 - h1, 1e-5), 0.0, 1.0));
					if (fine && roof) {
						// down among its small blocks, one after the other
						vec2 s0 = (q0 - cell_i) * 8.0; vec2 ds = dq * 8.0; vec2 is = inv / 8.0;
						float a = t; bool from = in_; float ax = side_ax;
						roof = false;
						for (int j = 0; j < 24; j++) {
							sc = clamp(floor(s0 + ds * (a + 1e-7)), vec2(0.0), vec2(7.0));
							vec2 sn = (sc + step(vec2(0.0), dq) - s0) * is;
							float z = min(max(min(sn.x, sn.y), a) + 1e-7, tx);
							st = texelFetch(sheet, ivec2(pm.rg) * 8 + ivec2(sc), 0);
							float su_ = up_ + mod(floor(st.a * 255.0 + 0.5), 128.0) / 8.0;
							float ha = mix(h0, h1, (a - t) / (tx - t));
							float hb = mix(h0, h1, (z - t) / (tx - t));
							if (ha < su_ && from && ha > -0.3) { wall = true; th = a; side_ax = ax; }
							else if (hb <= su_ && (up_ > 0.5 || tall > 0.5 || pl.a > 0.12 + 0.5 * h31(vec3(cell_i * 8.0 + sc, 4.0)))) { roof = true; th = mix(a, z, clamp((ha - su_) / max(ha - hb, 1e-6), 0.0, 1.0)); }
							if (wall || roof) { small = true; up_ = su_; break; }
							ax = sn.x < sn.y ? 0.0 : 1.0; from = true; a = z;
							if (a >= tx - 1e-7) break;
						}
					}
					if (wall || roof) {
						if (small) h0 = (length(ro + rd * th) - rc) / site_size.z;
						vec3 P = ro + rd * th;
						vec3 nn = wall ? (side_ax < 0.5 ? site_east * -sign(dq.x) : S * -sign(dq.y)) : normalize(P);
						float nl = dot(site_up, sun);
						float day = smoothstep(-0.12, 0.3, nl);
						// shadow from taller ones
						float sh = 1.0;
						vec2 su = vec2(dot(sun, site_east), dot(sun, S)); float sz = max(nl, 0.08);
						vec2 qh = q0 + dq * th + (wall ? (side_ax < 0.5 ? vec2(-sign(dq.x), 0.0) : vec2(0.0, -sign(dq.y))) * 0.5 : vec2(0.0));
						float hh = small ? max(h0, tall) : (wall ? h0 : up_);
						for (int k = 1; k < 16; k++) {
							vec2 c2 = qh + su * float(k) * 0.9;
							if (up_of(c2) > hh + float(k) * 0.9 * sz + 0.3) { sh = 0.0; break; }
						}
						vec3 sunc = sun_col(nl);
						vec3 base = pc.rgb * (0.9 + 0.2 * h31(vec3(cell_i, wall ? floor(h0) : 99.0)));
						float ao = wall ? mix(0.55, 1.0, clamp(h0 / 6.0, 0.0, 1.0)) : 1.0;
						float glass = 0.0; float own_lamp = 0.0; float burns = 0.0;
						if (small) {
							base = st.a > 0.5 ? st.rgb : pc.rgb * st.rgb * 2.0;
							if (models && st.a < 0.003 && texelFetch(front_at, ivec2(pm.rg), 0).y > 0.5) base = vec3(0.47, 0.46, 0.51) * (0.92 + 0.16 * h31(vec3(cell_i, 6.0)));      // the street round its foot
							own_lamp = st.a > 0.5 && st.r > 0.99 ? 1.0 : 0.0;
							ao = wall ? 0.8 : 1.0;
							if (wall && models) {
								vec4 fa = texelFetch(front_at, ivec2(pm.rg), 0);
								if (fa.y > 0.5) {
									// a model: its front, its back the same turned about, round its corners it goes on
									vec2 qf = clamp(q0 + dq * th - cell_i, vec2(0.0), vec2(0.999)) * 16.0;
									float wide = mod(fa.w, 4096.0);
									float fx = side_ax < 0.5 ? fa.z + mod(floor(fa.w / 4096.0) * 16.0 + floor(qf.y) + 8.0, wide) : fa.x + floor(qf.x);
									if (side_ax > 0.5 && dq.y > 0.0) fx = fa.z * 2.0 + wide - 1.0 - fx;
									vec4 fc = texelFetch(fronts, ivec2(int(fx), int(fa.y - 1.0 - floor(max(h0 - foot, 0.0) * 16.0))), 0);
									if (fc.a > 0.1) {
										base = fc.a > 0.4 ? fc.rgb : pc.rgb * fc.rgb * 2.0;
										burns = max(fc.a * 255.0 - 128.0, 0.0) / 60.0;
										own_lamp = 0.0;
										ao = 1.0;
									} else if (qf.y > 0.0) base *= 0.55;      // between its bars or under its roof
								}
							}
							// the small blocks' own shadows
							vec2 q1 = q0 + dq * th + (wall ? (side_ax < 0.5 ? vec2(-sign(dq.x), 0.0) : vec2(0.0, -sign(dq.y))) * 0.02 : vec2(0.0));
							float h9 = wall ? h0 : up_;
							for (int k = 1; k < 6; k++) {
								float d9 = float(k) * 0.14;
								if (sh > 0.0 && fine_up(q1 + su * d9) > h9 + d9 * sz + 0.03) sh = 0.15;
							}
						} else if (fine && wall && abs(pl.a * 255.0 - 200.0) < 1.0) {
							// a terrace's wall: courses of stone
							vec2 w8 = floor(vec2(fract(side_ax < 0.5 ? qc.y : qc.x), fract(h0)) * 8.0);
							float course = floor(w8.y / 2.0);
							base = pc.rgb * (mod(w8.y, 2.0) < 0.5 || mod(w8.x + course * 2.0, 4.0) < 0.5 ? 0.62 : 0.85 + 0.15 * h31(vec3(cell_i, course + floor(w8.x / 4.0))));
						} else if (fine && wall) {
							// a house wall: floors two blocks high, windows with frames and sills, a door here and there
							vec2 w8 = floor(vec2(fract(side_ax < 0.5 ? qc.y : qc.x), fract(h0)) * 8.0);
							float fl = floor(h0); float up2 = mod(fl, 2.0);
							float bay = h31(vec3(cell_i, side_ax + 5.0));
							float hs = fract(pc.r * 91.7 + pc.b * 37.3);
							base = pc.rgb * (0.94 + 0.1 * h31(vec3(w8, bay * 9.0)));
							bool pane = up2 > 0.5 && w8.y > 0.5 && w8.y < 6.5 && (hs < 0.3 || (w8.x > 0.5 && w8.x < 6.5 && (hs > 0.65 || abs(w8.x - 3.5) > 0.9 || bay > 0.5)));
							if (pane) { glass = 1.0; base = vec3(0.10, 0.14, 0.20) + haze * 0.10 * (w8.y / 7.0); }
							else if (up2 > 0.5 && w8.y < 0.5) base *= 1.25;
							else if (up2 > 0.5 && w8.y > 6.5) base *= 0.72;
							else if (up2 < 0.5 && w8.y > 6.5) base *= 1.18;
							else if (w8.x < 0.5) base *= 0.88;
							if (fl < 0.5 && bay > 0.72 && w8.x > 1.5 && w8.x < 5.5 && w8.y < 6.5) { base = vec3(0.16, 0.13, 0.12); glass = w8.y > 3.5 && w8.x > 2.5 && w8.x < 4.5 ? 0.6 : 0.0; }
						}
						lit = base * ao * (sunc * max(dot(nn, sun), 0.0) * sh * day * 1.5 + haze * 0.3 * (0.35 + day) + vec3(0.03, 0.03, 0.05));
						float shown = wall ? step(0.5, mod(floor(h0), 2.0)) * step(0.28, h31(vec3(cell_i.x + cell_i.y, floor(h0), 3.0))) : (up_ < 0.5 ? smoothstep(0.05, 0.5, pl.a) : smoothstep(0.6, 0.95, pl.a));
						if (small) shown = own_lamp > 0.0 ? 0.0 : (tall < 0.5 ? smoothstep(0.05, 0.5, pl.a) * step(0.5, h31(vec3(cell_i * 8.0 + sc, 2.0))) : 0.0);
						else if (models && !fine) shown *= 0.4;
						else if (fine && wall) shown *= glass * (0.45 + 0.55 * h31(vec3(cell_i, floor(h0) + 17.0)));
						// the signs' light lies in pools, thickest between the houses
						vec2 pq = cell_i / 15.0; vec2 pf = fract(pq); pf = pf * pf * (3.0 - 2.0 * pf); pq = floor(pq);
						float pool = mix(mix(h31(vec3(pq, 7.0)), h31(vec3(pq + vec2(1.0, 0.0), 7.0)), pf.x), mix(h31(vec3(pq + vec2(0.0, 1.0), 7.0)), h31(vec3(pq + 1.0, 7.0)), pf.x), pf.y);
						vec2 rimq = abs(cell_i / site_size.xy - 0.5) * 2.0;
						if (models && !fine && tall > 1.5) base = mix(base, vec3(0.30, 0.27, 0.34), 0.45) * 0.62;      // a house too far off for its bricks
						if (lamplit) {
							vec3 lampl = textureLod(pools, (q0 + dq * th) / site_size.xy, 0.0).rgb;
							lampl = lampl * 0.62 + vec3(0.13, 0.11, 0.13) * smoothstep(0.0, 0.05, lampl.r + lampl.g + lampl.b) + vec3(0.07, 0.06, 0.09);
							lit += base * lampl * lamps * (1.0 - smoothstep(0.1, 0.5, nl)) * (wall ? 0.9 : 1.1) * exp(-max(h0 - foot, 0.0) * 0.18);
						}
						lit += base * burns * lamps * 1.2;
						lit += base * town * ao * (lamplit ? 0.35 : 1.0) * (0.2 + 1.1 * pool * pool) * (1.0 - smoothstep(0.1, 0.55, nl)) * (1.0 - smoothstep(0.6, 0.95, max(rimq.x, rimq.y)));
						lit += pl.rgb * shown * lamps * (wall ? 0.9 : 0.4) * mix(1.5, 0.55, smoothstep(0.15, 0.7, nl));
						lit += st.rgb * own_lamp * lamps * 1.1;
						T = th; got = true; water = 0.0;
						break;
					}
					side_ax = tn.x < tn.y ? 0.0 : 1.0;
					in_ = true;
					t = tx;
				}
			}
		}
	}
	vec3 up_at = got ? normalize(ro + rd * T) : upc;
	if (got) {
		float thick = exp(-max(alt, 0.0) / 0.10);
		float fog = 1.0 - exp(-T * mix(0.35, 2.1, thick) * fog_k * air);
		float gz = pow(1.0 - clamp(dot(up_at, -rd), 0.0, 1.0), 3.0);
		vec3 fc = mix(mix(dusk, haze, smoothstep(0.1, 0.55, dot(up_at, sun))), dusk * 1.15, pow(max(dot(rd, sun), 0.0), 5.0) * 0.8) * smoothstep(-0.2, 0.3, dot(up_at, sun));
		col = mix(lit, fc, clamp(max(fog, gz * 0.75 * air), 0.0, 0.94));
	}
	// ---- clouds made of blocks
	if (cloud_amt > 0.0) {
		float r1 = 1.0 + CL_LO + CL_BLK * 5.0;
		float r0 = 1.0 + CL_LO;
		float h2 = b * b - (dot(ro, ro) - r1 * r1);
		if (h2 > 0.0) {
			float t = max(-b - sqrt(h2), 0.0);
			float te = -b + sqrt(h2);
			float h3 = b * b - (dot(ro, ro) - r0 * r0);
			if (h3 > 0.0 && length(ro) > r0) te = min(te, -b - sqrt(h3) > 0.0 ? -b - sqrt(h3) : te);
			if (h3 > 0.0 && length(ro) <= r0) t = max(t, -b + sqrt(h3));
			te = min(te, T);
			float acc = 1.0; vec3 cc = vec3(0.0);
			float st = max(CL_BLK * 0.4, (te - t) / float(cloud_steps));
			t += st * h31(vec3(FRAGCOORD.xy, 1.0)) * 0.7;
			vec3 last = vec3(-1.0);
			for (int i = 0; i < cloud_steps; i++) {
				if (t > te || acc < 0.04) break;
				vec3 p = ro + rd * t;
				float r = length(p); vec3 u = p / r;
				vec2 f; vec2 lv = cloud_col(u, CL_N, clamp(log2(max(F / CL_N, 1.0)), 0.0, 4.0), f);
				float pk = 1.0 - level_k(u);
				lv.x = lv.y * pk < 0.10 ? 0.0 : floor(1.0 + lv.y * pk * 4.2);
				float hh = (r - r0) / CL_BLK;
				if (hh > 0.0 && hh < lv.x) {
					float ci = floor(hh);
					bool topf = hh > lv.x - 0.45;
					float dn = textureLod(misc, atlas_uv(normalize(u + sun * 0.02)), 1.0).r;
					float nl = dot(u, sun);
					float day = smoothstep(-0.15, 0.3, nl);
					vec3 sunc = sun_col(nl) * 1.04;
					float l = clamp(0.62 + ci * 0.1 + (lv.y - dn) * 0.7 + (topf ? 0.14 : 0.0), 0.3, 1.15);
					vec3 bc = cloud.rgb * (sunc * l * day + haze * 0.36 * (0.55 + 0.6 * day));
					bc *= 0.96 + 0.08 * block_rand(floor(vec3(u * CL_N)));
					float fg = 1.0 - exp(-t * 0.9 * air);
					bc = mix(bc, mix(dusk, haze, smoothstep(0.1, 0.55, nl)) * day, fg * 0.7);
					float nearf = smoothstep(0.003, 0.02, t);
					float a = (1.0 - exp(-st / CL_BLK * mix(0.9, 3.2, smoothstep(0.1, 0.5, lv.y)))) * nearf;
					cc += bc * a * acc; acc *= 1.0 - a;
				}
				t += st;
			}
			col = col * acc + cc;
		}
	}
	col = col / (1.0 + col * 0.16) * 1.1;
	COLOR = vec4(col, 1.0);
}
