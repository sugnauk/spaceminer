// The ground of the capitals: a paving of its own for each city
// (src/planets/city_paving.gd says which). Included by terrain_gen.gdshader,
// after its noise. pave() gives the material at a design unit `p` (16 to a
// tile) and how far the stone stands off the deck (h, voxels). `fine` is the
// second pattern of the same city: raised terraces, plazas, station platforms.
// Materials are rows of voxlib.MATERIALS.

const int PAVE_DECK = 0;      // the plain metal deck
const int PAVE_FANS = 1;      // pale cobbles laid in fans
const int PAVE_BASALT = 2;    // six-sided basalt, still warm underneath
const int PAVE_FACETS = 3;    // cut crystal in triangles
const int PAVE_FLAGS = 4;     // split slate, moss and snow in the joints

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
	if (ring > 6.5) return t > 0.5 ? 44 : 28;    // a rim of blue stone round each fan
	return t > 0.8 ? 60 : (t > 0.42 ? 128 : (t > 0.12 ? 129 : 119));
}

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
		return heat > 0.74 ? 156 : (heat > 0.66 ? 49 : (heat > 0.6 ? 159 : 95));
	}
	float t = h21(id + 2.0);
	h = t > 0.7 ? 0.5 : 0.0;
	if (in_d < 2.0) return t > 0.55 ? 76 : 135;  // the worn edge of each stone
	return t > 0.72 ? 38 : (t > 0.4 ? 135 : (t > 0.16 ? 137 : 77));
}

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
	if (e < 0.7) return 173;                     // a bright cut edge
	// each stone is cut in three faces that meet in its middle
	int face = b.x < b.y ? (b.x < b.z ? 0 : 2) : (b.y < b.z ? 1 : 2);
	h = e > 6.0 ? 0.5 : 0.0;
	if (t > 0.93) return face == 0 ? 175 : (face == 1 ? 184 : 169);
	if (t > 0.6) return face == 0 ? 169 : (face == 1 ? 170 : 96);
	if (t > 0.3) return face == 0 ? 102 : (face == 1 ? 176 : 170);
	return face == 0 ? 170 : (face == 1 ? 171 : 176);
}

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
		return snow > 0.55 ? 196 : (vnoise(p * 0.12 + 3.0) > 0.45 ? 146 : 201);
	}
	if (snow > 0.7) { h = 0.5; return snow > 0.74 ? 1 : 196; }      // a drift nobody has swept
	float t = h21(near_c + 23.0);
	if (e < 2.4 && snow > 0.5) return 195;
	return t > 0.8 ? 208 : (t > 0.5 ? 209 : (t > 0.2 ? 194 : 40));
}

int pave(int kind, vec2 p, bool fine, out float h) {
	if (kind == PAVE_FANS) return pave_fans(p, fine, h);
	if (kind == PAVE_BASALT) return pave_basalt(p, fine, h);
	if (kind == PAVE_FACETS) return pave_facets(p, fine, h);
	return pave_flags(p, fine, h);
}

// the line of light along the edge of a raised terrace, and dirt on the stone
int pave_line(int kind) { int l[5] = int[](53, 189, 49, 191, 163); return l[kind]; }
int pave_dirt(int kind) { int l[5] = int[](104, 118, 101, 171, 201); return l[kind]; }
