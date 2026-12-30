shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, ambient_light_disabled, fog_disabled;
// One voxel model standing in a place seen from anywhere: stations, bases and
// giant ships round the ship you fly in (src/art/place_view.gd). The mesh is a
// box as big as the model; each pixel's ray is walked through its volume atlas
// from voxel to voxel, and what it hits writes its own depth, so models that
// reach into each other are right.
//
// These models are drawn for the camera high above, in big blocks. Close by,
// every block is cut into 8 x 8 small ones: hull plates with seams, bolts,
// vents and hatches, and frames round the windows (small()).

#include "res://shaders/ship_pattern.gdshaderinc"

uniform sampler2D atlas : filter_nearest;
uniform ivec3 size = ivec3(1);                  // voxels: along, across, up
uniform int cols = 1;                           // tiles of size.xy laid out in rows, the slice at height z in tile first + z
uniform int first = 1;
uniform int li = 0;
uniform sampler2D palette : filter_nearest;
uniform sampler2D tints : filter_nearest;
uniform sampler2D coats : filter_nearest;
uniform vec3 eye = vec3(0.0);                   // the camera, in the place
uniform vec3 sun = vec3(-0.55, 0.58, -0.6);     // toward the sun
uniform vec3 sun_col = vec3(1.45, 1.36, 1.20);
uniform vec3 sky_col = vec3(0.20, 0.25, 0.34);  // from above
uniform vec3 low_col = vec3(0.10, 0.13, 0.20);  // off the planet below
uniform float pa = 0.002;                       // how much one picture point sees, at 1 away
uniform vec4 lamp_at[8];                        // place, and how far it reaches
uniform vec4 lamp_col[8];
uniform int lamps = 0;
uniform float glow = 0.62;                       // how brightly windows and lamps burn
uniform float dark = 0.0;                       // 0..1: under the roof of a dock, no sun

varying vec3 at;                                // on the box, voxels (along, up, across)
varying flat vec3 from;                         // the camera there
varying vec3 where;

void vertex() {
	at = VERTEX * vec3(size.xzy);
	VERTEX = at;
	from = (inverse(MODEL_MATRIX) * vec4(eye, 1.0)).xyz;
	where = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
}

int vox(ivec3 c) {
	if (any(lessThan(c, ivec3(0))) || any(greaterThanEqual(c, size))) return 0;
	int i = first + c.z;
	vec4 d = texelFetch(atlas, ivec2((i % cols) * size.x + c.x, (i / cols) * size.y + c.y), 0);
	int m = d.a > 0.5 ? int(d.r * 255.0 + 0.5) : 0;
	return m == 238 || m == 239 ? 0 : m;
}

float full(ivec3 c) {
	return vox(c) > 0 ? 1.0 : 0.0;
}

// How solid it is at a point, blended between the middles of the voxels round
// it: half solid is where a flat wall stands, and a slope of big steps comes
// out as a slope of small ones.
float dense(vec3 p) {
	vec3 q = p - 0.5;
	ivec3 b = ivec3(floor(q));
	vec3 f = q - vec3(b);
	vec4 lo = vec4(full(b), full(b + ivec3(1, 0, 0)), full(b + ivec3(0, 1, 0)), full(b + ivec3(1, 1, 0)));
	vec4 hi = vec4(full(b + ivec3(0, 0, 1)), full(b + ivec3(1, 0, 1)), full(b + ivec3(0, 1, 1)), full(b + ivec3(1, 1, 1)));
	vec4 z = mix(lo, hi, f.z);
	return mix(mix(z.x, z.y, f.x), mix(z.z, z.w, f.x), f.y);
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// A plate of the hull in small blocks. q: where on the face, in voxels; s: the
// small block (8 to a voxel); top: a roof. Gives how light it is, and in y how
// much of it is bare dark metal.
vec2 small(vec2 q, float side, bool top) {
	vec2 s = floor(q * 8.0);
	// plates of 3 x 2 voxels, every row shifted
	float row = floor(s.y / 16.0);
	float off = floor(hash(vec3(row, side, 3.0)) * 3.0) * 8.0;
	vec2 pl = vec2(floor((s.x + off) / 24.0), row);
	vec2 in_ = vec2(mod(s.x + off, 24.0), mod(s.y, 16.0));
	float r = hash(vec3(pl, side));
	float r2 = hash(vec3(pl, side + 7.0));
	vec2 v = vec2(0.93 + 0.14 * r, 0.0);
	if (in_.x < 1.0 || in_.y < 1.0) return vec2(0.62, 0.35);                      // the seam
	if (in_.x < 2.0 || in_.y > 14.0) v.x *= 1.10;                                // its lit edge
	if (in_.x > 22.0 || in_.y < 2.0) v.x *= 0.88;
	vec2 b = min(in_ - 1.0, vec2(23.0, 15.0) - in_);
	if (b.x > 0.5 && b.x < 1.5 && b.y > 0.5 && b.y < 1.5) return vec2(0.70, 0.3);  // bolts in the corners
	if (r2 < 0.10) {                                                             // slats of a vent
		if (in_.x > 5.0 && in_.x < 19.0 && in_.y > 4.0 && in_.y < 12.0) return mod(in_.y, 2.0) < 1.0 ? vec2(0.42, 0.6) : vec2(1.02, 0.2);
	} else if (r2 < 0.19) {                                                      // a hatch
		vec2 h = abs(in_ - vec2(12.0, 8.0));
		float e = max(h.x - 5.0, h.y - 4.0);
		if (e > -0.6 && e < 0.6) return vec2(0.55, 0.4);
		if (e < 0.0 && h.y < 0.8 && h.x < 2.5) return vec2(1.25, 0.4);
	} else if (r2 < 0.27) {                                                      // a pipe across
		float y = in_.y - 6.0;
		if (y >= 0.0 && y < 3.0) return y < 1.0 ? vec2(0.55, 0.4) : (y < 2.0 ? vec2(0.95, 0.4) : vec2(1.3, 0.4));
	} else if (r2 < 0.36) {                                                      // a raised plate on it
		vec2 h = abs(in_ - vec2(12.0, 8.0));
		float e = max(h.x - 8.0, h.y - 5.0);
		if (e < 0.0) v.x *= in_.y > 11.0 || in_.x < 5.0 ? 1.14 : 1.05;
		else if (e < 1.0) v.x *= 0.74;
	}
	return v;
}

void fragment() {
	vec3 o = from.xzy;                          // voxel axes: along, across, up
	vec3 r = normalize(at.xzy - o);
	r = mix(r, vec3(1e-5), lessThan(abs(r), vec3(1e-5)));
	vec3 iv = 1.0 / r;
	vec3 a = -o * iv;
	vec3 b = (vec3(size) - o) * iv;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float t0 = max(max(lo.x, lo.y), max(lo.z, 0.0));
	float t1 = min(min(hi.x, hi.y), hi.z);
	if (t1 <= t0) discard;
	vec3 p = o + r * (t0 + 1e-3);
	ivec3 c = clamp(ivec3(floor(p)), ivec3(0), size - 1);
	vec3 stp = sign(r);
	vec3 del = abs(iv);
	vec3 nxt = ((vec3(c) + max(stp, 0.0)) - o) * iv;
	vec3 n = lo.x >= t0 - 1e-4 ? vec3(-stp.x, 0.0, 0.0) : lo.y >= t0 - 1e-4 ? vec3(0.0, -stp.y, 0.0) : vec3(0.0, 0.0, -stp.z);
	float t = t0;
	int m = 0;
	mat3 out3 = mat3(MODEL_MATRIX);
	float unit = length(out3[0]);                // of the place, to a voxel
	bool cut = false;                            // it is one of the small steps that is hit
	float again = -1.0;                          // no second look at what was looked at up to here
	for (int i = 0; i < 700; i++) {
		m = vox(c);
		if (m > 0 && t > again) {
			if (1.0 / max((t + 0.5) * pa, 1e-5) < 7.0) break;       // too far off for small steps (t is in voxels)
			// back a little, and in small steps to where it is half solid
			float a0 = max(t - 1.2, t0);
			vec3 p4 = (o + r * (a0 + 1e-4)) * 4.0;
			vec3 c4 = floor(p4);
			vec3 n4 = (c4 + max(stp, 0.0) - o * 4.0) * iv * 0.25;
			vec3 d4 = del * 0.25;
			float tt = a0;
			vec3 nn = n;
			for (int j = 0; j < 40; j++) {
				if (dense((c4 + 0.5) * 0.25) > 0.499) { cut = true; break; }
				if (n4.x < n4.y && n4.x < n4.z) { tt = n4.x; n4.x += d4.x; c4.x += stp.x; nn = vec3(-stp.x, 0.0, 0.0); }
				else if (n4.y < n4.z) { tt = n4.y; n4.y += d4.y; c4.y += stp.y; nn = vec3(0.0, -stp.y, 0.0); }
				else { tt = n4.z; n4.z += d4.z; c4.z += stp.z; nn = vec3(0.0, 0.0, -stp.z); }
				if (tt > t + 3.0) break;
			}
			if (cut) {
				t = tt;
				n = nn;
				ivec3 c5 = ivec3(floor((c4 + 0.5) * 0.25));
				int m5 = vox(c5);
				if (m5 > 0) { m = m5; c = c5; }
				break;
			}
			again = tt - 0.3;
		}
		if (nxt.x < nxt.y && nxt.x < nxt.z) { t = nxt.x; nxt.x += del.x; c.x += int(stp.x); n = vec3(-stp.x, 0.0, 0.0); }
		else if (nxt.y < nxt.z) { t = nxt.y; nxt.y += del.y; c.y += int(stp.y); n = vec3(0.0, -stp.y, 0.0); }
		else { t = nxt.z; nxt.z += del.z; c.z += int(stp.z); n = vec3(0.0, 0.0, -stp.z); }
		if (t > t1) break;
	}
	if (m == 0 || t > t1) discard;
	vec3 hit = o + r * t;
	vec3 wp = (MODEL_MATRIX * vec4(hit.xzy, 1.0)).xyz;
	float big = unit / max(distance(wp, eye) * pa, 1e-4);        // picture points to a voxel

	// shade in the corners: the voxels round this face, blended across it
	ivec3 front = c + ivec3(round(n));
	ivec3 u = abs(n.x) > 0.5 ? ivec3(0, 1, 0) : ivec3(1, 0, 0);
	ivec3 w = abs(n.z) > 0.5 ? ivec3(0, 1, 0) : ivec3(0, 0, 1);
	vec2 q = vec2(dot(hit, vec3(u)), dot(hit, vec3(w)));
	vec2 f = clamp(q - vec2(dot(vec3(c), vec3(u)), dot(vec3(c), vec3(w))), 0.0, 1.0);
	float e0 = full(front - u), e1 = full(front + u), e2 = full(front - w), e3 = full(front + w);
	float k00 = max(full(front - u - w), e0 * e2), k10 = max(full(front + u - w), e1 * e2);
	float k01 = max(full(front - u + w), e0 * e3), k11 = max(full(front + u + w), e1 * e3);
	float ao = 1.0 - 0.22 * mix(mix(e0 + e2 + k00, e1 + e2 + k10, f.x), mix(e0 + e3 + k01, e1 + e3 + k11, f.x), f.y);
	vec2 g = min(f, 1.0 - f);
	float edge = 0.0;
	if (full(c + (f.x < 0.5 ? -u : u)) < 0.5) edge = max(edge, 1.0 - step(0.125, g.x));
	if (full(c + (f.y < 0.5 ? -w : w)) < 0.5) edge = max(edge, 1.0 - step(0.125, g.y));
	vec3 nm = n;
	float flat_ = 1.0;
	if (cut) {
		vec3 way_ = vec3(dense(hit + vec3(1.0, 0.0, 0.0)) - dense(hit - vec3(1.0, 0.0, 0.0)), dense(hit + vec3(0.0, 1.0, 0.0)) - dense(hit - vec3(0.0, 1.0, 0.0)), dense(hit + vec3(0.0, 0.0, 1.0)) - dense(hit - vec3(0.0, 0.0, 1.0)));
		if (dot(way_, way_) > 0.05) {
			vec3 slope = -normalize(way_);
			flat_ = smoothstep(0.90, 0.99, dot(slope, n));
			nm = normalize(mix(n, slope, 0.6));
		}
		ao = 1.0 - 0.45 * dense(hit + n * 0.9 + 0.001);
		edge = 0.0;
	}
	if (big < 5.0) {
		// far off, the faces of single blocks would flicker: how the hull lies round here
		vec3 away = vec3(0.0);
		for (int i = 0; i < 14; i++) {
			vec3 k = i < 6 ? vec3(i / 2 == 0 ? 1.0 : 0.0, i / 2 == 1 ? 1.0 : 0.0, i / 2 == 2 ? 1.0 : 0.0) * (i % 2 == 0 ? 2.0 : -2.0)
				: vec3(i % 2 == 0 ? 1.0 : -1.0, (i / 2) % 2 == 0 ? 1.0 : -1.0, i < 10 ? 1.0 : -1.0) * 2.0;
			away -= k * full(c + ivec3(k));
		}
		if (dot(away, away) > 0.5) nm = normalize(mix(n, normalize(away), 0.8 * (1.0 - smoothstep(2.0, 5.0, big))));
	}
	vec3 nv = normalize(out3 * nm.xzy);

	// the colour, as voxel.gdshader has it
	int tl = li;
	bool person = false;
	int book = 0;
	if (m >= 192 && m < 224) {
		float cn = (first == 4 ? texelFetch(atlas, ivec2(3, 0), 0).r : texelFetch(atlas, ivec2(0), 0).a) * 255.0;     // 4: a packed atlas (art/packed_tex.gd)
		if (cn < 128.0) book = int(cn + 0.5) * 2;
	}
	vec4 row = texelFetch(palette, ivec2(m, book + 1), 0);
	float emit = row.r * 4.0;
	float metal = row.g;
	vec3 albedo = texelFetch(palette, ivec2(m, book), 0).rgb;
	if (m >= 240) {
		albedo = texelFetch(tints, ivec2(tl, 0), 0).rgb;
		float lum = dot(albedo, vec3(0.3, 0.55, 0.15));
		albedo = clamp(mix(vec3(lum), albedo, 1.8), 0.0, 1.0);
		emit = (m == 241 || m == 244) ? 0.4 : (m == 243 ? 0.8 : 0.1);
		metal = 0.5;
	} else if (m == 3 || m == 4) {
		if (person) albedo = texelFetch(tints, ivec2(tl % 64, m == 4 ? 4 : 3), 0).rgb;
		else if (tl % 64 >= 48) albedo = texelFetch(tints, ivec2(tl % 64, m == 4 ? 1 : 0), 0).rgb;
	}
	if (!person && tl % 64 >= 48 && m < 240) {
		vec4 paint = texelFetch(tints, ivec2(tl % 64, 0), 0);
		if (paint.a < 0.998) {                  // a painted ship: the whole hull
			vec4 coat = texelFetch(coats, ivec2(m, 254 - int(paint.a * 255.0 + 0.5)), 0);
			if (coat.r > 0.1) {
				vec4 second = texelFetch(tints, ivec2(tl % 64, 1), 0);
				int pat = 255 - int(second.a * 255.0 + 0.5);
				if (coat.r > 0.6) paint = second;
				if (pat > 0) {                      // a rare colourway
					bool rim = false;
					if (pat == 4 || pat == 5) {
						// top edges that stand clear by a few voxels
						if (full(c + ivec3(0, 0, 1)) < 0.5) for (int i = 0; i < 4; i++) {
							ivec3 b = c + ivec3(i < 2 ? i * 2 - 1 : 0, i < 2 ? 0 : i * 2 - 5, 0);
							rim = rim || full(b) + full(b - ivec3(0, 0, 1)) + full(b - ivec3(0, 0, 3)) < 0.5;
						}
					}
					paint.rgb = ship_pattern(pat, tints, tl % 64, vec3(c) + 0.5, vec3(size), coat.r > 0.6, rim, 1.0 / max(big, 0.01), paint.rgb);
				}
				float s = coat.g * 255.0 / 128.0;
				albedo = mix(texelFetch(palette, ivec2(m, book), 0).rgb, mix(paint.rgb * min(s, 1.0), vec3(1.0), max(s - 1.0, 0.0) * 0.5), coat.b);
				metal = mix(metal, pat == 8 ? 0.75 : 0.15, coat.b);
			}
		}
	}
	albedo *= 0.95 + 0.10 * hash(vec3(c) + 0.5);
	// not everyone is in: windows burn each at their own strength, some are out
	emit *= glow * mix(1.0, 0.25 + 1.0 * hash(floor(vec3(c) / 3.0) + 4.0), step(0.3, emit) * (m < 240 ? 1.0 : 0.0));
	// close by: small blocks
	float near = smoothstep(5.0, 12.0, big);
	if (near > 0.0) {
		vec2 s8 = floor(f * 8.0);
		float fine = 1.0;
		if (emit < 0.05) {
			vec2 sm = small(q, dot(n, vec3(1.0, 2.0, 3.0)) + floor(dot(vec3(c), abs(n))), n.z > 0.5);
			fine = sm.x;
			albedo = mix(albedo, vec3(dot(albedo, vec3(0.33))) * 0.8, sm.y * near * flat_);
			fine *= 0.97 + 0.06 * hash(vec3(floor(q * 8.0), 9.0));
		} else if (m < 240 && abs(n.z) < 0.5) {
			// a window: a frame where it ends, a bar across, some darker inside
			bool rim = (e0 < 0.5 && s8.x < 0.5 && vox(c - u) != m) || (s8.x > 6.5 && vox(c + u) != m) || (s8.y > 6.5 && vox(c + w) != m) || (s8.y < 0.5 && vox(c - w) != m);
			if (rim) { fine = 0.25; emit *= mix(1.0, 0.1, near); }
			else if (abs(s8.x - 3.5) < 0.6 && hash(vec3(c) + 2.0) > 0.4) { fine = 0.6; emit *= mix(1.0, 0.45, near); }
			else emit *= mix(1.0, 0.75 + 0.5 * hash(vec3(vec2(c.xy) * 8.0 + s8, float(c.z) + 1.0)), near);
		}
		albedo *= mix(1.0, fine, near * (emit < 0.05 ? flat_ : 1.0));
	}

	// light: the sun with a cast shadow, the sky, the planet below, the place's own lamps
	float key = max(dot(nv, sun), 0.0) * (1.0 - dark);
	float shade = 1.0;
	if (key > 0.0) {
		vec3 to = normalize((transpose(out3) * sun).xzy);
		vec3 s = hit + n * 0.6 + to * 0.4;
		for (int i = 0; i < 30; i++) {
			s += to * (0.8 + 0.09 * float(i));
			if (any(lessThan(s, vec3(0.0))) || any(greaterThan(s, vec3(size)))) break;
			if (vox(ivec3(floor(s))) > 0) { shade = mix(0.12, 0.6, float(i) / 30.0); break; }
		}
	}
	vec3 view = normalize(eye - wp);
	vec3 light = mix(low_col, sky_col, nv.y * 0.5 + 0.5) * ao + sun_col * key * shade * mix(1.0, ao, 0.5);
	for (int i = 0; i < lamps; i++) {
		vec3 d = lamp_at[i].xyz - wp;
		float k = max(1.0 - length(d) / lamp_at[i].w, 0.0);
		light += lamp_col[i].rgb * k * k * (0.35 + 0.65 * max(dot(nv, normalize(d)), 0.0)) * ao;
	}
	vec3 col = albedo * light;
	vec3 h = normalize(sun + view);
	col += sun_col * (0.05 + metal * 0.5) * pow(max(dot(nv, h), 0.0), mix(14.0, 34.0, metal)) * shade * (1.0 - dark);
	col += metal * mix(low_col, sky_col, smoothstep(-0.2, 0.9, reflect(-view, nv).y)) * 0.4 * ao;
	col += (albedo * 0.4 + 0.02) * edge * (0.15 + 0.85 * key * shade) * smoothstep(3.0, 7.0, big);
	col += albedo * emit;
	col = col / (1.0 + max(max(col.r, max(col.g, col.b)) - 0.85, 0.0) * 0.55);
	ALBEDO = col;
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	DEPTH = clip.z / clip.w * 0.5 + 0.5;
}
