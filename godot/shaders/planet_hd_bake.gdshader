shader_type canvas_item;
render_mode blend_disabled;
// Bakes one HD planet into a cube-sphere atlas (6 faces, 3 x 2), once per
// planet, in three passes (layer):
//   0: albedo rgb, height a
//   1: surface normal xyz (planet frame, 0..1), specular mask a (water, ice)
//   2: cloud cover r, city lights g, emissive b
// planet_hd.gdshader then only samples these, so it stays cheap every frame.
// Land is softly terraced into layers, so relief reads as stacked voxel strata
// under smooth light rather than flat pixel art.

#include "res://shaders/planet_noise.gdshaderinc"

uniform int layer = 0;
uniform float face_i = 0.0;       // which cube face this pass draws (one face per frame)
uniform float F = 512.0;          // texels per face edge
uniform float G = 8.0;            // gutter texels around each face (keeps mips from bleeding)
uniform int kind = 0;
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
	float sz = 0.25 + v.z * 0.3;
	float d = v.x / sz;
	float bowl = d < 1.0 ? (d * d - 1.0) * 0.6 : 0.0;
	float rim = exp(-pow((d - 1.0) * 4.0, 2.0)) * 0.35;
	return (bowl + rim) * amt * step(0.55, v.z);
}

// Warped continents, 0..1.
float continents(vec3 p) {
	vec3 w = vec3(pfbm(p * 0.9, 4), pfbm(p * 0.9 + 5.2, 4), pfbm(p * 0.9 + 9.1, 4)) - 0.5;
	float h = pfbm(p + w * 1.4, 7);
	return h;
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
		vec3 v = pvoro(sp * 1.6);
		return terr(v.z * 0.6 + pfbm(sp * 3.0, 4) * 0.4, 8.0) - (1.0 - smoothstep(0.0, 0.06, v.y)) * 0.15;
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
		float moist = pfbm(sp * 0.9 + 4.0, 5);
		if (h < sea) {
			float depth = (sea - h) / sea;
			spec = 1.0;
			vec3 c = mix(pal[2].rgb, pal[1].rgb, smoothstep(0.0, 0.06, depth));
			c = mix(c, pal[0].rgb, smoothstep(0.05, 0.35, depth));
			// polar sea ice
			float ice = smoothstep(0.95, 0.97, lat + (pfbm(sp * 6.0, 4) - 0.5) * 0.1);
			spec *= 1.0 - ice;
			return vec4(mix(c, pal[7].rgb, ice), 0.0);
		}
		float e = (h - sea) / (1.0 - sea);
		float r = relief_h(d);
		vec3 c = sramp(r * 0.7 + (0.5 - moist) * 1.3 + 0.15, 3, 4);
		c = mix(pal[2].rgb * 1.15, c, smoothstep(0.0, 0.025, e));   // beaches
		float snow = smoothstep(0.8, 0.9, r + lat * 0.08) + smoothstep(0.94, 0.96, lat + (pfbm(sp * 6.0, 4) - 0.5) * 0.08);
		c = mix(c, pal[7].rgb, clamp(snow, 0.0, 1.0));
		c *= 0.9 + 0.2 * pfbm(sp * 14.0, 3);
		return vec4(c, r);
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
		vec3 v = pvoro(sp * 1.6);
		vec3 c = sramp(v.z * 0.75 + pfbm(sp * 3.0, 4) * 0.35, 0, 5);
		if (edge_glow < 0.5) {
			c *= mix(0.5, 1.0, smoothstep(0.0, 0.05, v.y));
			spec = 0.6;
		} else {
			spec = 0.8;
		}
		return vec4(c, v.z);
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
	float h = kind == 0 ? continents(sp) : 1.0;
	if (kind == 0 && h < sea) {
		return 0.0;
	}
	float e = kind == 0 ? (h - sea) / (1.0 - sea) : 0.3;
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
	} else if (kind == 4 && edge_glow > 0.5) {
		vec3 v = pvoro(sp * 1.6);
		return 1.0 - smoothstep(0.0, 0.05, v.y);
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
		if (continents(sp) >= sea) {
			return 0.0;
		}
		return 1.0 - smoothstep(0.95, 0.97, abs(d.z) + (pfbm(sp * 6.0, 4) - 0.5) * 0.1);
	} else if (kind == 2) {
		return 0.35;
	} else if (kind == 4) {
		return edge_glow < 0.5 ? 0.6 : 0.8;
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
	} else {
		COLOR = vec4(cloud_cover(d), city_lights(d), emissive(d), 1.0);
	}
}
