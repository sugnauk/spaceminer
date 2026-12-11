shader_type canvas_item;
// Planet seen from above its pole, under the asteroid ring. Pixel-snapped to
// the shared sprite density, shaded in clean bands (no dithering), with a
// slowly turning surface, drifting clouds, emissive features, an atmosphere
// halo and city lights that spread across the night side as the ring clears.

uniform float res = 440.0;        // planet pixels across the quad
uniform float body = 0.88;        // planet radius / quad half-size
uniform int kind = 0;
uniform vec4 pal[8] : source_color;
uniform vec4 hi : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 cloud : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float cloud_amt = 0.0;
uniform float sea = 0.5;
uniform float seed = 0.0;
uniform float lights = 0.0;
uniform float edge_glow = 0.0;
uniform float spin = 0.006;
uniform vec3 light_dir = vec3(-0.55, -0.6, 0.58);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
				mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
			mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
				mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

float fbm(vec3 p, int oct) {
	float a = 0.5;
	float s = 0.0;
	float norm = 0.0;
	for (int i = 0; i < 6; i++) {
		if (i >= oct) {
			break;
		}
		s += a * vnoise(p);
		norm += a;
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s / norm;
}

// Voronoi: x = distance to nearest site, y = gap to the second, z = cell id.
vec3 voro(vec3 p) {
	vec3 b = floor(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float id = 0.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 c = b + vec3(float(x), float(y), float(z));
				vec3 site = c + vec3(hash(c), hash(c + 7.1), hash(c + 3.3));
				float d = length(site - p);
				if (d < f1) {
					f2 = f1;
					f1 = d;
					id = hash(c + 1.9);
				} else if (d < f2) {
					f2 = d;
				}
			}
		}
	}
	return vec3(f1, f2 - f1, id);
}

vec3 ramp(float v, int start, int count) {
	int i = start + int(clamp(v, 0.0, 0.999) * float(count));
	return pal[i].rgb;
}

vec3 turn(vec3 n, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec3(c * n.x - s * n.y, s * n.x + c * n.y, n.z);
}

void fragment() {
	vec2 cell = floor(UV * res);
	vec2 q = ((cell + 0.5) / res) * 2.0 - 1.0;
	float r = length(q) / body;
	vec3 L = normalize(light_dir);
	if (r > 1.0) {
		// atmosphere halo in three flat steps, brighter on the sunward limb
		float a = 1.0 - (r - 1.0) / 0.075;
		float side = clamp(dot(normalize(vec3(q, 0.0)), L) * 0.8 + 0.45, 0.12, 1.0);
		a = floor(clamp(a, 0.0, 1.0) * 3.0 + 0.5) / 3.0;
		COLOR = vec4(rim.rgb, a * 0.42 * side);
	} else {
		vec3 n = vec3(q / body, sqrt(max(0.0, 1.0 - r * r)));
		vec3 s = turn(n, TIME * spin);
		vec3 sp = s * 2.3 + vec3(seed);
		float h = fbm(sp, 5);
		float h2 = fbm(sp * 1.7 + 4.0, 3);
		vec3 col = pal[0].rgb;
		vec3 emit = vec3(0.0);
		float em = 0.0;
		bool land = false;
		if (kind == 0) {
			// oceans and continents, polar ice cap in the middle of the disc
			// small, ragged polar cap under the station
			float cap = 0.1 + (fbm(sp * 7.0 + 2.0, 5) - 0.5) * 0.2;
			if (r < cap) {
				col = r < cap - 0.035 ? pal[7].rgb : mix(pal[7].rgb, pal[2].rgb, 0.35);
			} else if (h < sea - 0.07) {
				col = pal[0].rgb;
			} else if (h < sea - 0.015) {
				col = pal[1].rgb;
			} else if (h < sea) {
				col = pal[2].rgb;
			} else {
				col = ramp((h - sea) / (1.0 - sea) * 2.0 + h2 * 0.35 - 0.15, 3, 4);
				land = true;
			}
		} else if (kind == 1) {
			// cooling crust split by glowing lava channels
			col = ramp(h * 1.1 + h2 * 0.2 - 0.15, 0, 4);
			float crack = abs(fbm(sp * 1.4 + 9.0, 4) - 0.5);
			if (crack < 0.017) {
				emit = crack < 0.007 ? pal[5].rgb : hi.rgb;
				em = 0.75 + 0.25 * sin(TIME * 2.0 + h * 20.0);
			}
			land = h > 0.45;
		} else if (kind == 2) {
			col = ramp(h * 1.1 + 0.1, 0, 4);
			if (abs(h2 - 0.5) < 0.014) {
				col = pal[4].rgb;
			}
			land = h > 0.55;
		} else if (kind == 3) {
			// latitude bands are rings around the pole; a vortex sits on it
			float colat = asin(clamp(r, 0.0, 1.0));
			float warp = (fbm(sp * vec3(1.0, 1.0, 3.0), 4) - 0.5) * 0.3;
			float v = sin((colat + warp) * 13.0) * 0.5 + 0.5;
			col = ramp(v * 0.75 + h2 * 0.3, 0, 5);
			float ang = atan(s.y, s.x);
			float swirl = sin(ang * 2.0 + log(max(r, 0.01)) * 7.0 - TIME * 0.4);
			if (r < 0.16 && swirl > 0.2) {
				col = mix(col, pal[0].rgb, 0.6);
			}
			if (length(s.xy - vec2(0.48, 0.22)) < 0.11 + warp * 0.2) {
				col = hi.rgb;
			}
		} else if (kind == 4) {
			// crystal facets / metal plates
			vec3 v = voro(sp * 1.6);
			col = ramp(v.z * 0.75 + h * 0.35, 0, 5);
			if (v.y < 0.06) {
				if (edge_glow > 0.5) {
					emit = hi.rgb;
					em = 0.6 + 0.4 * sin(TIME * 1.5 + v.z * 30.0);
				} else {
					col *= 0.55;
				}
			}
			land = true;
		} else if (kind == 5) {
			float w = fbm(sp + vec3(fbm(sp * 1.3, 3)) * 1.6 + vec3(0.0, 0.0, TIME * 0.02), 4);
			col = ramp(w * 1.3 - 0.15, 0, 5);
			if (abs(w - 0.5) < 0.012) {
				emit = hi.rgb;
				em = 0.9;
			}
			land = true;
		} else if (kind == 6) {
			float dune = sin(sp.x * 7.0 + h * 9.0) * 0.5 + 0.5;
			col = ramp(dune * 0.45 + h * 0.75 - 0.1, 0, 5);
			land = true;
		} else {
			// dark crust with an auroral oval circling the magnetic pole
			col = ramp(h * 1.2 - 0.1, 0, 4);
			float oval = 0.34 + (fbm(vec3(s.xy * 3.0, TIME * 0.05) + seed, 3) - 0.5) * 0.22;
			float d = abs(r - oval);
			if (d < 0.035) {
				emit = d < 0.014 ? pal[5].rgb : pal[4].rgb;
				em = 0.55 + 0.35 * sin(TIME * 1.7 + atan(n.y, n.x) * 5.0);
			}
			land = true;
		}
		if (cloud_amt > 0.0) {
			vec3 cs = turn(n, TIME * spin * 1.7);
			float c = fbm(cs * 3.1 + vec3(seed + 20.0), 4);
			if (c > 1.0 - cloud_amt * 0.5) {
				col = mix(col, cloud.rgb, c > 1.0 - cloud_amt * 0.32 ? 0.9 : 0.55);
				land = false;
			}
		}
		// banded terminator lighting, cool night side
		float lit = clamp(dot(n, L) * 0.95 + 0.22, 0.0, 1.0);
		float band = floor(lit * 5.0 + 0.35) / 5.0;
		vec3 shaded = col * mix(0.16, 1.0, band) + vec3(0.015, 0.025, 0.06) * (1.0 - band);
		if (n.z < 0.3 && lit > 0.35) {
			shaded = mix(shaded, rim.rgb, 0.28);
		}
		shaded = mix(shaded, emit, clamp(em, 0.0, 1.0));
		// civilisation: lights appear on dark land as the ring is cleared
		if (land && band < 0.45 && lights > 0.0) {
			float town = hash(floor(sp * 55.0));
			if (town < lights * 0.14 && fbm(sp * 6.0, 2) > 0.45) {
				shaded = town < lights * 0.04 ? vec3(1.0, 0.95, 0.8) : vec3(1.0, 0.8, 0.45);
			}
		}
		COLOR = vec4(shaded, 1.0);
	}
}
