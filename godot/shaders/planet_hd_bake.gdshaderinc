// Bakes one HD planet into a cube-sphere atlas (6 faces, 3 x 2), once per
// planet, in three passes (layer):
//   0: albedo rgb, height a
//   1: surface normal xyz (planet frame, 0..1), specular mask a (water, ice)
//   2: cloud cover r, city lights g, emissive b
// planet_hd.gdshader then only samples these, so it stays cheap every frame.
// Land is softly terraced into layers, so relief reads as stacked voxel strata
// under smooth light rather than flat pixel art.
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
uniform float edge_glow = 0.0;
uniform float relief = 0.7;       // 0 flat .. 1 strong terrain shading
uniform float terraces = 14.0;    // voxel strata across the height range
uniform float cities = 0.0;       // how built-up the land is (0..1)

// Smooth palette ramp over count entries from start.
vec3 sramp(float v, int start, int count) {
	float x = clamp(v, 0.0, 0.9999) * float(count - 1);
	int i = int(floor(x));
	return mix(pal[start + i].rgb, pal[start + min(i + 1, count - 1)].rgb, smoothstep(0.0, 1.0, fract(x)));
}

// Soft terraces: flat shelves joined by short slopes (stacked strata).
float terr(float h, float n) {
	float t = h * n;
	float f = fract(t);
	return (floor(t) + smoothstep(0.12, 0.88, f)) / n;
}

float craters(vec3 p, float scale, float amt) {
	if (amt <= 0.0) {
		return 0.0;
	}
	vec3 v = pvoro(p * scale);
	// kept well inside the Voronoi cell, so no crater is cut by a cell edge
	float sz = 0.12 + v.z * 0.16;
	float d = v.x / sz;
	float bowl = d < 1.0 ? (d * d - 1.0) * 0.6 : 0.0;
	float rim = exp(-pow((d - 1.0) * 4.0, 2.0)) * 0.35 * (1.0 - smoothstep(1.2, 1.5, d));
	return (bowl + rim) * amt * smoothstep(0.5, 0.6, v.z);
}

// Warped continents, 0..1.
float continents(vec3 p) {
	vec3 w = vec3(pfbm(p * 0.9, 4), pfbm(p * 0.9 + 5.2, 4), pfbm(p * 0.9 + 9.1, 4)) - 0.5;
	float h = pfbm(p + w * 1.4, 7);
	return h;
}

// Crystal plains on the crystal world: broad lavender regions of faceted
// mineral, 0..1 (needs continents()).
float crystal_plain(vec3 sp) {
	return smoothstep(0.5, 0.6, pfbm(sp * 1.2 + 3.0, 5));
}

// How much of this texel is land (0 sea .. 1 land), blended across about one
// texel so coastlines bake anti-aliased instead of as a staircase.
float coast_k(vec3 d, float h) {
	vec3 up = abs(d.z) < 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 t1 = normalize(cross(up, d));
	vec3 t2 = cross(d, t1);
	float e = 1.0 / F;
	float h1 = continents(normalize(d + t1 * e) * 2.3 + vec3(seed));
	float h2 = continents(normalize(d + t2 * e) * 2.3 + vec3(seed));
	float w = max(length(vec2(h1 - h, h2 - h)) * 0.75, 1e-5);
	return smoothstep(sea - w, sea + w, h);
}

// Volcano field: broad cones with a summit caldera, one per big Voronoi cell.
float volcanoes(vec3 p, float scale) {
	vec3 v = pvoro(p * scale);
	float sz = 0.32 + v.z * 0.22;
	float d = v.x / sz;
	float cone = max(1.0 - d, 0.0);
	cone = cone * cone * (3.0 - 2.0 * cone);
	float pit = smoothstep(0.2, 0.1, d) * 0.5;          // the caldera
	return max(cone - pit, 0.0) * smoothstep(0.25, 0.45, v.z);
}

// Narrow winding canyons (1 in the gorge, 0 outside).
float canyons(vec3 p, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(pfbm(p, 5) - 0.5));
}

// Voxel planet terrain, 0..1 in blocks above the smooth base sphere (sea
// level, or the low plains of a dry world). Built for blocks: big designed
// landforms per world type, so each reads at a glance from orbit.
float vox_h(vec3 d) {
	vec3 sp = d * 2.3 + vec3(seed);
	float lat = abs(d.z);
	float cap = smoothstep(0.95, 0.97, lat + (pfbm(sp * 6.0, 4) - 0.5) * 0.1);
	if (kind == 0 || kind == 4) {
		// continents rise from the sea in a low coastal shelf, then hills, then
		// ridged mountain ranges; polar ice stands up as a shelf over the sea
		float h = continents(sp);
		float ice = cap * 0.14;
		if (h < sea) return ice;
		float e = (h - sea) / (1.0 - sea);
		float m = pridge(sp * 2.2 + 3.0, 6);
		float range = m * m * m * smoothstep(0.04, 0.35, e);
		float v = 0.06 + e * 0.35 + range * 0.8;
		if (kind == 4) {
			// crystal spires stand out of the crystal plains
			vec3 c = pvoro(sp * 9.0);
			v += smoothstep(0.32, 0.0, c.x) * smoothstep(0.55, 0.9, c.z) * 0.6 * crystal_plain(sp);
		}
		return clamp(max(v, ice + 0.06), 0.0, 1.0);
	} else if (kind == 1) {
		// dark lava plains, tall volcanoes with calderas, broken ridges, and
		// lava rivers cut down to the base
		float v = 0.06 + pfbm(sp * 1.1, 3) * 0.16 + pridge(sp * 1.6, 3) * 0.12;
		v += volcanoes(sp, 0.75) * 0.9 + volcanoes(sp + 5.0, 1.8) * 0.4;
		float crack = abs(pfbm(sp * 1.4 + 9.0, 4) - 0.5);
		v *= smoothstep(0.004, 0.02, crack);
		return clamp(v, 0.0, 1.0);
	} else if (kind == 2) {
		// a thick ice sheet split by deep crevasses, with pressure ridges and
		// the poles piled highest
		float sheet = smoothstep(0.38, 0.62, pfbm(sp * 0.8, 3));
		float v = 0.12 + floor(sheet * 3.0 + 0.5) / 3.0 * 0.45 + pow(pridge(sp * 1.6, 3), 4.0) * 0.4 + cap * 0.25;
		v *= 1.0 - canyons(sp * 1.1 + 4.0, 0.02) * 0.9;
		return clamp(v + craters(sp, 2.5, 0.2), 0.0, 1.0);
	} else if (kind == 6) {
		// mesas and buttes in three tiers, cut by winding canyons, over dunes
		float m = smoothstep(0.42, 0.62, pfbm(sp * 1.3 + 2.0, 4));
		float v = floor(m * 3.0 + 0.3) / 3.0 * 0.75;
		float dune = pridge(vec3(sp.x * 5.0, sp.y * 0.8, sp.z * 5.0), 2);
		v += 0.04 + dune * dune * 0.1;
		v *= 1.0 - canyons(sp * 1.1 + 7.0, 0.03);
		return clamp(v + craters(sp, 2.2, 0.25), 0.0, 1.0);
	} else if (kind == 8) {
		// iron world: bronze highland plateaus over dark basins, deep craters
		float e = smoothstep(0.38, 0.62, continents(sp));
		float v = 0.08 + floor(e * 3.0 + 0.5) / 3.0 * 0.35 + pow(pridge(sp * 2.0, 3), 2.0) * e * 0.4;
		return clamp(v + craters(sp, 2.2, 0.5) + craters(sp + 7.0, 6.0, 0.15), 0.0, 1.0);
	} else if (kind == 5) {
		// anomalous: a labyrinth of tall swirling walls
		vec3 w = sp + vec3(pfbm(sp * 1.3, 3)) * 1.6;
		float r = pridge(w * 1.2, 3);
		return clamp(0.06 + smoothstep(0.6, 0.8, r) * 0.75 + pfbm(w, 3) * 0.1, 0.0, 1.0);
	} else if (kind == 3) {
		return 0.0;
	}
	// rogue and magnetic: an old cratered crust, craters on craters
	float v = 0.35 + (pfbm(sp * 1.0, 3) - 0.5) * 0.4 + pow(pridge(sp * 1.7, 3), 3.0) * 0.25;
	return clamp(v + craters(sp, 1.5, 0.7) + craters(sp + 11.0, 3.5, 0.35) + craters(sp + 3.0, 8.0, 0.15), 0.0, 1.0);
}

// Height used for shading (and stored in layer 0), 0..1. Water is flat.
float relief_h(vec3 d) {
	vec3 sp = d * 2.3 + vec3(seed);
	if (kind == 0) {
		float h = continents(sp);
		if (h < sea) {
			return 0.0;
		}
		float e = (h - sea) / (1.0 - sea);
		float m = pridge(sp * 2.2 + 3.0, 6) * smoothstep(0.05, 0.4, e);
		return terr(clamp(e * 0.75 + m * 0.45, 0.0, 1.0), terraces);
	} else if (kind == 1) {
		float h = pfbm(sp * 1.2, 7) * 0.7 + pridge(sp * 1.8, 5) * 0.4;
		float crack = abs(pfbm(sp * 1.4 + 9.0, 5) - 0.5);
		h -= (1.0 - smoothstep(0.0, 0.03, crack)) * 0.25;
		return terr(clamp(h, 0.0, 1.0), terraces) + craters(sp, 3.0, 0.08);
	} else if (kind == 2) {
		float h = pfbm(sp * 1.1, 7) * 0.8 + pridge(sp * 2.6, 4) * 0.25;
		float crack = abs(pfbm(sp * 1.7 + 4.0, 5) - 0.5);
		h -= (1.0 - smoothstep(0.0, 0.02, crack)) * 0.12;
		return terr(clamp(h, 0.0, 1.0), terraces * 0.7) + craters(sp, 4.0, 0.06);
	} else if (kind == 3) {
		float colat = acos(clamp(d.z, -1.0, 1.0));
		float warp = (pfbm(sp * vec3(1.0, 1.0, 3.0), 5) - 0.5) * 0.35;
		return sin((colat + warp) * 13.0) * 0.5 + 0.5;
	} else if (kind == 4) {
		// crystal world: rocky continents, mineral seas, faceted crystal plains
		float h = continents(sp);
		if (h < sea) {
			return 0.0;
		}
		float e = (h - sea) / (1.0 - sea);
		float m = pridge(sp * 2.4 + 3.0, 6) * smoothstep(0.05, 0.4, e);
		float facet = pvoro(sp * 24.0).z * 0.05 * crystal_plain(sp);
		return terr(clamp(e * 0.7 + m * 0.5, 0.0, 1.0), terraces) + facet;
	} else if (kind == 8) {
		// iron world: dark smooth basalt basins, rusted bronze highlands, craters
		float h = continents(sp);
		float e = smoothstep(0.38, 0.62, h);
		float m = pridge(sp * 2.2, 5) * e;
		return terr(clamp(e * 0.6 + m * 0.35, 0.0, 1.0), terraces) + craters(sp, 3.0, 0.16) + craters(sp + 7.0, 8.0, 0.05);
	} else if (kind == 5) {
		float w = pfbm(sp + vec3(pfbm(sp * 1.3, 4)) * 1.6, 6);
		return w;
	} else if (kind == 6) {
		float h = pfbm(sp, 6);
		float dune = pridge(vec3(sp.x * 5.0 + h * 6.0, sp.y * 0.8, sp.z * 5.0), 3) * 0.25;
		float mesa = terr(smoothstep(0.55, 0.75, pfbm(sp * 1.6 + 2.0, 6)), 5.0) * 0.6;
		return clamp(h * 0.4 + dune + mesa, 0.0, 1.0) + craters(sp, 3.0, 0.05);
	}
	float h = pfbm(sp * 1.2, 7) * 0.8 + pridge(sp * 2.0, 4) * 0.25;
	return terr(clamp(h, 0.0, 1.0), terraces) + craters(sp, 3.5, 0.18) + craters(sp + 11.0, 9.0, 0.06);
}

// Layer 0 albedo and layer 1 specular mask.
vec4 albedo(vec3 d, out float spec) {
	vec3 sp = d * 2.3 + vec3(seed);
	spec = 0.0;
	float lat = abs(d.z);
	if (kind == 0) {
		float h = continents(sp);
		float k = coast_k(d, h);
		float moist = pfbm(sp * 0.9 + 4.0, 5);
		vec3 sea_c = pal[0].rgb;
		if (k < 1.0) {
			float depth = max(sea - h, 0.0) / sea;
			vec3 c = mix(pal[2].rgb, pal[1].rgb, smoothstep(0.0, 0.06, depth));
			c = mix(c, pal[0].rgb, smoothstep(0.05, 0.35, depth));
			// polar sea ice
			float ice = smoothstep(0.95, 0.97, lat + (pfbm(sp * 6.0, 4) - 0.5) * 0.1);
			spec = (1.0 - ice) * (1.0 - k);
			sea_c = mix(c, pal[7].rgb, ice);
			if (k <= 0.0) {
				return vec4(sea_c, 0.0);
			}
		}
		float e = max(h - sea, 0.0) / (1.0 - sea);
		float r = relief_h(d);
		vec3 c = sramp(r * 0.7 + (0.5 - moist) * 1.3 + 0.15, 3, 4);
		c = mix(pal[2].rgb * 1.15, c, smoothstep(0.0, 0.025, e));   // beaches
		float snow = smoothstep(0.8, 0.9, r + lat * 0.08) + smoothstep(0.94, 0.96, lat + (pfbm(sp * 6.0, 4) - 0.5) * 0.08);
		c = mix(c, pal[7].rgb, clamp(snow, 0.0, 1.0));
		c *= 0.9 + 0.2 * pfbm(sp * 14.0, 3);
		return vec4(mix(sea_c, c, k), r);
	} else if (kind == 1) {
		float r = relief_h(d);
		vec3 c = sramp(r * 1.1 + pfbm(sp * 4.0, 3) * 0.25 - 0.1, 0, 4);
		return vec4(c, clamp(r, 0.0, 1.0));
	} else if (kind == 2) {
		float r = relief_h(d);
		vec3 c = sramp(r * 1.1 + 0.08, 0, 4);
		float crack = abs(pfbm(sp * 1.7 + 4.0, 5) - 0.5);
		c = mix(mix(pal[4].rgb, c, 0.35), c, smoothstep(0.002, 0.012, crack));
		spec = 0.35;
		return vec4(c, clamp(r, 0.0, 1.0));
	} else if (kind == 3) {
		float colat = acos(clamp(d.z, -1.0, 1.0));
		float warp = (pfbm(sp * vec3(1.0, 1.0, 3.0), 5) - 0.5) * 0.35;
		float fine = pfbm(vec3(sp.xy * 2.0, colat * 30.0), 5);
		float v = sin((colat + warp) * 13.0) * 0.5 + 0.5;
		vec3 c = sramp(v * 0.7 + fine * 0.35, 0, 5);
		// polar vortex and a great storm
		float ang = atan(d.y, d.x);
		float pr = length(d.xy);
		float swirl = sin(ang * 2.0 + log(max(pr, 0.01)) * 7.0);
		c = mix(c, pal[0].rgb, smoothstep(0.2, 0.0, pr) * smoothstep(0.0, 0.6, swirl) * 0.6);
		vec2 sc = d.xy - vec2(0.48, 0.22);
		float st = length(sc * vec2(1.0, 1.6)) / (0.11 + warp * 0.2);
		float sa = atan(sc.y, sc.x) + st * 3.0;
		c = mix(c, mix(hi.rgb, hi.rgb * 1.3, 0.5 + 0.5 * sin(sa * 3.0)), smoothstep(1.0, 0.7, st));
		return vec4(c, v);
	} else if (kind == 4) {
		float h = continents(sp);
		float k = coast_k(d, h);
		vec3 sea_c = pal[0].rgb;
		float sea_s = 0.0;
		if (k < 1.0) {
			// violet mineral seas, teal in the shallows
			float depth = max(sea - h, 0.0) / sea;
			vec3 c = mix(mix(pal[2].rgb, vec3(0.3, 0.7, 0.75), 0.5), pal[1].rgb * 0.8, smoothstep(0.0, 0.06, depth));
			c = mix(c, pal[0].rgb * 0.7, smoothstep(0.05, 0.3, depth));
			float ice = smoothstep(0.97, 0.985, lat + (pfbm(sp * 6.0, 4) - 0.5) * 0.1);
			sea_s = 1.0 - ice;
			sea_c = mix(c, pal[4].rgb, ice);
			if (k <= 0.0) {
				spec = sea_s;
				return vec4(sea_c, 0.0);
			}
		}
		float r = relief_h(d);
		float n = pfbm(sp * 6.0, 4);
		vec3 rock = mix(vec3(0.27, 0.25, 0.3), pal[0].rgb, 0.4) * (0.7 + 0.6 * n);
		rock = mix(rock, vec3(0.42, 0.38, 0.4), smoothstep(0.4, 0.8, r) * 0.6);
		float cp = crystal_plain(sp);
		vec3 v = pvoro(sp * 24.0);
		vec3 gem = sramp(0.45 + v.z * 0.4 + n * 0.2, 0, 5) * (0.9 + 0.2 * smoothstep(0.0, 0.15, v.y));
		vec3 c = mix(rock, gem, cp);
		float snow = smoothstep(0.97, 0.985, lat + (pfbm(sp * 6.0, 4) - 0.5) * 0.08) + smoothstep(0.86, 0.94, r);
		c = mix(c, mix(pal[4].rgb, vec3(0.92), 0.5), clamp(snow, 0.0, 1.0));
		spec = mix(sea_s, cp * (0.5 + 0.3 * v.z), k);
		return vec4(mix(sea_c, c, k), r);
	} else if (kind == 8) {
		float r = relief_h(d);
		float h = pfbm(sp * 3.0, 4);
		float low = 1.0 - smoothstep(0.38, 0.5, continents(sp));
		vec3 basalt = mix(vec3(0.17, 0.17, 0.19), pal[0].rgb, 0.4) * (0.8 + 0.4 * h);
		vec3 rust = mix(pal[1].rgb, vec3(0.55, 0.3, 0.18), 0.35) * (0.8 + 0.4 * h);
		vec3 c = mix(rust, pal[2].rgb, smoothstep(0.4, 0.75, r) * 0.7);
		c = mix(c, pal[3].rgb, smoothstep(0.75, 0.95, r) * 0.5);
		c = mix(c, basalt, low);
		float frost = smoothstep(0.97, 0.985, lat + (pfbm(sp * 6.0, 4) - 0.5) * 0.08);
		c = mix(c, vec3(0.85, 0.82, 0.78), frost);
		spec = low * 0.45 + 0.12;
		return vec4(c, clamp(r, 0.0, 1.0));
	} else if (kind == 5) {
		float w = relief_h(d);
		return vec4(sramp(w * 1.3 - 0.15, 0, 5), w);
	} else if (kind == 6) {
		float r = relief_h(d);
		vec3 c = sramp(r * 0.9 + pfbm(sp * 5.0, 3) * 0.3, 0, 5);
		return vec4(c, clamp(r, 0.0, 1.0));
	}
	float r = relief_h(d);
	return vec4(sramp(r * 1.2 - 0.05, 0, 4), clamp(r, 0.0, 1.0));
}

vec3 normal_at(vec3 d) {
	float k = relief;
	if (kind == 3) {
		k *= 0.15;
	}
	if (k <= 0.0) {
		return d;
	}
	vec3 up = abs(d.z) < 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 t1 = normalize(cross(up, d));
	vec3 t2 = cross(d, t1);
	float e = 1.5 / F;
	float h0 = relief_h(d);
	float h1 = relief_h(normalize(d + t1 * e));
	float h2 = relief_h(normalize(d + t2 * e));
	vec2 g = vec2(h1 - h0, h2 - h0) / e;
	return normalize(d - (t1 * g.x + t2 * g.y) * k * 0.022);
}

float cloud_cover(vec3 d) {
	if (cloud_amt <= 0.0) {
		return 0.0;
	}
	vec3 cp = d * 2.6 + vec3(seed + 20.0);
	// latitude-stretched swirls, warped twice so they curl like weather
	vec3 w = vec3(pfbm(cp * 1.1, 4), pfbm(cp * 1.1 + 3.7, 4), pfbm(cp * 1.1 + 8.3, 4)) - 0.5;
	float c = pfbm(cp + w * 2.2, 7);
	float streak = pfbm(vec3(cp.x * 3.0, cp.y * 3.0, cp.z * 9.0) + w * 3.0, 4);
	c = c * 0.8 + streak * 0.25;
	float th = 1.0 - cloud_amt * 0.92;
	float body = smoothstep(th - 0.02, th + 0.12, c);
	// wispy edges: fine detail eats into the cover
	float fine = pfbm(cp * 9.0 + w * 4.0, 4);
	return clamp(body * (0.75 + fine * 0.5) - (1.0 - body) * 0.0, 0.0, 1.0) * smoothstep(th - 0.04, th + 0.02, c + (fine - 0.5) * 0.08);
}

float city_lights(vec3 d) {
	if (cities <= 0.0) {
		return 0.0;
	}
	vec3 sp = d * 2.3 + vec3(seed);
	bool seas = kind == 0 || kind == 4;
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
	return clamp(region * (town + spark * 0.7 + sprawl) * cities * 1.6, 0.0, 1.0);
}

float emissive(vec3 d) {
	vec3 sp = d * 2.3 + vec3(seed);
	if (kind == 1) {
		float crack = abs(pfbm(sp * 1.4 + 9.0, 5) - 0.5);
		float pools = smoothstep(0.32, 0.25, pfbm(sp * 1.2, 7)) * 0.7;
		return max(1.0 - smoothstep(0.0, 0.022, crack), pools);
	} else if (kind == 4) {
		// crystal plains give off a faint glow, seen on the night side
		float h = continents(sp);
		return h < sea ? 0.0 : crystal_plain(sp) * pvoro(sp * 24.0).z * 0.35;
	} else if (kind == 5) {
		float w = relief_h(d);
		return 1.0 - smoothstep(0.0, 0.02, abs(w - 0.5));
	} else if (kind == 7) {
		float pr = length(d.xy) * (d.z < 0.0 ? -1.0 : 1.0);
		float oval = 0.34 + (pfbm(vec3(d.xy * 3.0, 0.0) + seed, 4) - 0.5) * 0.22;
		float a = abs(pr - oval);
		return (1.0 - smoothstep(0.0, 0.05, a)) * (0.6 + 0.4 * pfbm(sp * 8.0, 3));
	}
	return 0.0;
}

// Cheap specular mask for the normal pass (water, ice, polished plates).
float spec_at(vec3 d) {
	if (kind == 0) {
		vec3 sp = d * 2.3 + vec3(seed);
		float h = continents(sp);
		if (h >= sea + 0.05) {
			return 0.0;
		}
		return (1.0 - coast_k(d, h)) * (1.0 - smoothstep(0.95, 0.97, abs(d.z) + (pfbm(sp * 6.0, 4) - 0.5) * 0.1));
	} else if (kind == 2) {
		return 0.35;
	} else if (kind == 4) {
		float s0;
		return albedo(d, s0).a * 0.0 + s0;
	} else if (kind == 8) {
		vec3 sp = d * 2.3 + vec3(seed);
		return (1.0 - smoothstep(0.38, 0.5, continents(sp))) * 0.45 + 0.12;
	}
	return 0.0;
}

void fragment() {
	// the rect covers one face (plus its gutter) of the atlas
	vec2 uv = ((UV * (F + 2.0 * G) - G) / F) * 2.0 - 1.0;
	vec3 d = cube_dir(face_i, uv);
	if (layer == 0) {
		float s;
		COLOR = albedo(d, s);
	} else if (layer == 1) {
		COLOR = vec4(normal_at(d) * 0.5 + 0.5, spec_at(d));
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
		COLOR = vec4(cloud_cover(d), city_lights(d), emissive(d), vox_h(d));
	}
}
