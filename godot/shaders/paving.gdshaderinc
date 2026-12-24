// The ground of the capitals: a paving of its own for each city
// (src/planets/city_paving.gd says which). Included by terrain_gen.gdshader,
// after its noise. pave() gives the material at a design unit `p` (16 to a
// tile) and how far the stone stands off the deck (h, voxels). `fine` is the
// second pattern of the same city: raised terraces, plazas, station platforms.
// Materials are rows of voxlib.MATERIALS.

// Never use rows 7 and 8 here: a wall below them is drawn as a steel kerb.
// Only the city's own pattern is compiled: PAVING is its number, 0 for the plain
// deck (terrain.gd makes a shader per number, tools/paving_sheet.gd too).
#ifndef PAVING
#define PAVING 0
#endif

// plain slabs in rows, each row pushed along by `push` of a slab: for the
// finer pattern of most cities. Three tones and the joint between them.
int slabs(vec2 p, vec2 size, float push, float gap, ivec4 m, out float h) {
	float row = floor(p.y / size.y);
	float x = p.x / size.x + row * push;
	vec2 f = vec2(fract(x) * size.x, p.y - row * size.y);
	h = 0.0;
	if (f.x < gap || f.y < gap) { h = -0.5; return m.w; }
	float t = h21(vec2(floor(x), row) + 71.0);
	return t > 0.7 ? m.x : (t > 0.28 ? m.y : m.z);
}

vec2 turned(vec2 p) { return vec2(p.x + p.y, p.y - p.x) * 0.70710678; }

// how far a point is from the nearest joint of a field of odd-shaped cells,
// and which cell it is in
float cells(vec2 g, float odd, out vec2 id) {
	vec2 gi = floor(g);
	vec2 r0 = vec2(0.0);
	float d1 = 1e5;
	id = gi;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 c = gi + vec2(float(i), float(j));
		vec2 r = c + 0.5 + (vec2(h21(c + 1.0), h21(c + 47.0)) - 0.5) * odd - g;
		if (dot(r, r) < d1) { d1 = dot(r, r); r0 = r; id = c; }
	}
	float e = 1e5;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 c = id + vec2(float(i), float(j));
		vec2 r = c + 0.5 + (vec2(h21(c + 1.0), h21(c + 47.0)) - 0.5) * odd - g;
		if (dot(r0 - r, r0 - r) > 1e-5) e = min(e, dot(0.5 * (r0 + r), normalize(r - r0)));
	}
	return e;
}

#if PAVING == 1
// fans: rows of overlapping scales, each filled with arcs of small cobbles
int pave_fans(vec2 p, bool fine, out float h) {
	h = 0.0;
	if (fine) {                                  // long flags in a herringbone of two tones
		vec2 q = p / 8.0;
		vec2 c = floor(q);
		float k = mod(c.x - c.y, 4.0);
		vec2 o = k < 2.0 ? vec2(c.x - k, c.y) : vec2(c.x, c.y - (3.0 - k));
		bool lying = k < 2.0;
		vec2 f = (q - o) / (lying ? vec2(2.0, 1.0) : vec2(1.0, 2.0));
		vec2 e = min(f, 1.0 - f) * (lying ? vec2(16.0, 8.0) : vec2(8.0, 16.0));
		if (min(e.x, e.y) < 0.5) { h = -0.5; return 118; }
		return h21(o + 9.0) > 0.86 ? 60 : (lying ? 128 : 129);
	}
	float r = 40.0;                              // a scale is five tiles across
	float row = floor(p.y / (r * 0.5));
	vec2 best = vec2(0.0);
	float d = 1e5;
	for (int i = 2; i >= -1; i--) {              // the one nearest the camera lies on top
		float ry = row + float(i);
		float ox = mod(ry, 2.0) * r;
		vec2 c = vec2((floor((p.x - ox) / (2.0 * r)) + 0.5) * 2.0 * r + ox, ry * r * 0.5);
		if (length(p - c) < r && p.y <= c.y) { d = length(p - c); best = c; break; }
	}
	if (d > 1e4) return 118;
	float ring = floor(d / 5.0);
	float a = atan(p.y - best.y, p.x - best.x);
	float n = max(1.0, floor(3.14159 * (ring + 0.5) * 5.0 / 5.6));
	float s = -a / 3.14159 * n + mod(ring, 2.0) * 0.5;
	vec2 f = vec2(fract(s), fract(d / 5.0));
	if (f.x < 0.13 || f.y < 0.15) { h = -0.5; return 118; }
	float t = h21(vec2(floor(s), ring) + best * 0.37);
	if (ring > 6.5) return t > 0.6 ? 209 : (t > 0.2 ? 44 : 90);    // a rim of blue stone round each fan
	return t > 0.8 ? 60 : (t > 0.42 ? 128 : (t > 0.12 ? 129 : 119));
}
#define PAVE pave_fans
#elif PAVING == 2
int pave_basalt(vec2 p, bool fine, out float h) {
	h = 0.0;
	if (fine) {                                  // cast iron plates, copper let into the joints
		vec2 c = floor(p / 24.0);
		vec2 f = fract(p / 24.0) * 24.0;
		vec2 e = min(f, 24.0 - f);
		if (min(e.x, e.y) < 0.5) return 22;
		if (min(e.x, e.y) < 1.5) { h = -0.5; return 101; }
		vec2 st = fract(p / 6.0) - 0.5;
		bool up = mod(floor(p.x / 6.0) + floor(p.y / 6.0), 2.0) < 0.5;
		if (abs(up ? st.x + st.y : st.x - st.y) < 0.13 && abs(st.x) < 0.3) { h = 0.5; return 5; }
		return h21(c + 3.0) > 0.5 ? 77 : 79;
	}
	float s = 13.0;                              // middle to a flat side
	vec2 g = vec2(2.0 * s, 2.0 * s * 1.7320508);
	vec2 c1 = (floor(p / g) + 0.5) * g;
	vec2 c2 = (floor((p - g * 0.5) / g) + 1.0) * g;
	vec2 c = length(p - c1) < length(p - c2) ? c1 : c2;
	vec2 q = abs(p - c);
	float in_d = s - max(q.x, q.x * 0.5 + q.y * 0.8660254);
	vec2 id = floor(c / s + 0.5);
	float heat = vnoise(p * 0.011 + 5.0) + (vnoise(p * 0.05 + 61.0) - 0.5) * 0.3;
	if (in_d < 0.9) {
		h = -1.0;
		return heat > 0.8 ? 156 : (heat > 0.7 ? 49 : (heat > 0.63 ? 159 : 95));
	}
	float t = h21(id + 2.0);
	h = t > 0.7 ? 0.5 : 0.0;
	if (in_d < 2.0) return t > 0.55 ? 76 : 135;  // the worn edge of each stone
	return t > 0.72 ? 38 : (t > 0.4 ? 135 : (t > 0.16 ? 137 : 77));
}
#define PAVE pave_basalt
#elif PAVING == 3
int pave_facets(vec2 p, bool fine, out float h) {
	h = 0.0;
	float s = fine ? 14.0 : 36.0;
	vec2 q = vec2(p.x / s - p.y / (s * 1.7320508), p.y / (s * 0.8660254));
	vec2 c = floor(q);
	vec2 f = q - c;
	bool up = f.x + f.y < 1.0;
	vec3 b = up ? vec3(f.x, f.y, 1.0 - f.x - f.y) : vec3(1.0 - f.x, 1.0 - f.y, f.x + f.y - 1.0);
	float e = min(b.x, min(b.y, b.z)) * s * 0.866;
	float t = h21(c * 1.3 + (up ? 0.0 : 57.0));
	if (fine) {
		if (e < 0.6) { h = -0.5; return 177; }
		return t > 0.75 ? 102 : (up ? 176 : 90);
	}
	if (e < 0.7) return 102;                     // a bright cut edge
	// each stone is cut in three faces that meet in its middle
	int face = b.x < b.y ? (b.x < b.z ? 0 : 2) : (b.y < b.z ? 1 : 2);
	h = e > 6.0 ? 0.5 : 0.0;
	if (t > 0.97) return face == 0 ? 173 : (face == 1 ? 96 : 169);
	if (t > 0.78) return face == 0 ? 96 : (face == 1 ? 171 : 170);
	if (t > 0.4) return face == 0 ? 176 : (face == 1 ? 177 : 90);
	return face == 0 ? 90 : (face == 1 ? 192 : 91);
}
#define PAVE pave_facets
#elif PAVING == 4
int pave_flags(vec2 p, bool fine, out float h) {
	h = 0.0;
	float snow = vnoise(p * 0.02 + 31.0) * 0.6 + vnoise(p * 0.07 + 11.0) * 0.28 + vnoise(p * 0.35) * 0.12;
	if (fine) {                                  // sawn slate, swept clean
		float row = floor(p.y / 10.0);
		float x = p.x / 26.0 + h21(vec2(row, 4.0));
		vec2 f = vec2(fract(x) * 26.0, fract(p.y / 10.0) * 10.0);
		if (f.x < 0.8 || f.y < 0.8) { h = -0.5; return 201; }
		float t = h21(vec2(floor(x), row) + 8.0);
		return t > 0.7 ? 209 : (t > 0.3 ? 194 : 180);
	}
	float cell = 24.0;
	vec2 g = p / cell;
	vec2 gi = floor(g);
	vec2 near_c = vec2(0.0), near_r = vec2(0.0);
	float d1 = 1e5;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 c = gi + vec2(float(i), float(j));
		vec2 r = c + 0.5 + (vec2(h21(c + 1.0), h21(c + 47.0)) - 0.5) * 0.74 - g;
		if (dot(r, r) < d1) { d1 = dot(r, r); near_r = r; near_c = c; }
	}
	float e = 1e5;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 c = near_c + vec2(float(i), float(j));
		vec2 r = c + 0.5 + (vec2(h21(c + 1.0), h21(c + 47.0)) - 0.5) * 0.74 - g;
		if (dot(near_r - r, near_r - r) > 1e-5) e = min(e, dot(0.5 * (near_r + r), normalize(r - near_r)));
	}
	e = e * cell + (vnoise(p * 0.5) - 0.5) * 1.0;
	if (e < 1.5) {
		h = -0.5;
		return snow > 0.6 ? 168 : (vnoise(p * 0.12 + 3.0) > 0.45 ? 146 : 201);
	}
	if (snow > 0.78) { h = 0.5; return snow > 0.8 ? 167 : 168; }      // a drift nobody has swept
	float t = h21(near_c + 23.0);
		return t > 0.8 ? 208 : (t > 0.5 ? 209 : (t > 0.2 ? 178 : 194));
}
#define PAVE pave_flags
#elif PAVING == 5
// Anvilgate: forge plates laid cornerwise, riveted, some still blue from the heat
int pave_iron(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(12.0), 0.0, 0.8, ivec4(77, 79, 56, 95), h);
	h = 0.0;
	vec2 q = turned(p) / 34.0;
	vec2 f = fract(q) * 34.0;
	vec2 e = min(f, 34.0 - f);
	float in_d = min(e.x, e.y);
	if (in_d < 0.8) { h = -0.5; return 95; }
	float t = h21(floor(q) + 6.0);
	if (in_d < 5.0) {
		h = 0.5;
		vec2 r = abs(fract(f / 8.5) - 0.5) * 8.5;
		if (in_d > 1.8 && in_d < 4.0 && min(r.x, r.y) < 1.0) return 107;
		return t > 0.88 ? 55 : 5;
	}
	if (t > 0.88) return 205;
	if (t > 0.74) return length(f - 17.0) < 9.0 + vnoise(p * 0.2) * 4.0 ? 102 : 77;
	return t > 0.3 ? 77 : 79;
}
#define PAVE pave_iron
#elif PAVING == 6
// Last Light: a cloister floor, eight-sided black stones and small gold ones
int pave_cloister(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(20.0, 10.0), 0.5, 0.7, ivec4(180, 179, 171, 95), h);
	h = 0.0;
	float s = 30.0;
	vec2 c = floor(p / s);
	vec2 q = abs(p - (c + 0.5) * s);
	float oct = min(s * 0.5 - max(q.x, q.y), s * 0.7 - (q.x + q.y));
	if (abs(s * 0.7 - (q.x + q.y)) < 0.7 || (oct > 0.0 && oct < 0.7)) { h = -0.5; return 95; }
	if (oct < 0.0) {
		vec2 k = s * 0.5 - q;
		return k.x + k.y < 3.6 ? 62 : 68;
	}
	float t = h21(c + 12.0);
	if (oct > 3.0 && oct < 4.2) return 177;
	return t > 0.75 ? 179 : (t > 0.35 ? 192 : 94);
}
#define PAVE pave_cloister
#elif PAVING == 7
// Concordia: marble, navy eight-pointed stars set in cream
int pave_star(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(32.0), 0.0, 0.7, ivec4(209, 194, 90, 62), h);
	h = 0.0;
	float s = 64.0;
	vec2 c = floor(p / s);
	vec2 q = abs(p - (c + 0.5) * s);
	float sq = 14.0 - max(q.x, q.y);
	float di = 14.0 - (q.x + q.y) * 0.70710678;
	float d = max(sq, di);
	if (abs(d) < 0.6) return 61;
	if (d > 0.0) return min(sq, di) > 0.0 ? 91 : 90;
	vec2 g = s * 0.5 - q;
	if (g.x + g.y < 9.0) return g.x + g.y < 8.0 ? 90 : 61;
	if (min(g.x, g.y) < 0.6 || min(q.x, q.y) < 0.6) { h = -0.5; return 118; }
	float t = vnoise(p * 0.05 + c * 9.0) + (vnoise(p * vec2(0.3, 0.08)) - 0.5) * 0.25;
	return abs(t - 0.5) < 0.014 ? 119 : (h21(c * 2.0 + step(c * s + s * 0.5, p) + 4.0) > 0.5 ? 129 : 128);
}
#define PAVE pave_star
#elif PAVING == 8
// Port Mercato: little black and white stones in waves, as on old sea fronts
int pave_waves(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(8.0), 0.0, 0.8, ivec4(206, 43, 207, 192), h);
	h = 0.0;
	vec2 b = floor(p / 4.0);
	vec2 f = fract(p / 4.0);
	if (f.x < 0.18 || f.y < 0.18) h = -0.5;
	vec2 m = (b + 0.5) * 4.0;
	float w = fract((m.y + sin(m.x * 0.0981748) * 15.0) / 44.0);
	float t = h21(b + 3.0);
	bool pale = w > 0.44;
	if (h < 0.0) return pale ? 118 : 192;
	return pale ? (t > 0.94 ? 60 : (t > 0.55 ? 129 : 119)) : (t > 0.6 ? 206 : (t > 0.25 ? 201 : 207));
}
#define PAVE pave_waves
#elif PAVING == 9
// Bankside: a basket weave of green marble with brass let into it
int pave_weave(vec2 p, bool fine, out float h) {
	if (fine) return slabs(turned(p), vec2(22.0), 0.0, 0.7, ivec4(197, 198, 202, 62), h);
	h = 0.0;
	float s = 30.0;
	vec2 c = floor(p / s);
	vec2 f = p - c * s;
	bool lying = mod(c.x + c.y, 2.0) < 0.5;
	vec2 q = lying ? f : f.yx;
	vec2 e = min(f, s - f);
	if (e.x + e.y < 4.0) return 62;
	float strip = floor(q.y / 10.0);
	if (min(e.x, e.y) < 0.6 || q.y - strip * 10.0 < 0.8) { h = -0.5; return 207; }
	float t = h21(c * 3.0 + strip);
	if (abs(vnoise(p * 0.07 + t * 40.0) - 0.5) < 0.018) return 43;
	return t > 0.8 ? 87 : (t > 0.4 ? 198 : (lying ? 206 : 197));
}
#define PAVE pave_weave
#elif PAVING == 10
// Bannerhold: the Clans' chevrons, red stone between iron grey
int pave_chevron(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(24.0, 12.0), 0.5, 0.9, ivec4(78, 6, 79, 95), h);
	h = 0.0;
	float w = 48.0;
	float x = mod(p.x, w);
	float v = p.y - abs(x - w * 0.5) * 0.75;
	float band = floor(v / 13.0);
	float f = v - band * 13.0;
	bool left = x < w * 0.5;
	if (f < 1.0 || abs(x - w * 0.5) < 0.5 || x < 0.6) { h = -0.5; return 95; }
	float t = h21(vec2(floor(p.x / w) * 2.0 + (left ? 0.0 : 1.0), band) + 5.0);
	if (mod(band, 4.0) < 0.5) return t > 0.8 ? 55 : 205;
	return t > 0.7 ? 118 : (t > 0.35 ? 116 : 114);
}
#define PAVE pave_chevron
#elif PAVING == 11
// Ashport: burnt setts in rows, a course on end every so often
int pave_setts(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(36.0, 18.0), 0.5, 0.9, ivec4(135, 38, 104, 101), h);
	float k = 42.0;
	float y = mod(p.y, k);
	float n = floor(p.y / k);
	if (y < 10.0) return slabs(vec2(p.x, y + n * 10.0), vec2(5.0, 10.0), 0.0, 0.8, ivec4(137, 101, 104, 95), h);
	vec2 q = vec2(p.x, y - 10.0 + n * 32.0);
	int m = slabs(q, vec2(13.0, 6.4), 0.5, 0.8, ivec4(69, 105, 212, 101), h);
	return m != 101 && vnoise(p * 0.03 + 8.0) + vnoise(p * 0.3) * 0.2 > 0.78 ? 104 : m;
}
#define PAVE pave_setts
#elif PAVING == 12
// Grindhollow: the round cores the drills bring up, sawn and set in grit
int pave_cores(vec2 p, bool fine, out float h) {
	if (fine) return slabs(turned(p), vec2(16.0), 0.0, 0.8, ivec4(68, 66, 6, 9), h);
	vec2 g = vec2(26.0, 45.0);
	vec2 c1 = (floor(p / g) + 0.5) * g;
	vec2 c2 = (floor((p - g * 0.5) / g) + 1.0) * g;
	vec2 c = length(p - c1) < length(p - c2) ? c1 : c2;
	float t = h21(floor(c) + 9.0);
	float d = length(p - c) / (12.0 - t * 1.5);
	h = 0.0;
	if (d > 1.0) {
		h = h21(floor(p)) > 0.8 ? 0.0 : -0.5;
		return h21(floor(p / 1.5)) > 0.75 ? 34 : 213;
	}
	h = 0.5;
	if (d > 0.86) return 35;
	float r = d + (vnoise(p * 0.25 + c) - 0.5) * 0.2;      // the layers of the rock
	int a = t > 0.8 ? 33 : (t > 0.5 ? 34 : (t > 0.25 ? 38 : 104));
	int b = t > 0.8 ? (h21(floor(p / 2.0)) > 0.8 ? 62 : 34) : (t > 0.5 ? 35 : (t > 0.25 ? 77 : 142));
	return fract(r * 1.7 + t) < 0.55 ? a : b;
}
#define PAVE pave_cores
#elif PAVING == 13
// Keelyard: long strakes of old hull plate, welded, in worn ship's paint
int pave_strakes(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(10.0, 60.0), 0.37, 0.8, ivec4(153, 211, 141, 142), h);
	h = 0.0;
	float row = floor(p.y / 22.0);
	float x = p.x / 118.0 + h21(vec2(row, 2.0));
	float n = floor(x);
	vec2 f = vec2(fract(x) * 118.0, p.y - row * 22.0);
	if (f.x < 1.4 || f.y < 1.2) { h = 0.5; return h21(floor(p / 2.0)) > 0.5 ? 118 : 5; }      // the weld
	float t = h21(vec2(n, row) + 14.0);
	vec2 e = vec2(min(f.x, 118.0 - f.x), min(f.y, 22.0 - f.y));
	if (min(e.x, e.y) > 2.0 && min(e.x, e.y) < 3.6 && fract((e.x < e.y ? f.y : f.x) / 7.0) < 0.24) { h = 0.5; return 117; }
	float worn = fbm(p * 0.07 + t * 50.0);
	int bare = 40;
	if (worn > 0.62) return worn > 0.68 ? 69 : bare;
	return t > 0.86 ? 205 : (t > 0.5 ? 206 : (t > 0.24 ? 194 : 39));
}
#define PAVE pave_strakes
#elif PAVING == 14
// Thousandvoice: black shell held in a net of amber resin
int pave_resin(vec2 p, bool fine, out float h) {
	h = 0.0;
	vec2 id;
	float s = fine ? 15.0 : 44.0;
	vec2 q = p + (vec2(vnoise(p * 0.06), vnoise(p * 0.06 + 40.0)) - 0.5) * (fine ? 4.0 : 14.0);
	float e = cells(q / s, 0.8, id) * s;
	if (fine) return e < 0.9 ? 103 : (h21(id) > 0.5 ? 142 : 213);
	if (e < 1.0) { h = 1.0; return 62; }
	if (e < 2.6) { h = 0.5; return 68; }
	float t = h21(id + 3.0);
	if (e > 9.0 && e < 10.2) return 142;
	return t > 0.75 ? 211 : (t > 0.4 ? 212 : 213);
}
#define PAVE pave_resin
#elif PAVING == 15
// Kethmaw: overlapping plates of shell, red along their edges
int pave_scales(vec2 p, bool fine, out float h) {
	h = 0.0;
	float r = fine ? 9.0 : 19.0;
	float step_y = r * 0.9;
	float row = floor(p.y / step_y);
	for (int i = -2; i <= 1; i++) {                  // the point of each lies on the row below
		float ry = row + float(i);
		float ox = mod(ry, 2.0) * r;
		float cx = (floor((p.x - ox) / (2.0 * r)) + 0.5) * 2.0 * r + ox;
		vec2 q = vec2(abs(p.x - cx) / r, (p.y - ry * step_y) / (r * 2.2));
		if (q.y < 0.0 || q.y > 1.0) continue;
		float edge = (1.0 - q.y * q.y) - q.x;
		if (edge < 0.0) continue;
		float t = h21(vec2(cx, ry) + 6.0);
		if (edge < 0.1) { h = 0.5; return fine ? 171 : 205; }
		if (edge < 0.2) return fine ? 95 : 56;
		if (!fine && q.x < 0.07 && q.y < 0.75) { h = 0.5; return 205; }
		return t > 0.75 ? 171 : (t > 0.4 ? 94 : 56);
	}
	return 95;
}
#define PAVE pave_scales
#elif PAVING == 16
// Prismhollow: grown circuits, bright threads winding through dark glass
int pave_circuit(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(16.0), 0.0, 0.7, ivec4(10, 207, 192, 206), h);
	h = 0.0;
	float s = 32.0;
	vec2 c = floor(p / s);
	vec2 f = p - c * s;
	if (h21(c + 2.0) > 0.5) f.x = s - f.x;
	float d = min(length(f), length(f - s));
	float t = h21(c + 31.0);
	float k = abs(d - s * 0.5);
	if (k < 0.8) return vnoise(p * 0.02 + 14.0) > 0.62 ? 53 : 206;
	if (abs(k - 5.0) < 0.5) return 207;
	if (length(f - s * 0.5) < 2.6 && t > 0.7) { h = 0.5; return length(f - s * 0.5) < 1.4 ? 63 : 206; }
	vec2 e = fract(p / s);
	if (min(e.x, e.y) < 0.02) return 193;
	return d < s * 0.5 ? (t > 0.5 ? 10 : 192) : 201;
}
#define PAVE pave_circuit
#elif PAVING == 17
// Warmcomb: small cells of wax, a few open with honey light in them
int pave_comb(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(18.0, 9.0), 0.5, 0.8, ivec4(141, 211, 212, 213), h);
	float s = 6.5;
	vec2 g = vec2(2.0 * s, 2.0 * s * 1.7320508);
	vec2 c1 = (floor(p / g) + 0.5) * g;
	vec2 c2 = (floor((p - g * 0.5) / g) + 1.0) * g;
	vec2 c = length(p - c1) < length(p - c2) ? c1 : c2;
	vec2 q = abs(p - c);
	float e = s - max(q.x, q.x * 0.5 + q.y * 0.8660254);
	float t = h21(floor(c));
	float n = vnoise(c * 0.018 + 3.0) + (t - 0.5) * 0.25;
	h = 0.0;
	if (e < 1.1) return 68;
	h = -0.5;
	if (n > 0.8) { h = -1.0; return e > 3.0 ? 190 : 62; }
	return n > 0.6 ? 103 : (n > 0.42 ? 141 : (n > 0.2 ? 211 : 212));
}
#define PAVE pave_comb
#elif PAVING == 18
// Gatecomb: two sizes of stone locked together, theirs and ours
int pave_gate(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(28.0, 14.0), 0.5, 0.8, ivec4(65, 66, 204, 202), h);
	h = 0.0;
	float a = 24.0, b = 11.0;
	float n = a * a + b * b;
	vec2 l = floor(vec2(p.x * a + p.y * b, p.y * a - p.x * b) / n);
	vec2 q = p - l.x * vec2(a, b) - l.y * vec2(-b, a);
	vec2 id = l;
	bool big = false;
	vec2 f = vec2(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 r = q - float(i) * vec2(a, b) - float(j) * vec2(-b, a);
		if (r.x >= 0.0 && r.y >= 0.0 && r.x < a && r.y < a) { big = true; f = r; id = l + vec2(float(i), float(j)); }
		else if (!big && r.x >= a && r.y >= 0.0 && r.x < a + b && r.y < b) { f = r - vec2(a, 0.0); id = l + vec2(float(i), float(j)); }
	}
	if (f.x < 0.8 || f.y < 0.8) { h = -0.5; return 202; }
	float t = h21(id + 15.0);
	if (!big) return t > 0.6 ? 205 : 56;
	return t > 0.7 ? 204 : (t > 0.35 ? 65 : 66);
}
#define PAVE pave_gate
#elif PAVING == 19
// Shaftside: pit props sawn into boards, iron straps across them
int pave_boards(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(30.0, 15.0), 0.5, 0.9, ivec4(38, 5, 77, 105), h);
	h = 0.0;
	float col = floor(p.x / 9.0);
	float y = p.y / 86.0 + h21(vec2(col, 7.0));
	vec2 f = vec2(p.x - col * 9.0, fract(y) * 86.0);
	float strap = mod(p.y, 96.0);
	if (strap < 5.0) {
		h = 0.5;
		return abs(f.x - 4.5) < 1.0 && abs(strap - 2.5) < 1.0 ? 107 : (strap < 0.7 || strap > 4.3 ? 6 : 69);
	}
	if (f.x < 0.9 || f.y < 0.9) { h = -0.5; return 213; }
	float t = h21(vec2(col, floor(y)) + 27.0);
	float grain = vnoise(vec2(p.x * 1.1, p.y * 0.07) + t * 30.0);
	if (grain > 0.74) return 142;
	return t > 0.7 ? 141 : (t > 0.4 ? 34 : (t > 0.15 ? 212 : 211));
}
#define PAVE pave_boards
#elif PAVING == 20
// Lanesend: terrazzo, chips of every colour in big pale slabs
int pave_chips(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(24.0), 0.0, 1.0, ivec4(198, 206, 43, 21), h);
	h = 0.0;
	vec2 f = mod(p, 56.0);
	if (f.x < 0.9 || f.y < 0.9) return 21;
	vec2 id;
	float e = cells(p / 5.5, 0.9, id) * 5.5;
	float t = h21(id + 61.0);
	if (e > 0.7 + h21(id + 8.0) * 1.1 && t > 0.5) {
		int chip[6] = int[](27, 150, 28, 67, 60, 175);
		return chip[int(h21(id + 19.0) * 5.99)];
	}
	return h21(floor(p / 56.0) + 2.0) > 0.5 ? 119 : 129;
}
#define PAVE pave_chips
#elif PAVING == 21
// Lowtown: whatever plate there was, cut to fit
int pave_scrap(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(40.0, 14.0), 0.31, 0.9, ivec4(39, 69, 40, 9), h);
	h = 0.0;
	vec2 c = floor(p / 72.0);
	vec2 lo = c * 72.0, hi = lo + 72.0;
	float seed_c = h21(c + 4.0);
	for (int i = 0; i < 4; i++) {                    // a sheet cut in two, and again
		float k = h21(lo * 0.13 + hi * 0.071 + float(i));
		vec2 d = hi - lo;
		if (max(d.x, d.y) < 20.0 || (i > 1 && k > 0.75)) break;
		float at = floor(mix(0.32, 0.68, h21(lo + float(i) * 5.0 + 3.0)) * max(d.x, d.y));
		if (d.x > d.y) { if (p.x < lo.x + at) hi.x = lo.x + at; else lo.x += at; }
		else { if (p.y < lo.y + at) hi.y = lo.y + at; else lo.y += at; }
	}
	vec2 a = p - lo, b = hi - p;
	float e = min(min(a.x, a.y), min(b.x, b.y));
	float t = h21(lo * 0.17 + hi * 0.05 + seed_c);
	if (e < 0.9) { h = -0.5; return 9; }
	vec2 k = min(a, b);
	if (abs(k.x - 3.0) < 0.9 && abs(k.y - 3.0) < 0.9) { h = 1.0; return 118; }
	h = t > 0.5 ? 0.5 : 0.0;
	float worn = fbm(p * 0.08 + t * 60.0);
	if (worn > 0.64) return 69;
	if (t > 0.965) return fract((p.x + p.y) / 12.0) < 0.5 ? 68 : 20;
	if (t > 0.8) return 206;
	if (t > 0.74) return 205;
	if (t > 0.54) return fract(p.x / 4.0) < 0.3 ? 6 : 39;
	return t > 0.36 ? 40 : (t > 0.2 ? 105 : (t > 0.1 ? 170 : 77));
}
#define PAVE pave_scrap
#elif PAVING == 22
// Tollmarket: blocks that seem to stand up, in three shades of ochre
int pave_blocks(vec2 p, bool fine, out float h) {
	if (fine) return slabs(turned(p), vec2(12.0), 0.0, 0.8, ivec4(205, 56, 213, 62), h);
	h = 0.0;
	float s = 17.0;
	vec2 g = vec2(2.0 * s, 2.0 * s * 1.7320508);
	vec2 c1 = (floor(p / g) + 0.5) * g;
	vec2 c2 = (floor((p - g * 0.5) / g) + 1.0) * g;
	vec2 c = length(p - c1) < length(p - c2) ? c1 : c2;
	vec2 r = p - c;
	vec2 q = abs(r);
	float e = s - max(q.x, q.x * 0.5 + q.y * 0.8660254);
	float slope = r.y + q.x * 0.57735;               // under the top of the block
	bool top = slope < 0.0;
	if (e < 0.6 || abs(slope) < 0.6 || (!top && q.x < 0.5)) { h = -0.5; return 142; }
	bool odd = h21(floor(c) + 1.0) > 0.8;
	if (top) return odd ? 103 : 68;
	return r.x < 0.0 ? 211 : 212;
}
#define PAVE pave_blocks
#elif PAVING == 23
// Lights-On: office lino in squares, worn through, weeds in the gaps
int pave_lino(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(20.0), 0.0, 0.6, ivec4(209, 194, 208, 201), h);
	h = 0.0;
	vec2 c = floor(p / 20.0);
	vec2 f = p - c * 20.0;
	float t = h21(c + 33.0);
	if (t > 0.94) {                                  // one is gone
		h = -0.5;
		return vnoise(p * 0.3) > 0.55 ? 146 : 203;
	}
	if (f.x < 0.7 || f.y < 0.7) { h = -0.5; return vnoise(p * 0.07 + 20.0) > 0.62 ? 146 : 203; }
	bool pale = mod(c.x + c.y, 2.0) < 0.5;
	if (vnoise(p * vec2(0.5, 0.12) + t * 20.0) > 0.88) return 118;
	return pale ? (t > 0.5 ? 129 : 119) : (t > 0.5 ? 146 : 147);
}
#define PAVE pave_lino
#elif PAVING == 24
// Archfoot: an old floor of great rings, half under the dust
int pave_rings(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(48.0, 24.0), 0.5, 1.0, ivec4(118, 117, 40, 6), h);
	h = 0.0;
	float s = 128.0;
	vec2 c = floor(p / s);
	vec2 r = p - (c + 0.5) * s;
	float d = length(r);
	float dust = fbm(p * 0.022 + 50.0) + (vnoise(p * 0.3) - 0.5) * 0.1;
	if (dust > 0.6) return dust > 0.68 && h21(floor(p)) > 0.4 ? 133 : 178;
	if (d > 62.0) {
		vec2 q = mod(p, 8.0);
		if (q.x < 0.8 || q.y < 0.8) { h = -0.5; return 171; }
		return h21(floor(p / 8.0)) > 0.5 ? 179 : 178;
	}
	float ring = floor(d / 12.4);
	float n = floor(6.0 + ring * 6.0);
	float a = (atan(r.y, r.x) / 6.2831853 + 0.5) * n + h21(vec2(ring, c.x + c.y * 7.0));
	if (fract(d / 12.4) < 0.08 || fract(a) * (d * 6.2831853 / n) < 0.9) { h = -0.5; return 171; }
	float t = h21(vec2(floor(a), ring) + c * 17.0);
	if (mod(ring, 2.0) > 0.5 && fract(d / 12.4) > 0.42 && fract(d / 12.4) < 0.6 && fract(a) > 0.25 && fract(a) < 0.75) return 176;      // worn letters
	return t > 0.92 ? 173 : (t > 0.35 ? 180 : 178);
}
#define PAVE pave_rings
#elif PAVING == 25
// Earshot: panels over the ice, a warm wire looping through each
int pave_heated(vec2 p, bool fine, out float h) {
	if (fine) return slabs(p, vec2(14.0), 0.0, 0.7, ivec4(209, 194, 180, 201), h);
	h = 0.0;
	float s = 48.0;
	vec2 c = floor(p / s);
	vec2 q = abs(p - (c + 0.5) * s);
	vec2 k = max(q - (s * 0.5 - 9.0), 0.0);
	float e = 7.0 - length(k);                       // rounded corners
	if (e < 0.0) { h = 0.5; return vnoise(p * 0.16) > 0.5 ? 168 : 37; }
	if (e < 1.0) return 201;
	h = 0.0;
	float t = h21(c + 21.0);
	vec2 f = p - c * s;
	float lane = floor(f.y / 8.0);
	bool wire = q.x < 15.0 && lane > 0.5 && lane < 4.5 && abs(f.y - lane * 8.0 - 4.0) < 0.6;
	bool right = mod(lane, 2.0) < 0.5;
	if (abs(q.x - 15.0) < 0.6 && f.y > 12.0 && f.y < 36.0 && ((f.x > s * 0.5) != (mod(floor((f.y - 12.0) / 8.0), 2.0) > 0.5))) wire = true;
	if (wire) return t > 0.45 ? 190 : 76;
	return t > 0.6 ? 209 : (t > 0.08 ? 194 : 44);
}
#define PAVE pave_heated
#endif

int pave(vec2 p, bool fine, out float h) {
#if PAVING > 0
	return PAVE(p, fine, h);
#else
	h = 0.0;
	return 114;
#endif
}

// the line of light along the edge of a raised terrace, and dirt on the stone
const int PAVE_LINE[26] = int[](53, 189, 49, 191, 163, 187, 181, 189, 185, 64, 187, 156, 189, 185, 190, 58, 63, 190, 72, 189, 183, 184, 189, 72, 173, 163);
const int PAVE_DIRT[26] = int[](104, 118, 101, 171, 194, 101, 95, 118, 118, 207, 101, 101, 213, 77, 213, 95, 193, 142, 202, 213, 118, 101, 142, 203, 178, 194);
