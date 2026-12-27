// Bakes one HD planet into a cube-sphere atlas (6 faces, 3 x 2), once per
// planet, in three passes (layer):
//   0: albedo rgb
//   1: surface normal xyz (planet frame, 0..1), specular mask a (water, ice)
//   2: cloud cover r, city lights g, emissive b, terrain height a
// planet_hd.gdshader then only samples these, so it stays cheap every frame.
//
// Not a shader on its own: planet_hd.gd compiles one small program per layer
// and planet kind, defining BAKE_LAYER and BAKE_KIND before including this.
// With both fixed, every other kind's terrain and every other layer drop out
// of the program. As one program with them as uniforms it was so large that
// Direct3D (Chrome and Edge on Windows) spent minutes compiling it during
// loading, until the browser gave up on WebGL.

#include "res://shaders/planet_noise.gdshaderinc"

const int layer = BAKE_LAYER;
uniform sampler2D src : filter_nearest, repeat_disable;   // layer 3: the baked misc atlas
uniform float face_i = 0.0;       // which cube face this pass draws (one face per frame)
uniform float F = 512.0;          // texels per face edge
uniform float G = 8.0;            // gutter texels around each face (keeps mips from bleeding)
const int kind = BAKE_KIND;
uniform vec4 pal[8] : source_color;
uniform vec4 hi : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float cloud_amt = 0.0;
uniform float sea = 0.5;
uniform float seed = 0.0;
uniform float relief = 0.7;       // 0 flat .. 1 strong terrain shading
uniform float cities = 0.0;       // how built-up the land is (0..1)

// Smooth palette ramp over count entries from start.
vec3 sramp(float v, int start, int count) {
	float x = clamp(v, 0.0, 0.9999) * float(count - 1);
	int i = int(floor(x));
	return mix(pal[start + i].rgb, pal[start + min(i + 1, count - 1)].rgb, smoothstep(0.0, 1.0, fract(x)));
}

vec3 seeded(vec3 d) {
	return d * 2.3 + vec3(seed);
}

// Craters: x = height change (a bowl with a raised rim), y = bright streaks
// thrown out round the fresh ones.
vec2 craters(vec3 p, float scale, float amt) {
	vec3 v = pvoro(p * scale);
	// kept well inside the Voronoi cell, so no crater is cut by a cell edge
	float d = v.x / (0.12 + v.z * 0.16);
	float bowl = d < 1.0 ? (d * d - 1.0) * 0.6 : 0.0;
	float rim = exp(-pow((d - 1.0) * 4.0, 2.0)) * 0.4 * (1.0 - smoothstep(1.2, 1.5, d));
	float on = smoothstep(0.5, 0.6, v.z);
	return vec2((bowl + rim) * amt * on, smoothstep(2.2, 1.0, d) * smoothstep(0.8, 0.9, v.z));
}

// Warped continents, 0..1.
float continents(vec3 p) {
	vec3 w = vec3(pfbm(p * 0.9, 4), pfbm(p * 0.9 + 5.2, 4), pfbm(p * 0.9 + 9.1, 4)) - 0.5;
	return pfbm(p + w * 1.4, 7);
}

// Crystal plains on the crystal world: broad regions of mineral, 0..1.
float crystal_plain(vec3 sp) {
	return smoothstep(0.47, 0.56, pfbm(sp * 1.2 + 3.0, 5));
}

// How close to the pole, with a ragged edge.
float polar(vec3 d, vec3 sp) {
	return abs(d.z) + (pfbm(sp * 4.0, 4) - 0.5) * 0.14;
}

// Volcano field: broad cones with a summit caldera, one per big Voronoi cell.
float volcanoes(vec3 p, float scale) {
	vec3 v = pvoro(p * scale);
	float d = v.x / (0.32 + v.z * 0.22);
	float cone = max(1.0 - d, 0.0);
	cone = cone * cone * (3.0 - 2.0 * cone);
	float pit = smoothstep(0.2, 0.1, d) * 0.5;          // the caldera
	return max(cone - pit, 0.0) * smoothstep(0.25, 0.45, v.z);
}

// Distance from a winding line (a river, a canyon, a lava channel).
float winding(vec3 p, int oct) {
	return abs(pfbm(p, oct) - 0.5);
}

// Mountain ranges: ridged peaks gathered into chains, not spread evenly.
float ranges(vec3 sp, int oct) {
	float m = pridge(sp * 2.4 + 3.0, oct);
	return m * m * smoothstep(0.47, 0.6, pfbm(sp * 1.1 + 11.0, 3));
}

// Gas giant: x = where in the band colours, y = the great storms (0..1),
// z = height of the cloud deck. Bands follow the latitude, their edges curl
// where neighbouring winds rub, and oval storms push them aside.
vec3 gas_deck(vec3 d) {
	float y = asin(clamp(d.z, -1.0, 1.0));
	float lon = atan(d.y, d.x);
	float storm = 0.0;
	float swirl = 0.0;
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float r1 = pn_hash1(vec3(fi, seed, 2.0));
		float r2 = pn_hash1(vec3(fi, seed, 5.0));
		// the first is the great storm; the others run in strings round the globe
		float sy = i == 0 ? -0.3 : (i < 5 ? 0.62 : -0.72) + (r1 - 0.5) * 0.12;
		float sl = i == 0 ? seed * 0.7 : r2 * 6.283;
		float size = i == 0 ? 0.17 : 0.035 + r1 * 0.045;
		float dl = mod(lon - sl + 3.14159, 6.28318) - 3.14159;
		vec2 q = vec2(dl * cos(sy) * 0.55, y - sy) / size;
		float r = length(q);
		float k = exp(-r * r * 0.55);
		y += (y - sy) * k * 0.9;
		float in_ = smoothstep(1.15, 0.8, r);
		storm = max(storm, in_ * (i == 0 ? 1.0 : 0.55));
		swirl += in_ * sin(atan(q.y, q.x) + r * 9.0);
	}
	// winds: each band slides at its own speed, so its noise is smeared along it
	float slide = sin(y * 11.0 + seed) * 1.3;
	vec3 p = vec3(cos(slide) * d.x - sin(slide) * d.y, sin(slide) * d.x + cos(slide) * d.y, d.z) * 2.3 + vec3(seed);
	float curl = pfbm(vec3(p.xy * 2.2, y * 9.0 + pfbm(p * 3.0, 4) * 2.4), 5) - 0.5;
	float eddy = pfbm(p * 5.0 + curl * 3.0, 5) - 0.5;
	float yy = y + curl * 0.13 + eddy * 0.035;
	float band = pfbm(vec3(seed, 3.7, yy * 6.5), 3) + 0.2 * sin(yy * 15.0 + seed);
	float fine = pfbm(vec3(p.xy * 1.6, yy * 42.0), 5) - 0.5;
	float v = clamp((band - 0.5) * 1.6 + 0.5 + fine * 0.6 + eddy * 0.3, 0.0, 1.0);
	v = mix(v, 0.5 + 0.32 * swirl, storm * 0.9);
	return vec3(v, storm, clamp(0.42 + (band - 0.5) * 0.8 + storm * (0.2 + swirl * 0.1) + fine * 0.3 + eddy * 0.35, 0.06, 1.0));
}

// Terrain height, 0..1 in blocks above the smooth base sphere: 0 is open
// water, lava, acid or the low plain of a dry world. The colour, the relief
// shading and the blocks all come from this one height, so a mountain is
// drawn, lit and built in the same place.
float land_shape(vec3 d) {
	vec3 sp = seeded(d);
	if (kind == 0 || kind == 4 || kind == 9) {
		float h = continents(sp);
		float e = (h - sea) / (1.0 - sea);
		if (kind == 0 || kind == 4) {
			float ice = smoothstep(0.93, 0.95, polar(d, sp)) * 0.1;
			if (h < sea) return ice;
			float v = 0.05 + e * 0.35 + ranges(sp, 6) * 0.95 * smoothstep(0.0, 0.16, e);
			if (kind == 0) {
				// rivers run through the lowlands to the sea
				float rv = winding(sp * 1.9 + 6.0, 5);
				float low = 1.0 - smoothstep(0.3, 0.45, v);
				v *= mix(1.0, smoothstep(0.005, 0.03, rv), low);
			} else {
				// crystal spires stand in clusters on the crystal plains
				vec3 c = pvoro(sp * 8.0);
				v += smoothstep(0.34, 0.0, c.x) * smoothstep(0.5, 0.9, c.z) * 0.75 * crystal_plain(sp);
			}
			return clamp(v + ice, 0.0, 1.0);
		}
		// acid world: terraced shelves stepping down into the acid
		if (h < sea) return 0.0;
		float steps = floor(e * 14.0) / 14.0;
		vec3 pool = pvoro(sp * 9.0);
		float v = 0.06 + steps * 0.9 + ranges(sp, 5) * 0.5;
		v *= smoothstep(0.2, 0.26, pool.x + step(pool.z, 0.62));
		return clamp(v, 0.0, 1.0);
	} else if (kind == 1) {
		// black rock over a molten sea, tall volcanoes, lava rivers
		float b = pfbm(sp * 1.1, 6);
		float v = max(b - 0.4, 0.0) * 0.8 + step(0.4, b) * 0.05;
		v += (pow(pridge(sp * 2.0, 5), 2.0) * 0.35 + volcanoes(sp, 0.9) * 0.8 + volcanoes(sp + 5.0, 2.2) * 0.4) * smoothstep(0.4, 0.45, b);
		return clamp(v * smoothstep(0.006, 0.02, winding(sp * 1.4 + 9.0, 5)), 0.0, 1.0);
	} else if (kind == 2) {
		// an ice shell broken into plates that ride at different heights, with
		// dark water in the leads between them and mountains frozen in
		vec3 w = sp + (vec3(pfbm(sp * 2.0, 4), pfbm(sp * 2.0 + 4.0, 4), pfbm(sp * 2.0 + 8.0, 4)) - 0.5) * 0.9;
		vec3 pl = pvoro(w * 1.5);
		vec3 sm = pvoro(w * 5.0);
		float lead = smoothstep(0.012, 0.03, pl.y);
		float broken = smoothstep(0.52, 0.6, pfbm(sp * 1.3 + 2.0, 3));
		lead *= mix(1.0, smoothstep(0.05, 0.1, sm.y), broken);
		float v = 0.1 + pl.z * 0.16 + sm.z * 0.05 + ranges(sp, 6) * 0.9;
		return clamp(v * lead, 0.0, 1.0);
	} else if (kind == 3) {
		return gas_deck(d).z;
	} else if (kind == 5) {
		// something bends the ground into ripples round a few points; where
		// they meet the crust has split
		vec3 w = sp + (vec3(pfbm(sp * 1.6, 4), pfbm(sp * 1.6 + 4.0, 4), pfbm(sp * 1.6 + 8.0, 4)) - 0.5) * 0.7;
		vec3 c = pvoro(w * 0.95);
		float ring = 0.5 + 0.5 * sin(c.x * 34.0 - c.z * 6.0);
		float v = 0.08 + ring * ring * 0.4 * smoothstep(0.75, 0.2, c.x) + smoothstep(0.12, 0.0, c.x) * 0.5 + pridge(w * 2.4, 4) * 0.2;
		return clamp(v * smoothstep(0.015, 0.05, c.y), 0.0, 1.0);
	} else if (kind == 6) {
		// mesas in tiers cut by a great canyon, over seas of dunes
		float m = smoothstep(0.44, 0.62, pfbm(sp * 1.3 + 2.0, 6));
		float v = floor(m * 4.0 + 0.3) / 4.0 * 0.5 + m * 0.12 + ranges(sp, 5) * 0.5;
		float bend = pfbm(sp * 1.5, 3) * 5.0;
		float dune = 0.5 + 0.5 * sin(dot(sp, vec3(17.0, 9.0, 13.0)) + bend * 5.0);
		v += 0.05 + dune * 0.05 * (1.0 - m);
		v *= smoothstep(0.004, 0.026, winding(sp * 0.9 + 7.0, 6));
		return clamp(v + craters(sp, 2.2, 0.14).x, 0.0, 1.0);
	} else if (kind == 8) {
		// iron world: bronze highlands over dark basins, battered by impacts
		float e = smoothstep(0.42, 0.58, pfbm(sp * 1.1, 6));
		float v = 0.12 + floor(e * 4.0 + 0.5) / 4.0 * 0.28 + pow(pridge(sp * 2.0, 5), 2.0) * e * 0.4;
		return clamp(v + craters(sp, 1.6, 0.4).x + craters(sp + 7.0, 5.0, 0.2).x, 0.0, 1.0);
	}
	// rogue and magnetic worlds: dead cratered rock, split by glowing rifts
	float v = 0.1 + pfbm(sp * 1.2, 6) * 0.3 + ranges(sp, 6) * 0.7;
	v *= smoothstep(0.003, 0.02, winding(sp * 1.2 + 5.0, 6));
	return clamp(v + craters(sp, 2.0, 0.3).x + craters(sp + 9.0, 6.0, 0.14).x, 0.0, 1.0);
}

// The same with rough ground on it: knolls, gullies and scree a few blocks
// wide, so land seen from close by is broken up like the stations and ships
// in front of it. Water stays level, and no shore moves.
float land(vec3 d) {
	float v = land_shape(d);
	if (kind == 3 || v <= 0.0) return v;
	vec3 sp = seeded(d);
	float knoll = pfbm(sp * 19.0 + 2.0, 4) - 0.5;
	float scree = pfbm(sp * 61.0 + 5.0, 2) - 0.5;
	return clamp(v + (knoll * 0.17 + scree * 0.09) * (0.5 + v) * smoothstep(0.0, 0.06, v), 0.004, 1.0);
}

// Layer 0 albedo.
vec3 albedo(vec3 d) {
	vec3 sp = seeded(d);
	float v = kind == 3 ? 0.0 : land(d);
	float n = pfbm(sp * 7.0, 5);          // broad ground texture
	float grit = 0.88 + 0.24 * pfbm(sp * 22.0, 3);
	if (kind == 0) {
		float h = continents(sp);
		float pol = polar(d, sp);
		if (v <= 0.0) {
			// open sea: turquoise shelves, deep blue basins; rivers and lakes
			float depth = max(sea - h, 0.0) / sea + (n - 0.5) * 0.05 * step(h, sea);
			vec3 c = mix(pal[2].rgb * vec3(0.85, 1.12, 1.05), pal[1].rgb, smoothstep(0.005, 0.07, depth));
			c = mix(c, pal[0].rgb, smoothstep(0.05, 0.3, depth));
			return h > sea ? mix(pal[1].rgb, pal[2].rgb, 0.35) : c;
		}
		float lat = abs(d.z);
		// climate: wet at the equator, a dry belt beyond it, cold at the poles
		float wet = pfbm(sp * 1.1 + 4.0, 4) + (n - 0.5) * 0.25 - 0.14 * exp(-pow((lat - 0.42) / 0.17, 2.0)) + 0.05;
		float cold = lat * 0.95 + v * 0.35 + (n - 0.5) * 0.3;
		vec3 c = mix(mix(pal[6].rgb, vec3(0.84, 0.6, 0.33), 0.55), pal[5].rgb, smoothstep(0.36, 0.42, wet));
		c = mix(c, pal[4].rgb, smoothstep(0.42, 0.48, wet));
		c = mix(c, pal[3].rgb * 0.8, smoothstep(0.49, 0.56, wet));
		float clump = pfbm(sp * 34.0, 3);
		c *= mix(1.0, 0.62 + 0.76 * smoothstep(0.38, 0.62, clump), smoothstep(0.42, 0.5, wet));      // woods and clearings
		c = mix(c, vec3(0.13, 0.24, 0.2), smoothstep(0.56, 0.66, cold) * 0.85);     // cold pine forest
		c = mix(c, vec3(0.44, 0.4, 0.32), smoothstep(0.7, 0.78, cold) * 0.9);        // bare tundra
		c = mix(mix(vec3(0.88, 0.8, 0.6), c, smoothstep(0.0, 0.02, (h - sea) / (1.0 - sea))), c, step(0.5, lat));   // beaches
		c = mix(c, vec3(0.4, 0.35, 0.31) * (0.7 + 0.6 * n), smoothstep(0.34, 0.56, v) * 0.9);
		float snow = smoothstep(0.66, 0.76, v + (lat - 0.4) * 0.5 + (n - 0.5) * 0.25) * step(0.3, v) + smoothstep(0.84, 0.88, pol);
		return mix(c * grit, pal[7].rgb, clamp(snow, 0.0, 1.0));
	} else if (kind == 1) {
		if (v <= 0.004) {
			// molten rock under a skin of dark plates
			return mix(vec3(0.1, 0.03, 0.02), pal[0].rgb, n);
		}
		vec3 c = sramp(v * 1.1 + (n - 0.5) * 0.7, 0, 4) * 0.9;
		float ash = smoothstep(0.5, 0.6, pfbm(sp * 1.7 + 8.0, 4));
		c = mix(c, vec3(0.44, 0.4, 0.38) * (0.7 + n * 0.6), ash * 0.75);
		float sulphur = smoothstep(0.6, 0.68, pfbm(sp * 3.0 + 2.0, 4));
		c = mix(c, vec3(0.78, 0.6, 0.2), sulphur * 0.7);
		return c * grit;
	} else if (kind == 2) {
		if (v <= 0.02) {
			return mix(pal[4].rgb * 0.35, pal[0].rgb * 0.7, n * 0.6);
		}
		float blue = smoothstep(0.46, 0.6, pfbm(sp * 1.5 + 6.0, 5));
		vec3 c = mix(pal[3].rgb, mix(pal[1].rgb, vec3(0.42, 0.78, 0.9), 0.45), blue * 0.9);
		// old fractures stain the ice
		float vein = 1.0 - smoothstep(0.004, 0.02, winding(sp * 2.6 + 4.0, 5));
		c = mix(c, vec3(0.5, 0.46, 0.55), vein * 0.4);
		c = mix(c, vec3(0.36, 0.38, 0.44), smoothstep(0.42, 0.55, v) * (1.0 - smoothstep(0.62, 0.7, v)) * 0.8);
		return c * (0.8 + 0.2 * n);
	} else if (kind == 3) {
		vec3 g = gas_deck(d);
		vec3 c = sramp(g.x, 0, 5);
		c = mix(c, mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.8, 0.95, 1.2), 0.75), smoothstep(0.72, 0.95, abs(d.z)));
		return mix(c, mix(hi.rgb * 0.6, mix(hi.rgb, vec3(1.0, 0.95, 0.9), 0.45), g.x), g.y * 0.8);
	} else if (kind == 4) {
		float h = continents(sp);
		if (v <= 0.0) {
			float depth = max(sea - h, 0.0) / sea;
			vec3 c = mix(vec3(0.3, 0.72, 0.78), pal[1].rgb, smoothstep(0.005, 0.07, depth));
			return mix(c, pal[0].rgb * 1.1, smoothstep(0.05, 0.3, depth));
		}
		float cp = crystal_plain(sp);
		vec3 rock = mix(vec3(0.3, 0.28, 0.36), pal[1].rgb, 0.25) * (0.6 + 0.8 * n);
		vec3 gem = mix(sramp(0.35 + n * 0.5, 0, 5), vec3(0.45, 0.85, 0.92), smoothstep(0.55, 0.64, pfbm(sp * 1.6 + 9.0, 4)) * 0.7);
		vec3 c = mix(rock, gem, cp);
		c = mix(c, pal[4].rgb * 1.1, smoothstep(0.5, 0.8, v) * 0.8);
		return mix(c, vec3(0.93, 0.9, 0.98), smoothstep(0.88, 0.92, polar(d, sp)));
	} else if (kind == 5) {
		if (v <= 0.02) return pal[0].rgb * 0.4;
		vec3 c = sramp(v * 1.2 + (n - 0.5) * 0.5, 0, 5);
		return mix(c, vec3(0.2, 0.55, 0.62), smoothstep(0.54, 0.64, pfbm(sp * 1.4 + 3.0, 5)) * 0.65) * grit;
	} else if (kind == 6) {
		// rock laid down in bands: each height has its own colour
		float strata = pfbm(vec3(seed, 1.0, v * 16.0 + n * 0.8), 2);
		vec3 c = sramp(0.15 + strata * 0.6 + v * 0.25, 0, 5);
		vec3 sand = mix(pal[3].rgb, pal[4].rgb, n);
		c = mix(sand, c, smoothstep(0.1, 0.2, v));
		c = mix(c, vec3(0.27, 0.19, 0.17), smoothstep(0.56, 0.64, pfbm(sp * 1.2 + 12.0, 5)) * 0.75);     // old lava fields
		float salt = smoothstep(0.61, 0.65, pfbm(sp * 1.8 + 5.0, 5)) * (1.0 - smoothstep(0.1, 0.2, v));
		c = mix(c, vec3(0.94, 0.89, 0.8), salt * 0.85);
		c = mix(c, pal[0].rgb * 0.7, 1.0 - smoothstep(0.0, 0.04, v));                                       // canyon floors
		return mix(c, vec3(0.95, 0.92, 0.9), smoothstep(0.95, 0.97, polar(d, sp))) * grit;
	} else if (kind == 8) {
		float low = 1.0 - smoothstep(0.12, 0.24, v);
		vec3 c = mix(mix(pal[1].rgb, vec3(0.52, 0.27, 0.16), 0.5), pal[2].rgb, smoothstep(0.2, 0.55, v + (n - 0.5) * 0.5));
		c = mix(c, pal[3].rgb, smoothstep(0.55, 0.8, v));
		c = mix(c, vec3(0.2, 0.21, 0.24), low * 0.85);
		c = mix(c, vec3(0.3, 0.5, 0.45), smoothstep(0.6, 0.68, pfbm(sp * 2.0 + 8.0, 5)) * 0.6);          // verdigris
		c = mix(c, pal[4].rgb, clamp(craters(sp, 1.6, 0.4).y * n * 1.2, 0.0, 1.0));
		return c * (0.75 + 0.5 * n);
	} else if (kind == 9) {
		if (v <= 0.0) {
			float depth = max(sea - continents(sp), 0.0) / sea;
			return mix(mix(pal[4].rgb, pal[3].rgb, n) * 0.8, mix(pal[2].rgb, vec3(0.1, 0.32, 0.16), 0.65), smoothstep(0.005, 0.12, depth));
		}
		vec3 c = mix(vec3(0.25, 0.2, 0.14), pal[1].rgb, smoothstep(0.4, 0.6, n));
		c = mix(c, vec3(0.5, 0.36, 0.17), smoothstep(0.5, 0.6, pfbm(sp * 1.5 + 5.0, 5)) * 0.8);
		c = mix(c, vec3(0.47, 0.22, 0.36), smoothstep(0.58, 0.66, pfbm(sp * 2.0 + 13.0, 5)) * 0.8);     // fungus
		c = mix(c, pal[4].rgb * 0.95, 1.0 - smoothstep(0.05, 0.13, v));                                     // crusted shores
		return c * grit;
	}
	vec3 c = sramp(v * 1.3 + (n - 0.5) * 0.7 + 0.1, 0, 4);
	c = mix(c, mix(pal[3].rgb, vec3(0.8, 0.88, 0.95), 0.5), smoothstep(0.55, 0.64, pfbm(sp * 1.4 + 3.0, 5)) * 0.6);   // old frost
	c = mix(c, pal[5].rgb * 0.38, smoothstep(0.5, 0.62, pfbm(sp * 1.1 + 15.0, 5)) * 0.6);     // plains stained by the glow
	c = mix(c, pal[0].rgb * 0.7, smoothstep(0.55, 0.62, pfbm(sp * 0.9 + 21.0, 5)) * 0.8);       // dark basalt seas
	c += craters(sp, 2.0, 0.3).y * n * 0.35;
	return c * grit;
}

// h0: land(d)
vec3 normal_at(vec3 d, float h0) {
	vec3 up = abs(d.z) < 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 t1 = normalize(cross(up, d));
	vec3 t2 = cross(d, t1);
	float e = 3.0 / F;
	float h1 = land(normalize(d + t1 * e));
	float h2 = land(normalize(d + t2 * e));
	vec2 g = clamp(vec2(h1 - h0, h2 - h0) / e, vec2(-40.0), vec2(40.0));
	return normalize(d - (t1 * g.x + t2 * g.y) * relief * 0.07);
}

// Turn p round an axis.
vec3 spin_about(vec3 p, vec3 ax, float a) {
	return p * cos(a) + cross(ax, p) * sin(a) + ax * dot(ax, p) * (1.0 - cos(a));
}

// Weather: broken fields and long fronts, with a few great spiral storms.
float cloud_cover(vec3 d) {
	if (cloud_amt <= 0.0) {
		return 0.0;
	}
	float boost = 0.0;
	vec3 still = d;
	// spiral storms need open water to feed on
	for (int i = 0; i < (kind == 0 || kind == 9 ? 7 : 0); i++) {
		float a = pn_hash1(vec3(float(i), seed, 1.0)) * 6.283;
		float z = (i % 2 == 0 ? 0.42 : -0.42) + (pn_hash1(vec3(float(i), seed, 4.0)) - 0.5) * 0.5;
		vec3 c = vec3(vec2(cos(a), sin(a)) * sqrt(1.0 - z * z), z);
		float size = 0.06 + 0.1 * pn_hash1(vec3(float(i), seed, 7.0));
		float r = length(d - c) / size;
		if (r < 3.0) {
			float fall = smoothstep(3.0, 0.3, r);
			d = spin_about(d, c, (z > 0.0 ? 3.4 : -3.4) * fall * fall);
			boost += 0.17 * smoothstep(1.7, 0.5, r) - 0.5 * smoothstep(0.13, 0.07, r);
		}
	}
	vec3 cp = d * 2.6 + vec3(seed + 20.0);
	vec3 w = vec3(pfbm(cp * 1.1, 4), pfbm(cp * 1.1 + 3.7, 4), pfbm(cp * 1.1 + 8.3, 4)) - 0.5;
	float c = pfbm(cp + w * 2.2, 7);
	float streak = pfbm(vec3(cp.xy * 1.6, cp.z * 5.0) + w * 3.0, 5);
	c = c * 0.62 + streak * 0.38 + boost;
	// billows are not wound up with the storm, or they smear into lines
	float puffs = pfbm(still * 21.0 + w * 3.0, 5) - 0.5;
	float tufts = 0.5 - abs(gnoise(still * 58.0 + w * 5.0)) * 1.6;      // round heads, dark seams between them
	float th = 0.72 - cloud_amt * 0.42;
	return clamp((c + puffs * 0.5 + tufts * 0.11 - th) * 6.0, 0.0, 1.0);
}

float city_lights(vec3 d) {
	if (cities <= 0.0) {
		return 0.0;
	}
	vec3 sp = d * 2.3 + vec3(seed);
	bool seas = kind == 0 || kind == 4 || kind == 9;
	float h = seas ? continents(sp) : 1.0;
	if (seas && h < sea) {
		return 0.0;
	}
	float e = seas ? (h - sea) / (1.0 - sea) : 0.3;
	if (abs(d.z) > 0.82) {
		return 0.0;
	}
	// regions: coasts and lowlands, clustered into metro areas
	float region = smoothstep(0.45, 0.7, pfbm(sp * 2.4 + 7.0, 4)) * (1.0 - smoothstep(0.15, 0.45, e));
	region = max(region, smoothstep(0.62, 0.8, pfbm(sp * 3.1 + 2.0, 4)) * 0.6);
	vec3 v = pvoro(sp * 28.0);
	float town = smoothstep(0.45, 0.05, v.x) * step(0.3, v.z);
	vec3 v2 = pvoro(sp * 75.0);
	float spark = smoothstep(0.4, 0.05, v2.x) * step(0.45, v2.z);
	float sprawl = smoothstep(0.55, 0.75, pfbm(sp * 40.0, 3)) * 0.35;
	// roads: thin lit lines joining the regions
	float road = (1.0 - smoothstep(0.0, 0.05, pvoro(sp * 9.0).y)) * smoothstep(0.5, 0.58, pfbm(sp * 2.4 + 7.0, 4)) * 0.3;
	return clamp((region * (town + spark * 0.7 + sprawl) + road) * cities * 1.6, 0.0, 1.0);
}

// What glows by itself; h: land(d).
float emissive(vec3 d, float h) {
	vec3 sp = seeded(d);
	if (kind == 1) {
		// bright cracks between the plates of the molten sea, glowing vents
		if (h > 0.01) {
			return 0.0;
		}
		vec3 w = sp + (vec3(pfbm(sp * 7.0, 3), pfbm(sp * 7.0 + 3.0, 3), pfbm(sp * 7.0 + 6.0, 3)) - 0.5) * 0.25;
		float big = 1.0 - smoothstep(0.0, 0.09, pvoro(w * 12.0).y);
		float small = 1.0 - smoothstep(0.0, 0.14, pvoro(w * 38.0).y);
		float hot = smoothstep(0.35, 0.65, pfbm(sp * 3.0 + 4.0, 4));
		return clamp(0.08 + big * 0.75 + small * (0.1 + 0.5 * hot) + hot * 0.18, 0.0, 1.0);
	} else if (kind == 4) {
		// veins of light through the crystal plains
		float cp = crystal_plain(sp) * step(sea, continents(sp));
		vec3 c = pvoro(sp * 8.0);
		float spire = smoothstep(0.2, 0.0, c.x) * smoothstep(0.5, 0.9, c.z);
		return cp * clamp(spire * 0.7 + (1.0 - smoothstep(0.0, 0.05, c.y)) * 0.45, 0.0, 1.0);
	} else if (kind == 5) {
		return (1.0 - smoothstep(0.0, 0.1, h)) * 0.7;
	} else if (kind == 7) {
		// rifts, and an oval of aurora round each pole with rays along it
		float rift = 1.0 - smoothstep(0.003, 0.012, winding(sp * 1.2 + 5.0, 6));
		float ray = pfbm(vec3(normalize(d.xy + 1e-4) * 14.0, seed), 4);
		float oval = 0.46 + (pfbm(vec3(d.xy * 2.5, seed), 4) - 0.5) * 0.3;
		float a = length(d.xy) - oval;
		float curtain = (a > 0.0 ? exp(-a * (3.0 + ray * 14.0)) : exp(a * 45.0)) * smoothstep(0.25, 0.55, ray);
		return clamp(rift * 0.9 + curtain * 1.1, 0.0, 1.0);
	} else if (kind == 9) {
		return h <= 0.0 ? 0.1 : 0.0;
	}
	return 0.0;
}

// Specular mask: 1 = open water, less = ice, crystal, metal.
float spec_at(vec3 d, float h) {
	if (kind == 0 || kind == 4 || kind == 9) {
		float wet = h <= 0.0 ? 1.0 : 0.0;
		return kind == 4 ? max(wet, crystal_plain(seeded(d)) * 0.5) : wet;
	} else if (kind == 2) {
		return h <= 0.02 ? 1.0 : 0.22;
	} else if (kind == 8) {
		return 0.15;
	}
	return 0.0;
}

void fragment() {
	// the rect covers one face (plus its gutter) of the atlas
	vec2 uv = ((UV * (F + 2.0 * G) - G) / F) * 2.0 - 1.0;
	vec3 d = cube_dir(face_i, uv);
	if (layer == 0) {
		COLOR = vec4(albedo(d), 1.0);
	} else if (layer == 1) {
		float h = land(d);
		COLOR = vec4(normal_at(d, h) * 0.5 + 0.5, spec_at(d, h));
	} else if (layer == 3) {
		// highest ground in and around each 16x16-texel cell of the misc atlas,
		// so the voxel ray-march can stride over low ground (planet_hd.gdshader)
		vec2 px = 1.0 / vec2(textureSize(src, 0));
		float m = 0.0;
		for (int i = 0; i < 16; i++) {
			for (int j = 0; j < 16; j++) {
				m = max(m, textureLod(src, SCREEN_UV + (vec2(float(i), float(j)) - 7.5) * 3.0 * px, 0.0).a);
			}
		}
		COLOR = vec4(m, m, m, 1.0);
	} else {
		// alpha: terrain height for the voxel planet (planet_hd.gdshader)
		float h = land(d);
		COLOR = vec4(cloud_cover(d), city_lights(d), emissive(d, h), h);
	}
}
