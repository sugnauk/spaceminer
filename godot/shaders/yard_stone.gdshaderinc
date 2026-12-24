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

Stone yard_stone(vec2 gt) {
	vec2 bend = (vec2(vnoise(gt * 0.035 + 3.0), vnoise(gt * 0.035 + 91.0)) - 0.5) * 7.0;      // laid by hand
	Stone s;
	vec2 p = gt + bend;
	if (yard == 1) s = _cells(p, 11.0, 0.8, false);               // flagstones
	else if (yard == 2) s = _cells(p, 5.2, 0.55, false);          // cobbles
	else if (yard == 3) s = _rows(p, vec2(15.0, 8.0), 0.5);       // cut blocks
	else if (yard == 4) { s = _rows((gt + bend * 0.3).yx, vec2(30.0, 5.0), 0.7); s.c = s.c.yx + bend * 0.7; }     // boards
	else if (yard == 5) s = _cells(p, 8.5, 0.12, true);           // heads of basalt columns
	else if (yard == 6) s = _rows(gt + bend * 0.25, vec2(24.0, 17.0), 0.6);         // hull plates
	else s = _rows(p, vec2(7.0, 3.6), 0.2);                       // bricks
	s.c -= yard == 6 ? bend * 0.25 : bend;
	return s;
}

// what one stone shows at gt: its tone, and how high it stands
int yard_look(Stone s, vec2 gt, out float up) {
	float joint = yard == 6 ? 0.5 : (yard == 2 || yard == 7 ? 0.45 : 0.7);
	up = -0.4;
	if (s.edge < joint) return yard_m.w;
	float round_ = yard == 2 ? 2.0 : (yard == 6 || yard == 4 ? 0.6 : 1.1);
	up = 0.2 + min(s.edge - joint, round_) * (yard == 2 ? 0.6 : 0.7) + (fract(s.id * 7.0) - 0.5) * (yard == 5 ? 1.4 : 0.6);
	int m = s.id < 0.42 ? yard_m.x : (s.id < 0.78 ? yard_m.y : yard_m.z);
	if (yard == 4 && fract((gt.x + vnoise(gt * vec2(0.6, 0.06)) * 3.0) / 1.7) < 0.22) up -= 0.4;          // grain
	if (yard == 6) {
		vec2 r = abs(gt - s.c);
		if (s.edge > 1.6 && s.edge < 2.6 && fract((r.x + r.y) / 4.0) < 0.3) { up += 0.5; m = 8; }           // rivets
		if (vnoise(gt * 0.13 + 40.0) * 0.7 + h21(gt) * 0.3 > 0.72) m = 69;
	} else if (yard != 4 && vnoise(gt * 0.5 + s.id * 40.0) > 0.86) up -= 0.5;                               // chipped
	return m;
}
