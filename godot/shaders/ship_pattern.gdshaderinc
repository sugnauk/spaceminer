// Patterned ship paint: the rare colourways (src/core/refit.gd PATTERNS), for
// voxel.gdshader and voxel_free.gdshader. No model carries a pattern: it is
// worked out from where a voxel sits on its hull, so any scheme goes on any hull.
//
// The tints column of a painted hull holds the scheme: row 0 its main colour,
// row 1 its trim (alpha: 255 - the pattern's number), rows 5 to 8 up to four
// more colours. at: the voxel, from the hull's tail, port side and foot; box:
// the hull, both in voxels. rim: this voxel stands on an edge of the plating.
// wide: texels to a point of the screen, so fine lines don't crawl far away.

float pat_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float pat_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(pat_hash(i), pat_hash(i + vec3(1.0, 0.0, 0.0)), pat_hash(i + vec3(0.0, 1.0, 0.0)), pat_hash(i + vec3(1.0, 1.0, 0.0)));
	i.z += 1.0;
	vec4 b = vec4(pat_hash(i), pat_hash(i + vec3(1.0, 0.0, 0.0)), pat_hash(i + vec3(0.0, 1.0, 0.0)), pat_hash(i + vec3(1.0, 1.0, 0.0)));
	a = mix(a, b, f.z);
	vec2 c = mix(a.xz, a.yw, f.x);
	return mix(c.x, c.y, f.y);
}

vec3 pat_ink(sampler2D inks, int li, int n) {
	return texelFetch(inks, ivec2(li, n < 2 ? n : n + 3), 0).rgb;
}

// Five colours in a row, main in the middle, with a ragged step between them.
vec3 pat_blend(sampler2D inks, int li, float r) {
	return pat_ink(inks, li, r < 0.22 ? 2 : r < 0.42 ? 3 : r < 0.62 ? 0 : r < 0.80 ? 4 : 5);
}

// The colour of a painted voxel. own: main or trim, what plain paint gives it.
vec3 ship_pattern(int pat, sampler2D inks, int li, vec3 at, vec3 box, bool trim, bool rim, float wide, vec3 own) {
	vec3 cell = floor(at);
	float along = at.x / max(box.x, 1.0);
	float off = at.y - box.y * 0.5;             // + starboard
	float grain = pat_hash(cell) - 0.5;
	if (pat == 2) return off < 0.0 ? own : pat_ink(inks, li, trim ? 3 : 2);           // halves
	if (pat == 3) return along < 0.46 ? pat_ink(inks, li, trim ? 3 : 2) : along < 0.485 ? pat_ink(inks, li, 4) : own;      // dipped
	if (trim) return own;
	if (pat == 1) return pat_blend(inks, li, along + grain * 0.13);                   // blend, tail to nose
	if (pat == 4 || pat == 5) {                 // lit edges over a grid, or over rings
		if (rim) return pat_ink(inks, li, 3);
		vec2 g = pat == 4 ? mod(cell.xy, 20.0) : vec2(mod(length(vec2(at.x - box.x * 0.5, off)), 14.0), 9.0);
		return mix(own, pat_ink(inks, li, 2), min(g.x, g.y) < max(1.0, wide) ? min(1.0, 1.0 / max(wide, 0.001)) : 0.0);
	}
	if (pat == 6) {                             // patches
		float n = pat_noise(at / 24.0);
		return n > 0.58 ? pat_ink(inks, li, 2) : n < 0.40 ? pat_ink(inks, li, 3) : own;
	}
	if (pat == 7) {                             // weathered from the top down
		float n = pat_noise(at / 18.0) * 0.75 + at.z / max(box.z, 1.0) * 0.25 + grain * 0.06;
		return n > 0.68 ? pat_ink(inks, li, 3) : n > 0.55 ? pat_ink(inks, li, 2) : own;
	}
	if (pat == 8) {                             // seams
		float n = min(abs(pat_noise(at / 30.0) - 0.5), abs(pat_noise(at / 34.0 + 40.0) - 0.47) * 1.3);
		return n < 0.022 * max(1.0, wide * 0.7) ? pat_ink(inks, li, 2) : own;
	}
	if (pat == 9) {                             // a line down the back and a band on each wing
		float out_ = abs(off) / max(box.y * 0.5, 1.0);
		return abs(off) < max(2.4, wide) ? pat_ink(inks, li, 2) : out_ > 0.62 && out_ < 0.70 ? pat_ink(inks, li, 3) : own;
	}
	if (pat == 11) {                            // a cloud, with stars
		if (grain > 0.494) return vec3(1.0);
		float n = pat_noise(at / 30.0) * 0.8 + pat_noise(at / 12.0) * 0.2 + grain * 0.06;
		return n < 0.44 ? own : pat_ink(inks, li, n < 0.54 ? 2 : n < 0.64 ? 3 : 4);
	}
	return own;                                 // 10: plain metal
}
