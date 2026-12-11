shader_type canvas_item;
// HD-2D planet. A pixel-snapped sphere (one shading sample per planet pixel,
// so it keeps its pixel-art grain) lit like a cinematic matte painting:
// domain-warped continents with biomes and snow-capped ranges, swirling
// cloud decks with cyclones that cast shadows, Rayleigh-style atmospheric
// scattering (bright cyan limb, warm terminator, soft outer glow), ocean
// sun glint, and city lights on the night side. Gas giants get turbulent
// sheared bands and a great storm. Used for the world planet (seen from
// above its pole, under the ring) and for distant backdrop giants (tilted).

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
uniform float relief = 0.6;       // strength of terrain bump lighting
uniform float ring_in = 1.7;      // ring inner edge in planet radii
uniform float ring_out = 2.3;     // ring outer edge in planet radii
uniform float ring_h = 1.3;       // height of the ring plane above the planet centre, planet radii
uniform float ring_seed = 0.0;
uniform float clear = 0.0;        // ring clearance: its shadow fades with the dust
uniform float tilt = 0.0;         // view tilt (radians): 0 = looking down the pole
uniform int quality = 2;          // 0 low, 1 medium, 2 high (octave budget)
uniform float atmo = 1.0;         // atmosphere strength (0 = airless)
uniform float storm = 1.0;        // cyclone / great-storm strength
uniform float base_lights = 0.18; // city lights present before any clearing (inhabited worlds)
uniform float levels = 14.0;      // light quantisation steps (pixel-art banding)
uniform float fade = 1.0;         // overall opacity (backdrop planets)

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

int octs(int want) {
	return quality >= 2 ? want : (quality == 1 ? max(2, want - 1) : max(2, want - 2));
}

float fbm(vec3 p, int oct) {
	float a = 0.5;
	float s = 0.0;
	float norm = 0.0;
	for (int i = 0; i < 7; i++) {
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

// ridged multifractal: sharp crests for mountain ranges
float ridged(vec3 p, int oct) {
	float a = 0.5;
	float s = 0.0;
	float norm = 0.0;
	float prev = 1.0;
	for (int i = 0; i < 6; i++) {
		if (i >= oct) {
			break;
		}
		float n = 1.0 - abs(vnoise(p) * 2.0 - 1.0);
		n *= n;
		s += a * n * prev;
		prev = n;
		norm += a;
		p = p * 2.1 + vec3(3.1, 1.3, 7.7);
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
	float x = clamp(v, 0.0, 0.999) * float(count - 1);
	int i = start + int(floor(x));
	int j = min(i + 1, start + count - 1);
	return mix(pal[i].rgb, pal[j].rgb, smoothstep(0.25, 0.75, fract(x)));
}

float rh1(float x) {
	return fract(sin(x * 127.1 + ring_seed * 3.7) * 43758.5453);
}

float rn1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(rh1(i), rh1(i + 1.0), f);
}

// Same radial lanes as ring.gdshader, so the shadow matches the dust.
float ring_density(float d) {
	float x = (d - ring_in) / (ring_out - ring_in);
	if (x < -0.06 || x > 1.06) {
		return 0.0;
	}
	float v = rn1(x * 6.0) * 0.4 + rn1(x * 28.0) * 0.4 + rn1(x * 95.0) * 0.25;
	v *= smoothstep(-0.06, 0.08, x) * (1.0 - smoothstep(0.92, 1.06, x));
	v *= smoothstep(0.08, 0.2, abs(fract(x * 4.3 + 0.37) - 0.5));
	return v;
}

vec3 turn(vec3 n, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec3(c * n.x - s * n.y, s * n.x + c * n.y, n.z);
}

// rotate p about unit axis k by angle a (Rodrigues)
vec3 rot_axis(vec3 p, vec3 k, float a) {
	float c = cos(a);
	float s = sin(a);
	return p * c + cross(k, p) * s + k * dot(k, p) * (1.0 - c);
}

// Twist the sample point around storm centres so cloud decks spiral.
vec3 cyclones(vec3 p, float sd) {
	vec3 q = p;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float lon = sd * 1.7 + fi * 2.3;
		float lat = 0.25 + 0.5 * fract(sd * 0.37 + fi * 0.41);
		vec3 c = normalize(vec3(cos(lon) * cos(lat), sin(lon) * cos(lat), sin(lat) * (i == 1 ? -1.0 : 1.0)));
		float d = length(q - c);
		float r = 0.2 + 0.1 * fi;
		float w = exp(-d * d / (r * r));
		q = rot_axis(q, c, w * storm * (5.0 - fi) * (mod(fi, 2.0) < 0.5 ? 1.0 : -1.0));
	}
	return q;
}

// ordered 4x4 dither threshold for the pixel grid
float bayer(vec2 c) {
	vec2 m = mod(c, 4.0);
	int i = int(m.x) + int(m.y) * 4;
	float b[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return b[i] / 16.0 - 0.47;
}

vec3 quant(vec3 c, float n, float d) {
	return floor(c * n + 0.5 + d * 0.6) / n;
}

void fragment() {
	vec2 cell = floor(UV * res);
	vec2 q = ((cell + 0.5) / res) * 2.0 - 1.0;
	float r = length(q) / body;
	float dth = bayer(cell);
	vec3 L = normalize(light_dir);
	float ct = cos(tilt);
	float st = sin(tilt);
	vec3 Lp = vec3(L.x, L.y * ct + L.z * st, -L.y * st + L.z * ct);
	vec3 sunset = vec3(1.0, 0.48, 0.2);
	if (r > 1.0) {
		// outer atmosphere: exponential glow, brightest on the sunward limb,
		// warm where the terminator meets the limb
		float h = r - 1.0;
		vec2 dir = normalize(q);
		float side = dot(dir, normalize(L.xy + vec2(1e-4)));
		float sunw = clamp(side * 0.6 + 0.5, 0.0, 1.0);
		float glow = exp(-h * 38.0) * 0.95 + exp(-h * 11.0) * 0.28;
		glow *= mix(0.18, 1.0, sunw * sunw) * atmo;
		vec3 c = mix(rim.rgb, vec3(0.75, 0.95, 1.0), exp(-h * 60.0) * 0.6);
		c = mix(c, sunset, smoothstep(0.55, 0.0, abs(side + 0.05)) * 0.45 * exp(-h * 25.0));
		float a = clamp(glow, 0.0, 1.0);
		a = floor(a * 10.0 + 0.5 + dth) / 10.0;
		COLOR = vec4(c * 1.15, a * fade);
	} else {
		// view-space normal, then into the planet's frame (pole tipped toward
		// the top of the screen by the view tilt); light and view follow
		vec3 nv = vec3(q / body, sqrt(max(0.0, 1.0 - r * r)));
		vec3 n = vec3(nv.x, nv.y * ct + nv.z * st, -nv.y * st + nv.z * ct);
		L = Lp;
		vec3 V = vec3(0.0, st, ct);
		float pr = length(n.xy) * (n.z < 0.0 ? 2.0 : 1.0);
		vec3 s = turn(n, TIME * spin);
		vec3 sp = s * 2.3 + vec3(seed);
		float h = 0.5;
		float h2 = fbm(sp * 1.7 + 4.0, octs(3));
		vec3 col = pal[0].rgb;
		vec3 emit = vec3(0.0);
		float em = 0.0;
		bool land = false;
		bool water = false;
		float rough = 0.0;         // extra relief for mountains
		float gloss = 0.0;
		if (kind == 0) {
			// continents: domain-warped fbm so coastlines meander
			vec3 wv = vec3(fbm(sp * 0.9 + 11.0, octs(3)), fbm(sp * 0.9 + 23.0, octs(3)), fbm(sp * 0.9 + 37.0, octs(3))) - 0.5;
			vec3 cp = sp + wv * 1.25;
			h = fbm(cp, octs(6));
			float mtn = ridged(cp * 2.2 + 5.0, octs(4));
			float lat = abs(n.z);                       // 1 at the pole (screen centre when top-down)
			float moist = fbm(sp * 1.3 + 51.0, octs(3));
			float cap = 0.86 + (fbm(sp * 5.0 + 2.0, octs(4)) - 0.5) * 0.12;
			if (h < sea) {
				// ocean depth gradient with a bright shelf along the coast
				float dpt = clamp((sea - h) / 0.16, 0.0, 1.0);
				col = mix(pal[2].rgb, pal[1].rgb, smoothstep(0.0, 0.25, dpt));
				col = mix(col, pal[0].rgb, smoothstep(0.25, 1.0, dpt));
				water = true;
				gloss = 1.0;
				if (lat > cap + 0.03) {
					col = mix(pal[7].rgb, pal[2].rgb, 0.25);  // pack ice
					water = false;
				}
			} else {
				land = true;
				float e = (h - sea) / (1.0 - sea);
				float temp = 1.0 - lat * 0.95 - e * 0.55 + (moist - 0.5) * 0.15;
				vec3 forest = mix(pal[3].rgb, pal[3].rgb * vec3(0.7, 0.85, 0.7), 0.4);
				vec3 grass = pal[4].rgb;
				vec3 steppe = pal[5].rgb;
				vec3 desert = mix(pal[6].rgb, vec3(0.86, 0.7, 0.47), 0.45);
				vec3 tundra = mix(pal[5].rgb, vec3(0.55, 0.55, 0.5), 0.6);
				col = mix(desert, steppe, smoothstep(0.32, 0.45, moist));
				col = mix(col, grass, smoothstep(0.45, 0.55, moist));
				col = mix(col, forest, smoothstep(0.56, 0.66, moist));
				// beaches and lowland
				col = mix(mix(pal[6].rgb, vec3(0.85, 0.8, 0.6), 0.5), col, smoothstep(0.0, 0.035, e));
				col = mix(col, tundra, smoothstep(0.45, 0.25, temp));
				// mountain ranges: rock then snow
				float m = smoothstep(0.42, 0.75, mtn) * smoothstep(0.04, 0.25, e);
				col = mix(col, vec3(0.46, 0.42, 0.38), m * 0.85);
				rough = m;
				float snow = smoothstep(0.62, 0.8, mtn * 0.6 + e * 0.6 + lat * 0.5) * smoothstep(0.1, 0.3, e) + smoothstep(0.3, 0.12, temp);
				col = mix(col, pal[7].rgb, clamp(snow, 0.0, 1.0) * 0.92);
				h = 0.5 + e * 0.5 + m * 0.25;
			}
			if (lat > cap) {
				col = mix(col, pal[7].rgb, smoothstep(cap, cap + 0.02, lat));
				land = false;
				water = false;
			}
		} else if (kind == 1) {
			// cooling crust split by glowing lava channels, active calderas
			h = fbm(sp, octs(5));
			col = ramp(h * 1.1 + h2 * 0.2 - 0.15, 0, 4);
			float crack = abs(fbm(sp * 1.4 + 9.0, octs(4)) - 0.5);
			float glow = smoothstep(0.03, 0.0, crack);
			emit = mix(hi.rgb, pal[5].rgb, smoothstep(0.012, 0.0, crack));
			em = glow * (0.75 + 0.25 * sin(TIME * 2.0 + h * 20.0));
			vec3 vv = voro(sp * 1.1 + 3.0);
			float cal = smoothstep(0.16, 0.05, vv.x) * step(0.7, vv.z);
			emit = mix(emit, pal[5].rgb, cal);
			em = max(em, cal * (0.8 + 0.2 * sin(TIME * 3.0 + vv.z * 40.0)));
			land = h > 0.45;
			rough = 0.6;
		} else if (kind == 2) {
			h = fbm(sp, octs(5));
			col = ramp(h * 1.1 + 0.1, 0, 4);
			float cr = abs(h2 - 0.5);
			col = mix(col, pal[4].rgb, smoothstep(0.016, 0.004, cr));
			land = h > 0.55;
			gloss = 0.5;
		} else if (kind == 3) {
			// banded giant: latitude bands sheared by turbulent jets, eddies
			// along the band edges and one great storm
			vec3 ts = s;
			float colat0 = acos(clamp(n.z, -1.0, 1.0));
			float jet = sin(colat0 * 9.0) * TIME * spin * 3.0;   // bands slide past each other
			ts = turn(ts, jet);
			vec3 tp = ts * 2.3 + vec3(seed);
			vec3 tw = vec3(fbm(tp * vec3(2.0, 2.0, 5.0), octs(4)), fbm(tp * vec3(2.0, 2.0, 5.0) + 17.0, octs(4)), 0.0) - 0.5;
			vec3 sw = cyclones(normalize(ts + tw * 0.06), seed + 3.0);
			float colat = acos(clamp(sw.z, -1.0, 1.0));
			float turb = fbm(sw * vec3(3.0, 3.0, 11.0) + seed, octs(5));
			float v = sin((colat + (turb - 0.5) * 0.35) * 14.0 + sin(colat * 5.0) * 1.3) * 0.5 + 0.5;
			col = ramp(v * 0.8 + (turb - 0.5) * 0.5 + 0.1, 0, 5);
			// fine streaks
			float streak = fbm(vec3(colat * 60.0, atan(sw.y, sw.x) * 2.0, seed), octs(3));
			col *= 0.88 + streak * 0.24;
			// great storm: an oval vortex in the southern mid-latitudes
			float slon = atan(ts.y, ts.x);
			vec2 so = vec2(colat - 1.95, slon - (seed * 0.7)) ;
			so.y = mod(so.y + 3.14159, 6.28318) - 3.14159;
			so *= vec2(1.0 / 0.13, 1.0 / 0.26);
			float sd = length(so);
			if (sd < 1.6 && storm > 0.0) {
				float ang = atan(so.y, so.x) + sd * 3.5 - TIME * 0.6;
				float sp_ = sin(ang * 2.0) * 0.5 + 0.5;
				vec3 sc = mix(hi.rgb, hi.rgb * 0.6 + vec3(0.25, 0.1, 0.05), sp_);
				col = mix(col, mix(sc, pal[4].rgb, smoothstep(0.8, 1.6, sd) * 0.6), smoothstep(1.6, 0.7, sd) * storm);
				col = mix(col, col * 0.75, smoothstep(0.12, 0.0, abs(sd - 1.15)) * storm);
			}
			// polar vortex when seen from the pole
			float ang = atan(s.y, s.x);
			float swirl = sin(ang * 2.0 + log(max(pr, 0.01)) * 7.0 - TIME * 0.4);
			if (pr < 0.16 && swirl > 0.2) {
				col = mix(col, pal[0].rgb, 0.5);
			}
			h = turb;
		} else if (kind == 4) {
			// crystal facets / metal plates
			h = fbm(sp, octs(5));
			vec3 v = voro(sp * 1.6);
			col = ramp(v.z * 0.75 + h * 0.35, 0, 5);
			gloss = edge_glow > 0.5 ? 0.8 : 0.35;
			if (v.y < 0.06) {
				if (edge_glow > 0.5) {
					emit = hi.rgb;
					em = (0.6 + 0.4 * sin(TIME * 1.5 + v.z * 30.0)) * smoothstep(0.06, 0.0, v.y);
				} else {
					col *= 0.55;
				}
			}
			land = true;
		} else if (kind == 5) {
			float w = fbm(sp + vec3(fbm(sp * 1.3, octs(3))) * 1.6 + vec3(0.0, 0.0, TIME * 0.02), octs(4));
			h = w;
			col = ramp(w * 1.3 - 0.15, 0, 5);
			float e = smoothstep(0.02, 0.0, abs(w - 0.5));
			emit = hi.rgb;
			em = e * 0.9;
			land = true;
		} else if (kind == 6) {
			h = fbm(sp, octs(5));
			float dune = sin(sp.x * 7.0 + h * 9.0) * 0.5 + 0.5;
			col = ramp(dune * 0.45 + h * 0.75 - 0.1, 0, 5);
			land = true;
			rough = 0.3;
		} else {
			// dark crust with an auroral oval circling the magnetic pole
			h = fbm(sp, octs(5));
			col = ramp(h * 1.2 - 0.1, 0, 4);
			float oval = 0.34 + (fbm(vec3(s.xy * 3.0, TIME * 0.05) + seed, 3) - 0.5) * 0.22;
			float d = abs(pr - oval);
			float a = smoothstep(0.045, 0.0, d);
			emit = mix(pal[4].rgb, pal[5].rgb, smoothstep(0.02, 0.0, d));
			em = a * (0.55 + 0.35 * sin(TIME * 1.7 + atan(n.y, n.x) * 5.0));
			land = true;
		}
		// terrain relief: bend the normal along the height field's gradient
		vec3 nb = n;
		float rel = relief * (1.0 + rough * 1.5);
		if (rel > 0.0 && !water && quality > 0) {
			float e = 0.03;
			vec3 base = sp + vec3(0.0, 0.0, 0.0);
			float h0 = fbm(base * 1.6, octs(4));
			vec3 grad = vec3(fbm(base * 1.6 + vec3(e, 0.0, 0.0), octs(4)), fbm(base * 1.6 + vec3(0.0, e, 0.0), octs(4)), h0) - vec3(h0);
			grad.z = 0.0;
			grad /= e;
			grad = vec3(cos(-TIME * spin) * grad.x - sin(-TIME * spin) * grad.y, sin(-TIME * spin) * grad.x + cos(-TIME * spin) * grad.y, grad.z);
			nb = normalize(n - (grad - n * dot(grad, n)) * rel * 0.1);
		}
		// cloud deck: domain-warped, spiralling around cyclones, with shadows
		float cden = 0.0;
		float cshadow = 0.0;
		if (cloud_amt > 0.0) {
			vec3 cs = turn(n, TIME * spin * 1.7);
			vec3 cw = cyclones(cs, seed + 9.0);
			vec3 cq = cw * 3.0 + vec3(seed + 20.0);
			vec3 cwarp = vec3(fbm(cq * 0.7, octs(3)), fbm(cq * 0.7 + 5.2, octs(3)), 0.0) - 0.5;
			float c = fbm(cq + cwarp * 1.6, octs(5));
			// streaky along latitude: stretch noise in the azimuthal direction
			float thr = 1.0 - cloud_amt * 0.62;
			cden = smoothstep(thr, thr + 0.16, c);
			// shadow: sample the deck a little way toward the sun
			vec3 cs2 = turn(normalize(n - L * 0.035), TIME * spin * 1.7);
			vec3 cq2 = cyclones(cs2, seed + 9.0) * 3.0 + vec3(seed + 20.0);
			float c2 = fbm(cq2 + cwarp * 1.6, octs(4));
			cshadow = smoothstep(thr, thr + 0.16, c2) * (1.0 - cden);
		}
		// the ring casts its lanes across the planet: trace toward the sun
		float t = (ring_h * (1.0 - tilt / 1.2) - n.z) / max(L.z, 0.05);
		vec2 hit = n.xy + L.xy * t;
		float rshadow = ring_density(length(hit)) * (1.0 - clear * 0.85);
		// lighting
		float ndl = dot(n, L);
		float diff = clamp(dot(nb, L), 0.0, 1.0);
		float wrap = clamp((ndl + 0.18) / 1.18, 0.0, 1.0);
		float lit = mix(diff, wrap, 0.45);
		lit *= 1.0 - cshadow * 0.55;
		lit *= 1.0 - rshadow * 0.55;
		// surface colour, then the cloud deck on top (lit by its own wrap)
		vec3 surf = col;
		float clit = wrap * (1.0 - rshadow * 0.5);
		vec3 ccol = mix(cloud.rgb * vec3(0.62, 0.7, 0.82), cloud.rgb, smoothstep(0.0, 1.0, cden));
		// warm light near the terminator
		float term = smoothstep(0.35, 0.0, abs(ndl - 0.02));
		vec3 sunc = mix(vec3(1.0, 0.98, 0.94), sunset, term * 0.7 * atmo);
		vec3 shaded = surf * lit * sunc * 1.08;
		// ambient: cool skylight on the night side
		shaded += surf * vec3(0.03, 0.05, 0.1) * (1.0 - wrap);
		// ocean: fresnel sky reflection and sun glint
		if (water) {
			vec3 hv = normalize(L + V);
			float spec = pow(max(dot(n, hv), 0.0), 220.0) * (1.0 - rshadow) * (1.0 - cshadow);
			float fres = pow(1.0 - max(dot(n, V), 0.0), 4.0);
			shaded += rim.rgb * fres * 0.25 * wrap;
			shaded += vec3(1.0, 0.92, 0.78) * spec * 1.6;
			shaded += vec3(1.0, 0.92, 0.78) * pow(max(dot(n, hv), 0.0), 18.0) * 0.08 * gloss;
		} else if (gloss > 0.0) {
			vec3 hv = normalize(L + V);
			shaded += hi.rgb * pow(max(dot(nb, hv), 0.0), 40.0) * 0.3 * gloss * (1.0 - rshadow);
		}
		// civilisation: city lights on the night-side land, spreading as the ring clears
		float cityamt = clamp(base_lights + lights, 0.0, 1.2);
		if (land && cityamt > 0.0) {
			float night = smoothstep(0.12, -0.12, ndl);
			vec3 cg = sp * 38.0;
			float cl = hash(floor(cg));
			float region = fbm(sp * 3.5 + 71.0, octs(3));
			float dens = smoothstep(0.62 - cityamt * 0.25, 0.75, region);
			// sprawl along a network of corridors
			float road = smoothstep(0.035, 0.0, abs(fbm(sp * 6.0 + 13.0, octs(3)) - 0.5)) * smoothstep(0.5 - cityamt * 0.2, 0.62, region);
			float city = max(step(1.0 - dens * 0.55, cl), road * step(0.55, cl));
			vec3 lc = cl > 0.93 ? vec3(1.0, 0.95, 0.82) : vec3(1.0, 0.68, 0.3);
			emit = mix(emit, lc, city * night);
			em = max(em, city * night * (1.0 - cden * 0.8));
		}
		shaded = mix(shaded, emit, clamp(em, 0.0, 1.0));
		// clouds over everything except the emissive glow
		if (cden > 0.0) {
			vec3 cl = ccol * (clit * sunc * 1.12 + vec3(0.02, 0.03, 0.06));
			shaded = mix(shaded, cl, cden * 0.94);
		}
		// atmospheric scattering: haze thickens toward the limb on the day side,
		// a thin warm band rides the terminator
		float mu = max(nv.z, 0.0);
		float limb = pow(1.0 - mu, 2.2);
		float dayhaze = smoothstep(-0.25, 0.4, ndl);
		vec3 sky = mix(rim.rgb, vec3(0.75, 0.93, 1.0), 0.25);
		shaded = mix(shaded, sky * 1.1, clamp(limb * dayhaze * 0.85 + (1.0 - mu) * 0.08 * dayhaze, 0.0, 0.9) * atmo);
		shaded += sky * pow(1.0 - mu, 6.0) * dayhaze * 0.6 * atmo;
		shaded += sunset * term * limb * 0.4 * atmo;
		// night side keeps a faint cool rim of scattered light
		shaded += rim.rgb * pow(1.0 - mu, 4.0) * 0.08 * (1.0 - dayhaze) * atmo;
		// pixel-art treatment: quantise per channel with a light ordered dither
		shaded = quant(max(shaded, vec3(0.0)), levels, dth);
		// a crisp one-pixel lit rim on the sunward edge
		COLOR = vec4(shaded, fade);
	}
}
