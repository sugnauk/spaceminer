shader_type canvas_item;
render_mode unshaded;
// Beltbreaker planet surface terrain, v0.29 (src/planets/terrain.gd).
// Writes one chunk of a site's terrain as a voxel column map (the same data
// the voxel shader draws: R = height in voxels, G = material id, B = ambient
// occlusion, A = 255 column present) into a small SubViewport, so the CPU
// never loops over texels (the web build has no threads). The chunk is then
// ray-marched once by voxel.gdshader into a baked image (Voxel.Baked).
//
// Input: `tiles`, one texel per map tile: R = terrace level (0-5),
// G = ramp (0 none, 1 rises north, 2 rises east, 3 rises west, 4 rises
// south), B = surface kind (see SurfaceGen.SURF_*), A = 255 minus the lie of
// the land (SurfaceGen.NAT_*: shelf, gully, outcrop, crag). Heights come
// from the levels (organic cliff outlines by a small domain warp), ramps as
// smooth slopes, and per-surface relief noise; materials from the surface
// kind, the biome and noise. Every value is a function of the global texel,
// so chunks meet without seams.

uniform sampler2D tiles : filter_nearest;
// the same tiles as fields that run smoothly from tile to tile (terrain.gd):
// `soft` R = level x 50, G = path, B = ramps and square-edged ground, A = ore field;
// `lie` = the four kinds of NAT_* ground, a channel each
uniform sampler2D soft : filter_linear;
uniform sampler2D lie : filter_linear;
uniform ivec2 origin = ivec2(0);      // global texel of this image's top-left
uniform ivec2 map_tiles = ivec2(112, 80);
uniform float seed = 0.0;
uniform float pits = 1.0;              // how deep the craters of a lunar ground are, 0 = none
uniform int biome = 0;                // 0 temperate (Terra), 1 lunar (Selka)
uniform float base_h = 4.0;           // voxels under level 0
uniform float level_h = 10.0;         // voxels per terrace level
uniform int tile_tx = 16;             // texels per tile
uniform float res = 1.0;              // texels per design unit (v0.55 HD ground: 2)
// material ids (palette rows, set from voxlib.MATERIALS by terrain.gd)
uniform int m_g1; uniform int m_g2; uniform int m_g3; uniform int m_tip;
uniform int m_dirt; uniform int m_dirt2; uniform int m_gravel; uniform int m_soil;
uniform int m_conc; uniform int m_conc2; uniform int m_paint;
uniform vec4 dune = vec4(0.0);          // the den's middle and half size, in design units
uniform int m_path;
uniform int m_r1; uniform int m_r2; uniform int m_r3; uniform int m_basalt; uniform int m_dust;
uniform int m_scorch; uniform int m_moss; uniform int m_flower; uniform int m_sand;
uniform int m_haz = 19; uniform int m_hazk = 20; uniform int m_lamp = 18;
// landing pads (tiles: x0, y0, x1, y1) for their markings
uniform vec4 pads[16];
uniform int pad_n = 0;
// the ridge line against the sky: no ground north of it (texels)
uniform float skyline = 46.0;
// the lie of open ground (wild_depth.gd): 1 = the map has shelves, gullies
// and outcrops; what runs in the gullies (two materials) and its light
uniform int natural = 0;
uniform vec4 nat_h = vec4(5.0, -6.0, 14.0, 26.0);   // height of each kind, voxels
uniform int m_bed = 9; uniform int m_bed2 = 9;
uniform float bed_k = 0.1;             // how much of the bed is open
uniform int crag = 0;                 // open ground is bare cracked rock with a little scrub (biomes.gd "crags")
uniform int m_out = 33;               // bare rock on top of an outcrop
// v0.94 cyberpunk capitals: the whole map is metal deck plating with neon
// grid lines (no grass, rock or relief)
uniform int deck = 0;
// v0.94 market canyon: each level its own floor (1 = on)
uniform int tiers = 0;
// how much cleaner than most the four corners of this chunk are (city_wear.gd
// tidy(): NW, NE, SW, SE), and the chunk's own place, in chunks
uniform vec4 tidy = vec4(0.0);
uniform vec2 chunk = vec2(0.0);
// ... what runs in its river (liquid.gdshaderinc kind), and what grows in the
// open country round it (surface 10): 1 = the ground of the planet's biome
uniform int river_liq = 1;

// liquids are materials 224..233 (liquid.gdshaderinc)
const int LIQ = 224;
bool wet(int m) { return m >= LIQ && m < LIQ + 10; }

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.0137);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = h21(i), b = h21(i + vec2(1.0, 0.0)), c = h21(i + vec2(0.0, 1.0)), d = h21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += vnoise(p) * a;
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return s;
}

#include "res://shaders/yard_stone.gdshaderinc"
// what a capital is paved with (src/planets/city_paving.gd); terrain.gd puts
// the city's number in this line
#define PAVING 0
#include "res://shaders/paving.gdshaderinc"

vec4 tile_at(ivec2 t) {
	t = clamp(t, ivec2(0), map_tiles - 1);
	return texelFetch(tiles, t, 0);
}

// one of those fields at a global texel position: a quadratic B-spline, so an
// outline drawn along it bends round the corners of the tiles
vec4 field_at(sampler2D tex, vec2 gt) {
	vec2 q = gt / float(tile_tx);
	vec2 c = floor(q) + 0.5;
	vec2 f = q - c;
	vec2 mid = (0.75 - f * f) * 0.5;
	vec2 wa = 0.5 * (0.5 - f) * (0.5 - f), wb = 0.5 * (0.5 + f) * (0.5 + f);
	vec2 a = (c - wa / (wa + mid)) / vec2(map_tiles), b = (c + wb / (wb + mid)) / vec2(map_tiles);
	wa += mid;
	wb += mid;
	return (texture(tex, a) * wa.x + texture(tex, vec2(b.x, a.y)) * wb.x) * wa.y
		+ (texture(tex, vec2(a.x, b.y)) * wa.x + texture(tex, b) * wb.x) * wb.y;
}

// broad patches of one ground in another: turned and bent, so they never
// follow the grid the noise is made on
float drift(vec2 p, float f) {
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	vec2 r = mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) * p;
	q += (vec2(vnoise(r * 0.022 + 7.7), vnoise(r * 0.022 + 19.3)) - 0.5) * 26.0;
	return vnoise(q * f) * 0.68 + vnoise(r * f * 2.7 + 5.0) * 0.22 + vnoise(q * f * 7.0) * 0.1;
}

// terrace level (float, ramps fractional) at a global texel position
float level_at(vec2 gt, out float surf) {
	float tt = float(tile_tx);
	ivec2 t0 = ivec2(floor(gt / tt));
	vec4 d0 = tile_at(t0);
	surf = floor(d0.b * 255.0 + 0.5);
	float ramp = floor(d0.g * 255.0 + 0.5);
	float lv = floor(d0.r * 255.0 + 0.5);
	bool laid_steps = yard > 0 && surf > 2.5 && surf < 3.5;     // a paved slope is a flight of steps (kit.gd flight())
	if (laid_steps) surf = 1.0;      // laid stone follows the ground like a path
	bool square = (surf > 1.5 && surf < 3.5) || (surf > 7.5 && surf < 9.5);
	vec2 w = vec2(0.0);
	if (deck == 0 && !square) {
		// a slope's sides wander like the cliffs it cuts through
		w = vec2(fbm(gt * 0.045 + 3.1), fbm(gt * 0.045 + 11.7)) - 0.5;
		vec2 g2 = gt + w * 7.0;
		ivec2 t2 = ivec2(floor(g2 / tt));
		vec4 d2 = tile_at(t2);
		float r2 = floor(d2.g * 255.0 + 0.5);
		if (r2 > 0.5 || ramp > 0.5) {
			gt = g2;
			t0 = t2;
			ramp = r2;
			lv = floor(d2.r * 255.0 + 0.5);
			if (r2 < 0.5) return lv;
		}
	}
	if (ramp > 0.5) {
		vec2 f = (gt - vec2(t0) * tt) / tt;
		float k = ramp < 1.5 ? 1.0 - f.y : (ramp < 2.5 ? f.x : (ramp < 3.5 ? 1.0 - f.x : f.y));
		if (deck == 1) return lv + floor(k * 4.0) / 4.0 + 0.125;   // city stairs: four steps a level
		if (laid_steps) return lv + floor(k * 4.0) / 4.0 + 0.125;
		return lv + smoothstep(0.05, 0.95, k);
	}
	if (surf > 1.5 && surf < 3.5) return lv;          // pads and plazas keep square edges
	if (surf > 7.5 && surf < 9.5) return lv;          // so do trenches and footings
	if (deck == 1 && surf < 9.5) return lv;           // the city's terraces are straight walls
	// organic terrace outlines: look the level up at a warped position
	if (deck == 1) w = vec2(fbm(gt * 0.045 + 3.1), fbm(gt * 0.045 + 11.7)) - 0.5;
	vec4 fd = field_at(soft, gt + w * 9.0);
	float own = smoothstep(0.02, 0.4, max(fd.b, field_at(soft, gt).b));     // ramps, pads and the city keep their line
	return floor(mix(fd.r * 5.1, lv, own) + 0.5);
}

// how far a shelf, gully or outcrop lifts or sinks the ground here (voxels):
// each kind's own field cut to a short steep bank (SurfaceGen.nat_rise()
// walks the same shape), the outline frayed and the rock cut into ledges
float nat_at(vec2 gt) {
	if (natural == 0) return 0.0;
	vec4 k = field_at(lie, gt + (vec2(vnoise(gt * 0.03 + 71.0), vnoise(gt * 0.03 + 87.0)) - 0.5) * 14.0);
	if (max(max(k.r, k.g), max(k.b, k.a)) < 0.004) return 0.0;
	if (k.r > 0.996) return nat_h.r;                          // the open middle of anything low
	if (k.g > 0.996) return nat_h.g;
	float w = fbm(gt * 0.09 + 5.1) - 0.5;
	k = smoothstep(vec4(0.3), vec4(0.7), k + w * 0.5 * smoothstep(vec4(0.0), vec4(0.25), k));
	float o = dot(k, nat_h);
	if (o > 6.0) {
		float n = fbm(gt * 0.11 + 63.0);
		o += (n - 0.5) * 9.0 * smoothstep(6.0, 14.0, o);
		o = mix(o, floor(o / 4.0) * 4.0 + 1.0, 0.8);
	}
	return o;
}

// crater field (lunar): returns depth offset in voxels, rim > 0, bowl < 0
float craters(vec2 gt, out float rimk) {
	rimk = 0.0;
	float off = 0.0;
	for (int s = 0; s < 2; s++) {
		float cell = s == 0 ? 56.0 : 23.0;
		vec2 cp = floor(gt / cell);
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 c = cp + vec2(float(i), float(j));
				float r0 = h21(c * 1.7 + float(s) * 31.0);
				if (r0 > (s == 0 ? 0.36 : 0.12)) continue;
				vec2 ctr = (c + vec2(h21(c + 5.3), h21(c + 9.1)) * 0.6 + 0.2) * cell;
				float rad = cell * (0.18 + 0.22 * h21(c + 2.2));
				float d = length(gt - ctr) / rad;
				if (d < 1.0) off += -(1.0 - d * d) * rad * 0.075;
				float rim = exp(-pow((d - 1.05) * 4.0, 2.0));
				off += rim * rad * 0.05;
				rimk = max(rimk, rim * step(d, 1.6));
			}
		}
	}
	return off;
}

// a giant beast's den (surface_gen.gd "den"): swept sand, combed by the wind
// into long lines that part and join, fraying out into the country round it
float dune_mask(vec2 gt) {
	if (dune.z <= 0.0) return 0.0;
	vec2 q = abs(gt - dune.xy) - dune.zw + 60.0;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 60.0;      // a rounded box
	return smoothstep(26.0, -26.0, d + (fbm(gt * 0.02 + 17.0) - 0.5) * 120.0 + (vnoise(gt * 0.2) - 0.5) * 14.0);
}

float dune_wave(vec2 gt) {
	float bend = fbm(gt * 0.0075 + 2.0) * 95.0 + fbm(gt * 0.03 + 8.0) * 12.0;
	float a = (gt.y * 0.92 + gt.x * 0.24 + bend) / 11.5;
	float f = fract(a);
	float w = f < 0.72 ? f / 0.72 : (1.0 - f) / 0.28;            // a long back, a short lee
	return w * (0.35 + 0.65 * smoothstep(0.3, 0.62, fbm(gt * 0.016 + 31.0)));
}

float surf_relief(vec2 gt, float surf, out float rimk) {
	rimk = 0.0;
	float dm = dune_mask(gt);
	if (dm > 0.5) return dune_wave(gt) * 1.25 + (fbm(gt * 0.012 + 5.0) - 0.5) * 1.6;
	if (surf > 9.5) surf = 0.0;
	else if (deck == 1 || (surf > 1.5 && surf < 3.5) || surf > 7.5) return 0.0;     // city deck, pad, plaza, trench, footing
	float n = fbm(gt * 0.06);
	if (biome == 1) {
		float r = (n - 0.5) * 3.0 + (fbm(gt * 0.2) - 0.5) * 1.2;
		if (pits > 0.0 && (surf < 0.5 || surf > 3.5)) r += craters(gt, rimk) * pits;
		return r;
	}
	return ((n - 0.5) * 1.8 + (fbm(gt * 0.25) - 0.5) * 0.4) * (1.0 - 0.6 * field_at(soft, gt).g);      // a path is flatter
}

// is there any shelf, gully or outcrop within the shading's reach (10 texels)?
bool nat_near(vec2 gt) {
	if (natural == 0) return false;
	vec2 q = gt / float(tile_tx) - 0.5;
	ivec2 t0 = ivec2(floor(q - 0.65)), t1 = ivec2(floor(q + 0.65)) + 1;
	for (int y = t0.y; y <= t1.y; y++)
		for (int x = t0.x; x <= t1.x; x++)
			if (tile_at(ivec2(x, y)).a < 0.998) return true;
	return false;
}

float height_at(vec2 gt, bool near) {
	float surf;
	float lv = level_at(gt, surf);
	float rimk;
	return base_h + lv * level_h + surf_relief(gt, surf, rimk) + (near ? nat_at(gt) : 0.0);
}

// how far north (design units) the bank of this river, channel or stream is:
// what the water mirrors stands there. 255 = too far, or no bank (puddles)
float bank_north(vec2 gt, float surf, int m) {
	float tt = float(tile_tx);
	if (m == LIQ + 9) return 255.0;
	if (deck == 0) gt.x += (vnoise(gt * vec2(0.05, 0.16) + 13.0) - 0.5) * 30.0;     // ripples break up where a mirrored bank ends
	if (surf > 6.5 && surf < 8.5) {
		ivec2 t = ivec2(floor(gt / tt));
		for (int i = 1; i < 14; i++) {
			if (abs(tile_at(t - ivec2(0, i)).b * 255.0 - surf) > 0.5) return max(gt.y - float(t.y - i + 1) * tt - 3.0, 0.0);
		}
		return 255.0;
	}
	for (int i = 1; i <= 34; i++) {
		if (nat_at(gt - vec2(0.0, float(i) * 2.0)) > -3.6)
			return float(i) * 2.0 - (nat_at(gt - vec2(0.0, float(i) * 2.0 - 1.0)) > -3.6 ? 1.0 : 0.0);
	}
	return 255.0;
}

// distance (design units) from a point outside the marked pads to the nearest
float pad_dist(vec2 gt) {
	float best = 1e6;
	for (int i = 0; i < 16; i++) {
		if (i >= pad_n) break;
		vec4 q = pads[i] * float(tile_tx);
		if (q.z <= q.x) continue;
		vec2 d = max(max(q.xy - gt, gt - q.zw), vec2(0.0));
		best = min(best, length(d));
	}
	return best;
}

// a pad's painted number: 3 x 5 digits, one cell per unit of p
bool digit(int n, vec2 p) {
	int rows[10] = int[](31599, 11415, 29671, 29647, 23497, 31183, 31215, 29257, 31727, 31695);
	if (p.x < 0.0 || p.y < 0.0 || p.x >= 3.0 || p.y >= 5.0) return false;
	int bit = 14 - (int(p.y) * 3 + int(p.x));
	return ((rows[clamp(n, 0, 9)] >> bit) & 1) == 1;
}

void fragment() {
	// design units: all shapes below are authored at 16 units per tile; the
	// texel grid is res times finer, so every form is sampled in HD
	vec2 gt = (floor(FRAGCOORD.xy) + vec2(origin) + 0.5) / res;
	bool cut = gt.y < skyline * (0.2 + 1.6 * fbm(vec2(gt.x * 0.009, 3.7))) || gt.y < 0.0;
	float surf;
	float lv = level_at(gt, surf);
	bool wild = surf > 9.5;
	bool city = deck == 1 && !wild;
	float slab = 0.0;                                  // how surely a stone of the paving lies here
	Stone stone;
	bool edging = false;                              // the row of stones along a gravel path
	if (wild) surf = 0.0;
	// how worn the ground is: 1 in the middle of a path, its edges wandering
	float wear = 0.0;
	if (!city && (surf < 1.5 || (surf > 5.5 && surf < 6.5))) {
		vec4 fd = field_at(soft, gt);
		float fray = (fbm(gt * 0.055 + 27.0) - 0.5) * 0.7 + (vnoise(gt * 0.3) - 0.5) * 0.16;
		wear = fd.g + fray * smoothstep(0.0, 0.3, fd.g);
		float ore = fd.a + fray * smoothstep(0.0, 0.3, fd.a);
		surf = wear > 0.5 ? 1.0 : (ore > 0.5 ? 6.0 : 0.0);
		if (yard > 0 && fd.g > 0.1) {
			// whole stones or none, so the edge of the paving is made of stones
			stone = yard_stone(gt);
			if (yard == 4) stone.c.y = gt.y;                 // boards are sawn off along the edge
			bool laid = false;
			for (int i = 0; i < 5; i++) {
				vec2 o = i == 4 ? vec2(0.0) : vec2(i < 2 ? -5.0 : 5.0, i % 2 == 0 ? -5.0 : 5.0);
				laid = laid || abs(tile_at(ivec2(floor((stone.c + o) / float(tile_tx)))).b * 255.0 - 3.0) < 0.5;
			}
			float w = field_at(soft, stone.c).g + (fbm(stone.c * 0.055 + 27.0) - 0.5) * 0.5;
			if (laid && w > (yard == 4 ? 0.4 + stone.id * 0.06 : 0.36 + stone.id * 0.24) && (yard == 4 || yard == 1 || yard == 8 || yard > 10 || fract(stone.id * 31.0) > 0.025)) slab = 1.0;
			edging = yard == 1 && laid && w > 0.3 && w < 0.56;
		}
	}
	float rimk;
	float rel = surf_relief(gt, surf, rimk);
	float h = base_h + lv * level_h + rel;
	float tt = float(tile_tx);
	vec2 tf = fract(gt / tt);
	// foot of a cliff: is the ground a few texels north (behind) higher?
	float s2;
	float behind = level_at(gt + vec2(0.0, -3.0), s2);
	float side_l = level_at(gt + vec2(-3.0, 0.0), s2);
	float side_r = level_at(gt + vec2(3.0, 0.0), s2);
	bool foot = (behind > lv + 0.6 || side_l > lv + 0.6 || side_r > lv + 0.6);
	float ahead = level_at(gt + vec2(0.0, 2.0), s2);
	bool brink = ahead < lv - 0.6;                     // top edge of a cliff
	float n1 = drift(gt + 220.0, 0.018);
	float n2 = fbm(gt * 0.08 + 21.0);
	float hs = h21(gt);
	int mat;
	if (city && !(surf > 1.5 && surf < 2.5)) {
		// deck plates two tiles square, alternating tones, dark seams; a
		// glowing cyan line every six tiles; plazas in finer slabs with
		// their own lines; paths a darker lane with an amber centre dash;
		// the showroom floor (field) dark glass on a lit grid
		h = base_h + lv * level_h;
		vec2 pc = floor(gt / 32.0);
		vec4 rd = tile_at(ivec2(floor(gt / tt)));
		bool stair = rd.g > 0.002;
		vec2 pf = fract(gt / 32.0);
		bool seam = pf.x < 0.035 || pf.y < 0.035;
		mat = h21(pc + 3.0) > 0.5 ? 114 : 115;
		if (h21(pc + 17.0) > 0.86) mat = 116;
		if (seam) { mat = 9; h -= 0.4; }
		// rivets in the plate corners
		vec2 rv = abs(pf - 0.5);
		if (rv.x > 0.42 && rv.y > 0.42 && rv.x < 0.46 && rv.y < 0.46) mat = 7;
		vec2 gl = fract(gt / (tt * 12.0));
		if ((gl.x < 0.003 || gl.y < 0.003) && h21(floor(gt / (tt * 12.0)) + 4.0) > 0.5) { mat = 53; h += 0.2; }
		if (surf > 2.5 && surf < 3.5) {
			// pavers in a running bond, a few tones, some cracked or missing
			float br = floor(gt.y / 5.0);
			vec2 bc = vec2(floor((gt.x + mod(br, 2.0) * 5.0) / 10.0), br);
			vec2 bf = vec2(fract((gt.x + mod(br, 2.0) * 5.0) / 10.0), fract(gt.y / 5.0));
			bool sm = bf.x < 0.1 || bf.y < 0.2;
			float bt = h21(bc + 5.0);
			int pv[5] = int[](116, 116, 114, 115, 118);
			mat = sm ? 9 : pv[int(bt * 4.99)];
			if (!sm && h21(bc + 31.0) > 0.97) { mat = 104; h -= 0.5; }
			if (sm) h -= 0.3;

		} else if (surf > 0.5 && surf < 1.5) {
			mat = seam ? 9 : 6;
			vec2 tl = fract(gt / tt);
			if (abs(tl.x - 0.5) < 0.04 && abs(tl.y - 0.5) < 0.3) mat = 18;
		} else if (surf > 6.5 && surf < 7.5) {
			// the canyon river: dark water sunk below the deck, a steel lip
			// along each bank (its ripples and neon: liquid.gdshader)
			h = max(base_h + lv * level_h - 9.0, 1.0);
			mat = LIQ + river_liq;
			float sa; float sb;
			level_at(gt + vec2(0.0, -3.0), sa);
			level_at(gt + vec2(0.0, 3.0), sb);
			if (abs(sa - 7.0) > 0.5 || abs(sb - 7.0) > 0.5) { mat = 7; h = base_h + lv * level_h - 1.0; }
		} else if (surf > 5.5 && surf < 6.5) {
			vec2 gf = fract(gt / tt);
			vec2 g4 = fract(gt / (tt * 4.0));
			mat = (g4.x < 0.012 || g4.y < 0.012) ? 53 : ((gf.x < 0.04 || gf.y < 0.04) ? 6 : 10);
		}
		if (surf > 4.5 && surf < 5.5) mat = 9;
		bool paved = PAVING > 0 && tiers == 0 && !stair && (surf < 0.5 || (surf > 2.5 && surf < 3.5) || (surf > 5.5 && surf < 6.5));
		if (paved) {
			float ph;
			mat = pave(gt, surf > 2.5 && surf < 3.5, ph);
			h = base_h + lv * level_h + ph;
		}
		bool river = surf > 6.5 && surf < 7.5;
		float gth = 0.7;                               // grime threshold (lower = dirtier)
		float pth = 0.79;                              // puddle threshold
		if (tiers == 1 && !river && !stair) {
			int tl = int(lv + 0.5);
			h = base_h + lv * level_h;
			if (tl >= 5) {
				// skyline deck: big pale plates, glass inlays, cyan seams
				vec2 bc = floor(gt / 48.0);
				vec2 bf = fract(gt / 48.0);
				bool sm = bf.x < 0.025 || bf.y < 0.025;
				mat = sm ? 6 : (h21(bc + 1.0) > 0.5 ? 117 : (h21(bc + 2.0) > 0.4 ? 119 : 118));
				if (abs(bf.x - 0.5) < 0.18 && abs(bf.y - 0.5) < 0.18 && h21(bc + 6.0) > 0.55) mat = 10;
				if (sm && h21(floor(gt / 144.0)) > 0.72) { mat = 53; h += 0.2; }
				gth = 0.84; pth = 0.95;
			} else if (tl == 4) {
				// gear row: tread plate in gunmetal, hazard bands along the brinks
				vec2 bc = floor(gt / 32.0);
				vec2 bf = fract(gt / 32.0);
				mat = h21(bc + 4.0) > 0.5 ? 78 : 79;
				vec2 st = fract(gt / 4.0) - 0.5;
				if (abs(st.x + st.y) < 0.12 && mod(floor(gt.x / 4.0) + floor(gt.y / 4.0), 2.0) < 0.5) { mat = 7; h += 0.3; }
				if (bf.x < 0.03 || bf.y < 0.03) mat = 9;
				float ah = 0.0;
				float sa;
				if (level_at(gt + vec2(0.0, 10.0), sa) < lv - 0.5) ah = 1.0;
				if (ah > 0.5) mat = mod(floor((gt.x + gt.y) / 6.0), 2.0) < 1.0 ? 19 : 20;
				gth = 0.68;
			} else if (tl == 3) {
				// tech strip: black glass tiles with violet circuit traces
				vec2 bc = floor(gt / 16.0);
				vec2 bf = fract(gt / 16.0);
				mat = h21(bc + 8.0) > 0.5 ? 94 : 95;
				if (bf.x < 0.06 || bf.y < 0.06) mat = 6;
				float tr = h21(bc + 11.0);
				if (tr > 0.95 && abs(bf.y - 0.5) < 0.05) { mat = 97; h += 0.2; }
				if (tr < 0.02 && abs(bf.x - 0.5) < 0.05) { mat = 53; h += 0.2; }
				if (tr > 0.95 && length(bf - 0.5) < 0.16) mat = 96;
				gth = 0.78; pth = 0.88;
			} else if (tl == 2) {
				// neon plaza: dark hex-cut pavers, nothing drawn on them
				vec2 q = gt / 6.0;
				float row = floor(q.y);
				float col = floor((q.x + mod(row, 2.0) * 0.5) / 2.0);
				vec2 bf = vec2(fract((q.x + mod(row, 2.0) * 0.5) / 2.0), fract(q.y));
				float t = h21(vec2(col, row) + 13.0);
				mat = t > 0.66 ? 116 : (t > 0.33 ? 114 : 90);
				if (bf.x < 0.06 || bf.y < 0.12) { mat = 9; h -= 0.3; }
				gth = 0.8;
			} else if (tl == 1) {
				// night market street: soot-black asphalt, worn red lane paint,
				// puddles holding the red and magenta of the signs above
				vec2 bc = floor(gt / 40.0);
				vec2 bf = fract(gt / 40.0);
				mat = h21(bc + 21.0) > 0.5 ? 115 : 101;
				if (vnoise(gt * 0.09) > 0.8) mat = 6;
				if (bf.x < 0.02 || bf.y < 0.02) mat = 9;
				float cr = abs(vnoise(gt * 0.04 + 3.0) - 0.5);
				if (cr < 0.012) { mat = 9; h -= 0.4; }
				if (abs(fract(gt.y / 80.0) - 0.5) < 0.02 && fract(gt.x / 20.0) < 0.6) mat = vnoise(gt * 0.2) > 0.4 ? 55 : 101;
				float pd = fbm(gt * 0.05 + 91.0);
				if (pd > 0.7) { mat = LIQ + 9; h -= 0.3; }
				gth = 0.7; pth = 0.76;
			} else {
				// riverside: wet steel grating, teal light pooling in the puddles
				vec2 gf = fract(gt / 3.0);
				mat = (gf.x < 0.34 || gf.y < 0.34) ? 9 : (h21(floor(gt / 36.0)) > 0.5 ? 6 : 5);
				if (fract(gt.y / 36.0) < 0.05) mat = 7;
				float damp = fbm(gt * 0.03 + 55.0);
				if (damp > 0.66) { mat = LIQ + 9; h -= 0.3; }
				gth = 0.8; pth = 0.74;
			}
		}
		if (paved) { gth += 0.05; pth += 0.06; }
		vec2 cu = gt / 256.0 - chunk;
		float neat = mix(mix(tidy.x, tidy.y, cu.x), mix(tidy.z, tidy.w, cu.x), cu.y);
		gth += neat;
		pth += neat;
		// grime: dark patches, the odd puddle, worn paint at the edges
		float gr = river ? 0.0 : fbm(gt * 0.035 + 40.0);
		if (gr > gth && mat != 53 && mat != 9 && mat != 97 && !wet(mat)) mat = paved ? PAVE_DIRT[PAVING] : (gr > gth + 0.05 ? 101 : 104);
		if (!river && fbm(gt * 0.05 + 77.0) > pth && mat != 53 && !wet(mat)) { mat = LIQ + 9; h -= 0.3; }
		vec2 mh = fract(gt / (tt * 5.0)) - 0.5;
		if (!river && length(mh) < 0.05 && h21(floor(gt / (tt * 5.0)) + 2.0) > 0.6) mat = length(mh) < 0.035 ? 8 : 7;
		if (stair) {
			// step treads with an amber nosing on each edge
			float ramp = floor(rd.g * 255.0 + 0.5);
			vec2 f2 = fract(gt / tt);
			float k = ramp < 1.5 ? 1.0 - f2.y : (ramp < 2.5 ? f2.x : (ramp < 3.5 ? 1.0 - f2.x : f2.y));
			float q = fract(k * 4.0);
			mat = q > 0.86 ? 19 : (q < 0.12 ? 6 : 116);
			h = base_h + lv * level_h;
		} else if (surf > 7.5) {
			// how far in from the edge of this channel or terrace (design units)
			float in_d = 16.0;
			vec2 q2 = fract(gt / tt) * tt;
			ivec2 t2 = ivec2(floor(gt / tt));
			float me = surf / 255.0;
			if (abs(tile_at(t2 + ivec2(-1, 0)).b - me) > 0.002) in_d = min(in_d, q2.x);
			if (abs(tile_at(t2 + ivec2(1, 0)).b - me) > 0.002) in_d = min(in_d, tt - q2.x);
			if (abs(tile_at(t2 + ivec2(0, -1)).b - me) > 0.002) in_d = min(in_d, q2.y);
			if (abs(tile_at(t2 + ivec2(0, 1)).b - me) > 0.002) in_d = min(in_d, tt - q2.y);
			h = base_h + lv * level_h;
			// each level of the canyon its own neon; elsewhere cyan, with
			// amber in the terminal's lounge
			int neon[6] = int[](64, 41, 58, 53, 46, 53);
			int lvi = clamp(int(lv + 0.5), 0, 5);
			int line = tiers == 1 ? neon[lvi] : (PAVING > 0 ? PAVE_LINE[PAVING] : (lvi == 3 ? 41 : 53));
			if (surf < 8.5) {
				// a channel: steel lips, grate bars level with the deck, and
				// far down between them lit coolant running
				float bar = fract(gt.x / 8.0);
				if (in_d < 1.5) { mat = 7; }
				else if (bar < 0.16 || fract(gt.x / 64.0) < 0.05) { mat = 8; }
				else {
					h = max(h - 7.0, 1.0);
					mat = LIQ + 8;
					if (in_d < 3.0) mat = 6;
				}
			} else {
				// a raised terrace: a steel kerb, a line of light, fine slabs
				h += 4.0;
				vec2 bf = fract(gt / 12.0);
				bool sm = bf.x < 0.09 || bf.y < 0.09;
				float bt = h21(floor(gt / 12.0) + 71.0);
				mat = sm ? 9 : (bt > 0.6 ? 116 : (bt > 0.25 ? 118 : 119));
				if (sm) h -= 0.3;
				if (PAVING > 0 && tiers == 0) {
					float ph;
					mat = pave(gt, true, ph);
					h = base_h + lv * level_h + 4.0 + ph;
				}
				if (in_d < 1.0) { mat = 7; h = base_h + lv * level_h + 3.5; }
				else if (in_d < 2.0) { mat = line; h = base_h + lv * level_h + 4.0; }
				else if (in_d < 4.0) { mat = 6; h = base_h + lv * level_h + 4.0; }
			}
		}
	} else if (surf > 1.5 && surf < 2.5) {
		// landing pad: a raised slab with a hazard-striped edge, amber edge
		// lamps, a painted ring and centre cross, poured in big slabs
		vec4 pr = vec4(0.0);
		int pn = 0;
		for (int i = 0; i < 16; i++) {
			if (i >= pad_n) break;
			vec4 q = pads[i] * tt;
			if (gt.x >= q.x && gt.y >= q.y && gt.x < q.z && gt.y < q.w) { pr = q; pn = i + 1; }
		}
		vec2 sl = fract(gt / 32.0);
		bool seam = sl.x < 0.045 || sl.y < 0.045;
		// slabs poured at different times, stained by drips and old oil
		float stain = fbm(gt * 0.05 + 61.0);
		bool worn = vnoise(gt * 0.22 + 8.0) * 0.6 + hs * 0.4 > 0.74;
		mat = seam || h21(floor(gt / 32.0) + 23.0) > 0.8 || stain > 0.64 ? m_conc2 : m_conc;
		if (!city && stain > 0.73) mat = m_basalt;
		h += 1.0 + (seam ? -0.4 : 0.0);
		if (pr.z > pr.x) {
			vec2 c = (pr.xy + pr.zw) * 0.5;
			vec2 hs2 = (pr.zw - pr.xy) * 0.5;
			vec2 d = abs(gt - c);
			float edge = min(hs2.x - d.x, hs2.y - d.y);
			float r = length(gt - c) / min(hs2.x, hs2.y);
			if (edge < 7.0) {
				mat = fract((gt.x + gt.y) / 10.0) < 0.5 ? m_haz : m_hazk;
				h += 0.6;
				if (edge < 2.0) { mat = m_conc2; h += 0.6; }
				vec2 ld = fract((gt - pr.xy) / 24.0);
				if (edge > 2.5 && edge < 5.5 && (abs(ld.x - 0.5) < 0.07 || abs(ld.y - 0.5) < 0.07) && (d.x > hs2.x - 6.0 || d.y > hs2.y - 6.0)) { mat = m_lamp; h += 0.6; }
			} else if (abs(r - 0.62) < 0.035) {
				if (city || !worn) mat = m_paint;
			} else if (!city && (digit(pn, (gt - vec2(pr.x + 16.0, pr.w - 46.0)) / 6.0) || digit(pn, (gt - vec2(pr.z - 34.0, pr.y + 16.0)) / 6.0))) {
				if (!worn) mat = m_paint;
			} else if (!city && r < 0.5 && r + (fbm(gt * 0.07 + 13.0) - 0.5) * 0.9 + (hs - 0.5) * 0.12 < 0.27) {
				// engines have burnt the middle black
				mat = r + (hs - 0.5) * 0.3 < 0.16 ? m_scorch : m_basalt;
			} else if ((d.x < 2.6 && d.y < hs2.y * 0.3) || (d.y < 2.6 && d.x < hs2.x * 0.3)) {
				mat = m_paint;
			}
		}
	} else if (surf > 2.5 && surf < 3.5) {
		// plaza: big poured flags in a running bond, a painted walk line
		// every few tiles, the odd darker flag
		float row = floor(gt.y / 16.0);
		vec2 fl = vec2(fract((gt.x + row * 12.0) / 24.0), fract(gt.y / 16.0));
		bool seam = fl.x < 0.045 || fl.y < 0.065;
		float flag = h21(vec2(floor((gt.x + row * 12.0) / 24.0), row) + 7.0);
		mat = seam ? m_conc2 : (flag > 0.93 ? m_conc2 : m_conc);
		if (abs(fract(gt.x / (tt * 6.0)) - 0.5) < 0.008) mat = m_paint;
		h += seam ? -0.3 : 0.0;
	} else if (biome == 1) {
		// Selka: regolith in drifts, dark basalt plates, bright ejecta round craters
		mat = n1 < 0.42 ? m_r3 : (n1 < 0.56 ? m_r1 : m_r2);
		if (n2 > 0.68) mat = m_basalt;
		if (rimk > 0.5) mat = m_dust;
		if (hs > 0.993) { mat = m_dust; }
		if (surf > 0.5 && surf < 1.5) mat = vnoise(gt * 0.08) > 0.5 ? m_r1 : m_r2;
		if (surf > 4.5 && surf < 5.5) mat = n2 > 0.5 ? m_scorch : m_basalt;
		if (foot) { mat = hs > 0.4 ? m_gravel : m_basalt; h += hs * 1.3; }
		if (surf > 5.5) {
			// the crystal basin: dark glassy basalt floors in soft drifts of regolith
			float f = vnoise(gt * 0.03 + 9.0) * 0.7 + vnoise(gt * 0.1) * 0.3;
			mat = f < 0.42 ? m_basalt : (f < 0.55 ? m_r2 : m_r3);
		}
	} else {
		// Terra: meadow grass in three greens, bare soil patches, flowers,
		// blades standing a voxel proud, scree under every cliff
		// v0.55 HD ground: the turf is real volume. Grass grows in soft
		// clumps a few fine voxels tall, lit tips only on the tallest, so the
		// sun and occlusion model the meadow instead of flat colour patches.
		mat = n1 < 0.4 ? m_g3 : (n1 < 0.58 ? m_g1 : m_g2);
		float clump = vnoise(gt * 0.45 + 5.0) * 0.6 + vnoise(gt * 1.3 + 2.0) * 0.4;
		float gh = smoothstep(0.45, 0.85, clump) * 1.6;
		if (clump > 0.8) mat = m_tip;
		if (n2 > 0.76) { mat = m_dirt; gh = -0.3; }
		else if (n2 > 0.7) { mat = m_moss; gh *= 0.4; }
		// wide drifts of drier, paler grass, so a meadow is never one green
		else if (drift(gt + 6400.0, 0.012) + hs * 0.05 > 0.6) mat = clump > 0.72 ? m_tip : m_moss;
		else if (hs > 0.992 && n1 > 0.6 && n2 < 0.4) { mat = m_flower; gh = 1.8; }
		// stones half sunk in the turf
		vec2 sc = floor(gt / 13.0);
		if (h21(sc + 41.0) < 0.05) {
			vec2 sp = (sc + 0.25 + vec2(h21(sc + 3.0), h21(sc + 8.0)) * 0.5) * 13.0;
			float sr = 1.4 + h21(sc + 5.0) * 1.6;
			float sd = length((gt - sp) * vec2(1.0, 1.25)) / sr;
			if (sd < 1.0) { mat = sd < 0.5 && h21(sc + 9.0) > 0.5 ? m_r2 : m_r1; gh = 0.6 + sqrt(1.0 - sd * sd) * sr * 0.7; }
		}
		if (crag == 1) {
			// the top of a cliff, as canyon.py carves its edge: tilted blocks of two sizes, dark where they part
			Stone big = _cells(gt * vec2(1.0, 0.85), 25.0, 0.8, false), lit = _cells(gt + 400.0, 9.0, 0.8, false);
			float tone = big.id * 0.55 + lit.id * 0.45 + (n1 - 0.5) * 0.4;
			bool green = fbm(gt * 0.05 + 71.0) + (hs - 0.5) * 0.08 > 0.66;
			if (!green) {
				mat = big.edge < 0.55 ? m_soil : (tone < 0.24 ? m_dirt2 : (tone < 0.42 ? m_dirt : (tone < 0.62 ? m_sand : (tone < 0.80 ? m_gravel : m_dust))));
				gh = big.edge < 0.55 ? -0.8 : (tone - 0.5) * 1.4 - (lit.edge < 0.4 ? 0.3 : 0.0);
			}
		}
		h += gh;
		if (brink && hs > 0.3) { mat = m_moss; }
		if (wear > 0.3) {
			// a worn dirt track, thinning out into the ground beside it
			float k = smoothstep(0.38, 0.6, wear);
			if (wear + (hs - 0.5) * 0.12 > 0.5) mat = drift(gt + 900.0, 0.045) + (hs - 0.5) * 0.05 > 0.62 ? m_dirt2 : m_path;
			h = mix(h, base_h + lv * level_h + (n2 - 0.5) * (fract(lv) > 0.01 ? 2.2 : 0.6), k);     // steps down a slope aren't ruled lines
		}
		if (surf < 1.5 || (surf > 3.5 && surf < 5.5)) {
			// a scorched furrow: burnt black at its heart, soil and dead grass
			// fraying out into the meadow (soft density of scorch tiles nearby)
			float inner = 0.0;
			for (int j = -2; j <= 2; j++) {
				for (int i = -2; i <= 2; i++) {
					vec4 dd = tile_at(ivec2(floor((gt + vec2(float(i), float(j)) * 10.0) / tt)));
					float ss = floor(dd.b * 255.0 + 0.5);
					inner += (ss > 4.5 && ss < 5.5) ? 0.04 : 0.0;
				}
			}
			if (inner > 0.001) {
				float e = inner * 1.5 + (vnoise(gt * 0.06) - 0.5) * 0.7 + (vnoise(gt * 0.3) - 0.5) * 0.3;
				if (e > 0.3) mat = n2 > 0.55 ? m_dirt2 : m_dirt;
				if (e > 0.55) mat = n2 > 0.5 ? m_soil : m_dirt2;
				if (e > 0.85) mat = m_scorch;
				if (e > 0.3) h -= min(e, 1.2) * 0.8;
			}
		}
		if (surf > 5.5) mat = drift(gt + 3100.0, 0.026) > 0.52 ? m_gravel : m_dirt;
		if (foot) { mat = hs > 0.5 ? m_gravel : m_dirt2; h += hs * 1.4; }
	}
	if (slab > 0.5 && !(behind > lv + 0.6 && hs > 0.5)) {
		// earth has blown over it here and there
		float over = drift(gt + 1500.0, 0.03) + (hs - 0.5) * 0.1;
		float up;
		int sm = yard_look(stone, gt, up);
		if (yard == 1) over = 0.0;                    // raked every day
		if (yard == 4 || yard == 8 || yard > 10) over -= 0.1;
		if (over < 0.7 || (over < 0.78 && up > 0.6)) { mat = sm; h = base_h + lv * level_h + (n2 - 0.5) * 0.5 + 0.5 + up; }
	}
	if (edging && !foot && !brink) {
		Stone e = _cells(gt, 6.0, 0.5, false);
		if (e.edge > 0.6) {
			mat = e.id < 0.5 ? m_conc2 : m_conc;
			h = base_h + lv * level_h + 1.0 + min(e.edge - 0.6, 1.8) * 1.1;
		}
	}
	if (dune_mask(gt) > 0.5 && !foot && !brink) {
		float w = dune_wave(gt);
		float broad = fbm(gt * 0.012 + 44.0);
		h = base_h + lv * level_h + rel;
		mat = broad + (w - 0.5) * 0.14 > 0.55 ? m_path : m_sand;
		if (w > 0.86 && broad > 0.36) mat = m_sand;
		if (hs > 0.9985) { mat = m_gravel; h += 0.8; }
	}
	// the ground beside a landing pad: a broken concrete kerb, then gravel and
	// scoured earth where the engines blow, fraying out into the wild ground
	if (!city && (surf < 1.5 || surf > 3.5) && !foot && !brink) {
		float pd = pad_dist(gt);
		if (pd < 64.0) {
			float fr = (fbm(gt * 0.05 + 33.0) - 0.5) * 46.0 + (vnoise(gt * 0.35) - 0.5) * 8.0;
			float flat_h = base_h + lv * level_h + (n2 - 0.5) * 0.5;
			if (pd < 9.0 && vnoise(gt * 0.16 + 50.0) > 0.24) {
				vec2 kb = fract(gt / 9.0);
				bool kj = kb.x < 0.1 || kb.y < 0.1;
				mat = kj ? m_gravel : (h21(floor(gt / 9.0) + 2.0) > 0.6 ? m_conc : m_conc2);
				h = base_h + lv * level_h + (kj ? 0.1 : 0.5);
			} else if (pd + fr < 22.0) {
				mat = hs > 0.62 ? (biome == 1 ? m_r2 : m_dirt2) : m_gravel;
				h = flat_h + hs * 0.6;
			} else if (pd + fr < 40.0 && surf < 0.5) {
				if (biome == 1) mat = hs > 0.5 ? m_r2 : m_r1;
				else mat = vnoise(gt * 0.12 + 6.0) > 0.6 ? m_dirt2 : m_dirt;
				h = flat_h;
			} else if (pd + fr < 50.0 && surf < 0.5 && biome != 1 && hs > 0.4) {
				mat = m_moss;
			}
		}
	}
	if (!city && surf > 7.5) {
		// a working site (claim_depth.gd): a service trench under a grate
		// with a pipe and a cable run in it, or a poured footing a step up
		float in_d = 16.0;
		vec2 q2 = fract(gt / tt) * tt;
		ivec2 t2 = ivec2(floor(gt / tt));
		float me = surf / 255.0;
		if (abs(tile_at(t2 + ivec2(-1, 0)).b - me) > 0.002) in_d = min(in_d, q2.x);
		if (abs(tile_at(t2 + ivec2(1, 0)).b - me) > 0.002) in_d = min(in_d, tt - q2.x);
		if (abs(tile_at(t2 + ivec2(0, -1)).b - me) > 0.002) in_d = min(in_d, q2.y);
		if (abs(tile_at(t2 + ivec2(0, 1)).b - me) > 0.002) in_d = min(in_d, tt - q2.y);
		h = base_h + lv * level_h;
		if (surf < 8.5) {
			if (in_d < 1.5) { mat = m_conc2; h += 0.6; }
			else if (fract(gt.x / 8.0) < 0.16) { mat = 8; }
			else {
				h = max(h - 7.0, 1.0);
				mat = 9;
				if (abs(q2.y - 6.0) < 1.8) { mat = fract(gt.x / 48.0) < 0.06 ? 6 : 22; h += 2.5; }
				else if (abs(q2.y - 11.0) < 1.0) { mat = 4; h += 1.2; }
				else if (in_d < 3.0) mat = fract(gt.x / 32.0) < 0.12 ? 46 : 6;
			}
		} else {
			h += 4.0;
			vec2 bf = fract(gt / 24.0);
			bool sm = bf.x < 0.05 || bf.y < 0.05;
			float st = fbm(gt * 0.06 + 19.0);
			mat = sm || st > 0.62 || h21(floor(gt / 24.0) + 5.0) > 0.82 ? m_conc2 : m_conc;
			if (sm) h -= 0.4;
			if (in_d < 2.0) { mat = fract((gt.x + gt.y) / 10.0) < 0.5 ? m_haz : m_hazk; h = base_h + lv * level_h + 4.0; }
		}
	}
	bool near = nat_near(gt);
	float nat = near ? nat_at(gt) : 0.0;
	if (nat != 0.0) {
		h += nat;
		if (nat < -3.6) {
			// the bed of a gully: whatever runs in it, level, in slow streaks
			float fl = fbm(vec2(gt.x * 0.05, gt.y * 0.16) + 9.0) + (fbm(gt * 0.13) - 0.5) * 0.3;
			// bed2 is the crust; the bed shows where it has parted (a lot of it
			// in water, thin cracks where it glows)
			mat = abs(fl - 0.5) < bed_k ? m_bed : m_bed2;
			h = base_h + lv * level_h - 5.0 + (biome == 1 && !wet(m_bed) ? (fl - 0.5) * 3.0 : 0.0);
			vec2 sc = floor(gt / 9.0);                   // stones standing in it
			vec2 sp = (sc + 0.3 + 0.4 * vec2(h21(sc + 2.0), h21(sc + 6.0))) * 9.0;
			float sd = length(gt - sp) / (1.4 + 1.8 * h21(sc + 4.0));
			if (h21(sc + 1.0) < 0.13 && sd < 1.0) { mat = m_r2; h += 1.0 + 2.0 * (1.0 - sd); }
		} else if (nat < -0.6) {
			mat = hs > 0.55 ? m_gravel : m_dirt2;
			h += hs * 0.7;
		} else if (nat > 6.0) {
			float n = fbm(gt * 0.1 + 88.0);
			float up = nat_at(gt + vec2(0.0, -2.0)) + nat_at(gt + vec2(2.0, 0.0)) + nat_at(gt + vec2(-2.0, 0.0)) + nat_at(gt + vec2(0.0, 2.0));
			if (abs(up - nat * 4.0) > 3.0 || n > 0.56) mat = hs > 0.7 ? m_gravel : m_out;
			else if (n < 0.4) mat = biome == 1 ? m_dust : m_moss;
		} else if (nat > 0.6 && nat < 4.2) {
			mat = hs > 0.45 ? m_gravel : m_out;
		}
	}
	// ambient occlusion from the ground round about
	float occ = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398 + 0.4;
		vec2 dir = vec2(cos(a), sin(a));
		for (int r = 1; r <= 2; r++) {
			float rr = float(r * r) * 2.5;
			float dh = height_at(gt + dir * rr, near) - h;
			occ += clamp(dh / (rr * 1.4), 0.0, 1.0) * (r == 1 ? 0.09 : 0.06);
		}
	}
	float ao = clamp(1.0 - occ, 0.25, 1.0);
	h = clamp(floor(h * res + 0.5), 1.0, 250.0);
	if (wet(mat)) ao = bank_north(gt, surf, mat) / 255.0;
	COLOR = cut ? vec4(0.0) : vec4(h / 255.0, float(mat) / 255.0, ao, 1.0);
}
