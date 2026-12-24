// The paving of a planet outpost (terrain_gen.gdshader, deck == 0), stone by
// stone: planets/towns.gd PAVES says which kind lies where, in which tones.
// Needs h21 and vnoise. Cities have their own (paving.gdshaderinc).
uniform int yard = 0;                  // 0 = the plain slabs with a painted line
uniform ivec4 yard_m = ivec4(33, 34, 36, 126);   // three tones, what lies in the joints

struct Stone { vec2 c; float edge; float id; };       // its middle, how far in from its rim, its own number

Stone _cells(vec2 p, float size, float loose, bool hex) {
	vec2 q = p / size;
	if (hex) q.y /= 0.866;
	vec2 b = floor(q);
	float d1 = 1e6, d2 = 1e6;
	vec2 best = vec2(0.0), key = vec2(0.0), other = vec2(0.0);
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 k = b + vec2(float(i), float(j));
			vec2 c = k + 0.5 + (vec2(h21(k + 3.1), h21(k + 47.7)) - 0.5) * loose;
			if (hex) c.x += mod(k.y, 2.0) * 0.5 - 0.25;
			vec2 w = hex ? vec2(size, size * 0.866) : vec2(size);
			c *= w;
			float d = length(p - c);
			if (d < d1) { d2 = d1; other = best; d1 = d; best = c; key = k; }
			else if (d < d2) { d2 = d; other = c; }
		}
	}
	return Stone(best, dot((best + other) * 0.5 - p, normalize(other - best)), h21(key + 9.3));
}

// boards, blocks and bricks: rows with joints that never line up
Stone _rows(vec2 p, vec2 size, float loose) {
	float row = floor(p.y / size.y);
	float x = p.x / size.x + h21(vec2(row, 5.0)) * 3.0;
	float k = floor(x);
	float a = k + (h21(vec2(k, row)) - 0.5) * loose, b = k + 1.0 + (h21(vec2(k + 1.0, row)) - 0.5) * loose;
	if (x < a) { b = a; k -= 1.0; a = k + (h21(vec2(k, row)) - 0.5) * loose; }
	else if (x > b) { a = b; k += 1.0; b = k + 1.0 + (h21(vec2(k + 1.0, row)) - 0.5) * loose; }
	float off = p.x - x * size.x;
	float y = p.y - row * size.y;
	return Stone(vec2(off + (a + b) * 0.5 * size.x, (row + 0.5) * size.y), min(min(x - a, b - x) * size.x, min(y, size.y - y)), h21(vec2(k, row) + 9.3));
}

// bricks laid zigzag: pairs of long ones, one lying, one standing
Stone _herring(vec2 p, float w) {
	vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p / w;
	vec2 c = floor(q);
	float k = mod(c.x - c.y, 4.0);                 // where in the pattern this square is
	vec2 a, size;
	if (k < 1.5) { a = vec2(c.x - k, c.y); size = vec2(2.0, 1.0); }
	else { a = vec2(c.x, c.y - (3.0 - k)); size = vec2(1.0, 2.0); }
	vec2 in_ = min(q - a, a + size - q);
	vec2 m = (a + size * 0.5) * w;
	return Stone(mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * m, min(in_.x, in_.y) * w, h21(a + 9.3));
}

// scales of shell, each row over the one behind it
Stone _scales(vec2 p, float w) {
	float row = floor(p.y / (w * 0.5));
	for (int i = 0; i < 3; i++) {
		float y = row - 1.0 + float(i);                 // the row nearest you lies underneath
		float x = floor(p.x / w + mod(y, 2.0) * 0.5);
		vec2 c = vec2((x + 0.5 - mod(y, 2.0) * 0.5) * w, y * w * 0.5);
		float d = length((p - c) * vec2(1.0, 0.95));
		if (d < w * 0.56 && p.y >= c.y - 0.01) return Stone(c, w * 0.56 - d, h21(vec2(x, y) + 9.3));
	}
	return Stone(p, 0.0, 0.5);
}

Stone yard_stone(vec2 gt) {
	vec2 bend = (vec2(vnoise(gt * 0.035 + 3.0), vnoise(gt * 0.035 + 91.0)) - 0.5) * 7.0;      // laid by hand
	Stone s;
	vec2 p = gt + bend;
	if (yard == 1) s = _cells(gt, 2.1, 0.8, false);               // raked gravel between edging stones
	else if (yard == 2) s = _cells(p, 5.2, 0.55, false);          // cobbles
	else if (yard == 3) s = _herring(gt + bend * 0.3, 3.6);       // bricks laid zigzag
	else if (yard == 8) s = _scales(gt + bend * 0.5, 13.0);       // scales of shell
	else if (yard == 4) { s = _rows((gt + bend * 0.3).yx, vec2(30.0, 5.0), 0.7); s.c = s.c.yx + bend * 0.7; }     // boards
	else if (yard == 5) s = _cells(p, 8.5, 0.12, true);           // heads of basalt columns
	else if (yard == 6) s = _rows(gt + bend * 0.25, vec2(24.0, 17.0), 0.6);         // hull plates
	else if (yard == 9) s = _cells(p, 2.9, 0.7, false);           // pebbles set on edge, in waves
	else if (yard == 10) s = _cells(p, 8.0, 0.5, true);           // ends of logs
	else if (yard == 11 || yard == 13) s = _cells(p, 3.2, 0.8, false);     // one sheet: these only break up its edge
	else if (yard == 12) s = _cells(p, 11.0, 0.05, true);         // comb
	else s = _rows(p, vec2(7.0, 3.6), 0.2);                       // bricks
	s.c -= bend * (yard == 1 ? 0.0 : (yard == 3 ? 0.3 : (yard == 6 ? 0.25 : (yard == 8 ? 0.5 : 1.0))));
	return s;
}

// what one stone shows at gt: its tone, and how high it stands
int yard_look(Stone s, vec2 gt, out float up) {
	if (yard == 8) {                                   // smooth, ribbed from the root, a pale rim
		up = clamp(2.6 - s.edge * 0.28, 0.0, 2.4);
		if (s.edge < 0.7) return yard_m.z;
		vec2 o = gt - s.c;
		if (abs(fract(atan(o.x, max(o.y, 0.01)) * 2.6) - 0.5) < 0.09) { up -= 0.4; return yard_m.w; }
		return s.id < 0.6 ? yard_m.x : yard_m.y;
	}
	if (yard == 9) {                                   // the pattern is in the colours: rows of arcs, like water
		up = -0.3;
		if (s.edge < 0.22) return yard_m.w;
		up = 0.1 + min(s.edge - 0.22, 1.0) * 0.7 + s.id * 0.3;
		vec2 a = s.c / 34.0;
		a.x += mod(floor(a.y * 2.0), 2.0) * 0.5;
		vec2 q = vec2(fract(a.x) - 0.5, fract(a.y * 2.0) * 0.5);
		float r = fract(length(q) * 5.0);
		return s.id > 0.93 ? yard_m.y : (r < 0.36 ? yard_m.z : (r < 0.68 ? yard_m.y : yard_m.x));
	}
	if (yard == 10) {                                  // rings of growth, bark round them
		up = -0.6;
		float d = length(gt - s.c), wide = 2.9 + s.id * 1.1;
		if (d > wide || s.edge < 0.25) return yard_m.w;
		up = 0.7 + (fract(s.id * 7.0) - 0.5) * 0.7;
		if (d > wide - 0.8) return yard_m.z;
		if (fract(d * 0.62 + s.id) < 0.3) up -= 0.3;
		return fract(d * 0.62 + s.id) < 0.3 ? yard_m.y : yard_m.x;
	}
	if (yard == 11) {                                  // sand melted by lightning: smooth, and the strikes still in it
		up = 0.2 + vnoise(gt * 0.09) * 1.1;
		vec2 q = gt * 0.045 + (vec2(vnoise(gt * 0.16), vnoise(gt * 0.16 + 50.0)) - 0.5) * 0.5;
		float vein = min(abs(vnoise(q) - 0.5), abs(vnoise(q * 1.7 + 30.0) - 0.5) * 1.3);
		if (vein < 0.016) { up += 0.3; return yard_m.z; }
		if (vein < 0.045) return yard_m.w;
		return vnoise(gt * 0.11 + 70.0) < 0.55 ? yard_m.x : yard_m.y;
	}
	if (yard == 12) {                                  // walls of wax, some cells still full
		up = 1.0;
		if (s.edge < 1.0) return yard_m.z;
		up = s.id > 0.82 ? 0.5 : -0.5;
		return s.id > 0.82 ? yard_m.w : (s.id < 0.45 ? yard_m.x : yard_m.y);
	}
	if (yard == 13) {                                  // tread plate: studs that lean one way, then the other
		vec2 q = gt / 5.0;
		vec2 k = floor(q);
		vec2 o = (fract(q) - 0.5) * 5.0;
		float lean = mod(k.x + k.y, 2.0) < 0.5 ? 1.0 : -1.0;
		vec2 r = vec2(o.x + o.y * lean, o.y - o.x * lean) * 0.7071;
		bool worn = vnoise(gt * 0.09 + 20.0) * 0.7 + h21(gt) * 0.3 > 0.60;
		up = 0.1;
		if (abs(r.x) < 2.1 && abs(r.y) < 0.75) { up = 0.8; return worn ? yard_m.w : yard_m.z; }
		return worn ? yard_m.y : yard_m.x;
	}
	float joint = yard == 1 ? 0.12 : (yard == 6 ? 0.5 : (yard == 2 || yard == 7 || yard == 3 ? 0.4 : 0.7));
	up = -0.4;
	if (s.edge < joint) return yard_m.w;
	float round_ = yard == 2 ? 2.0 : (yard == 6 || yard == 4 ? 0.6 : 1.1);
	up = 0.2 + min(s.edge - joint, round_) * (yard == 2 ? 0.6 : 0.7) + (fract(s.id * 7.0) - 0.5) * (yard == 5 ? 1.4 : (yard == 3 ? 0.3 : 0.6));
	int m = s.id < 0.42 ? yard_m.x : (s.id < 0.78 ? yard_m.y : yard_m.z);
	if (yard == 4 && fract((gt.x + vnoise(gt * vec2(0.6, 0.06)) * 3.0) / 1.7) < 0.22) up -= 0.4;          // grain
	if (yard == 6) {
		vec2 r = abs(gt - s.c);
		if (s.edge > 1.6 && s.edge < 2.6 && fract((r.x + r.y) / 4.0) < 0.3) { up += 0.5; m = 8; }           // rivets
		if (vnoise(gt * 0.13 + 40.0) * 0.7 + h21(gt) * 0.3 > 0.72) m = 69;
	} else if (yard != 4 && vnoise(gt * 0.5 + s.id * 40.0) > 0.86) up -= 0.5;                               // chipped
	return m;
}
