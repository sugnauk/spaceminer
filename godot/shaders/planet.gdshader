shader_type canvas_item;
// Voxel planet with an HD-2D finish. The surface and the cloud deck are built
// from 3D voxel cells that turn with the planet: each cell takes one colour
// and one flat face normal, with a one-pixel bevel (lit edge toward the sun,
// dark edge away), so the world reads as stacked blocks like the voxel ships
// and asteroids. Over that sits smooth cinematic light: Rayleigh-style
// atmospheric scattering (bright cyan limb, warm terminator, soft outer glow),
// cloud shadows, ring shadows, ocean sun glint and night-side city blocks.
// Gas giants get turbulent sheared bands and a great storm. Used for the
// world planet (seen from above its pole, under the ring) and for distant
// backdrop giants (tilted toward the camera).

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
uniform float vox = 60.0;         // voxels per planet radius (0 = smooth)
uniform float cloud_vox = 0.6;    // cloud voxel size relative to surface voxels (fraction of vox)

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


// Cube-sphere voxel tiles: project onto the dominant cube face and cut that
// face into an N x N grid, so blocks stay square and distort only gently
// toward the face corners (a voxel planet, not a triangulated lattice).
// Returns the tile centre direction; edge = distance to the nearest tile
// border in face units, side = +1 if that border faces the light.
vec3 vtile(vec3 p, float N, vec3 ls, out float edge, out float side, out float major) {
	vec3 a = abs(p);
	vec3 du;
	vec3 dv;
	vec3 dm;
	if (a.x >= a.y && a.x >= a.z) {
		dm = vec3(sign(p.x), 0.0, 0.0);
		du = vec3(0.0, 1.0, 0.0);
		dv = vec3(0.0, 0.0, 1.0);
	} else if (a.y >= a.z) {
		dm = vec3(0.0, sign(p.y), 0.0);
		du = vec3(1.0, 0.0, 0.0);
		dv = vec3(0.0, 0.0, 1.0);
	} else {
		dm = vec3(0.0, 0.0, sign(p.z));
		du = vec3(1.0, 0.0, 0.0);
		dv = vec3(0.0, 1.0, 0.0);
	}
	float m = dot(p, dm);
	major = m;
	vec2 uv = vec2(dot(p, du), dot(p, dv)) / m;
	vec2 g = uv * N;
	vec2 f = fract(g);
	vec2 c = (floor(g) + 0.5) / N;
	float e0 = f.x;
	float e1 = 1.0 - f.x;
	float e2 = f.y;
	float e3 = 1.0 - f.y;
	edge = e0;
	side = -dot(ls, du);
	if (e1 < edge) { edge = e1; side = dot(ls, du); }
	if (e2 < edge) { edge = e2; side = -dot(ls, dv); }
	if (e3 < edge) { edge = e3; side = dot(ls, dv); }
	edge /= N;
	side = side > 0.0 ? 1.0 : -1.0;
	return normalize(dm + du * c.x + dv * c.y);
}

// Screen point (quad space, -1..1) to the matching point on the sphere, in
// the planet's turning frame. rr > 1 means off the disc.
vec3 q_to_spx(vec2 qq, float ct, float st, float rot, out float rr) {
	rr = length(qq) / body;
	vec3 nv_ = vec3(qq / body, sqrt(max(0.0, 1.0 - rr * rr)));
	vec3 n_ = vec3(nv_.x, nv_.y * ct + nv_.z * st, -nv_.y * st + nv_.z * ct);
	return turn(n_, rot);
}

// Block height (in voxel layers) of the tile whose centre is s: the sea is
// layer 0, land 1, mountains and ice caps 2. Must agree with the colour
// rules in fragment() so tops, sides and colours line up.
float hlev(vec3 s) {
	vec3 sp = s * 2.3 + vec3(mod(seed, 17.0));
	if (kind == 0) {
		vec3 wv = vec3(fbm(sp * 0.9 + 11.0, octs(3)), fbm(sp * 0.9 + 23.0, octs(3)), fbm(sp * 0.9 + 37.0, octs(3))) - 0.5;
		vec3 cp = sp + wv * 1.25;
		float h = fbm(cp, octs(6));
		float lat = abs(s.z);
		float cap = 0.935 + (fbm(sp * 5.0 + 2.0, octs(4)) - 0.5) * 0.08;
		if (lat > cap) {
			return 2.0;
		}
		if (h < sea) {
			return 0.0;
		}
		float e = (h - sea) / (1.0 - sea);
		float mtn = ridged(cp * 2.2 + 5.0, octs(4));
		return 1.0 + step(0.55, mtn) * step(0.08, e);
	}
	if (kind == 3) {
		return 0.0;
	}
	float h = fbm(sp, octs(5));
	return step(0.47, h) + step(0.6, h);
}

// Cloud deck density at a turning-frame point (0, 0.6 thin, 1 thick).
float cloud_den(vec3 cpx, float cvox, vec3 cLs, out float ce, out float cside, out float cmaj) {
	ce = 1e3;
	cside = 0.0;
	cmaj = 1.0;
	vec3 cs = cvox > 0.0 ? vtile(cpx, cvox, cLs, ce, cside, cmaj) : cpx;
	float sd0 = mod(seed, 17.0);
	vec3 cw = cyclones(cs, sd0 + 9.0);
	vec3 cq = cw * 3.0 + vec3(sd0 + 20.0);
	vec3 cwarp = vec3(fbm(cq * 0.7, octs(3)), fbm(cq * 0.7 + 5.2, octs(3)), 0.0) - 0.5;
	float c = fbm(cq + cwarp * 1.6, octs(5));
	float thr = 0.68 - cloud_amt * 0.3;
	return step(thr, c) * (c > thr + 0.08 ? 1.0 : 0.6);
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
	float sd0 = mod(seed, 17.0);
	if (r > 1.0) {
		// outer atmosphere: exponential glow, brightest on the sunward limb,
		// warm where the terminator meets the limb; stepped, not dithered
		float h = r - 1.0;
		vec2 dir = normalize(q);
		float side = dot(dir, normalize(L.xy + vec2(1e-4)));
		float sunw = clamp(side * 0.6 + 0.5, 0.0, 1.0);
		float glow = exp(-h * 34.0) * 0.9 + exp(-h * 9.0) * 0.22;
		glow *= mix(0.2, 1.0, sunw * sunw) * atmo;
		vec3 c = mix(rim.rgb, vec3(0.78, 0.96, 1.0), exp(-h * 50.0) * 0.6);
		c = mix(c, sunset, smoothstep(0.55, 0.0, abs(side + 0.05)) * 0.45 * exp(-h * 25.0));
		float a = clamp(glow, 0.0, 1.0);
		a = floor(a * 12.0 + 0.5) / 12.0;
		COLOR = vec4(c * 1.15, a * fade);
	} else {
		// view-space normal, then into the planet's frame (pole tipped toward
		// the top of the screen by the view tilt); light and view follow
		vec3 nv = vec3(q / body, sqrt(max(0.0, 1.0 - r * r)));
		vec3 n = vec3(nv.x, nv.y * ct + nv.z * st, -nv.y * st + nv.z * ct);
		L = Lp;
		vec3 V = vec3(0.0, st, ct);
		float rotA = TIME * spin;
		vec3 spx = turn(n, rotA);                 // pixel point in the turning frame
		vec3 Ls = turn(L, rotA);
		float pix = 1.0 / max(res * body * 0.5, 1.0);   // one planet pixel, in sphere units
		float mu0 = max(nv.z, 0.25);
		vec3 s = spx;
		float tedge = 1e3;
		float tside = 0.0;
		float tmaj = 1.0;
		if (vox > 0.0) {
			s = vtile(spx, vox, Ls, tedge, tside, tmaj);
		}
		float big0 = step(4.0 * pix / max(abs(tmaj), 0.5), 1.0 / max(vox, 1.0));
		// Raised blocks: each tile is a column (sea 0, land 1, peaks 2 layers)
		// seen slightly from the south, so a block's top sits u higher on
		// screen per layer and its south side fills the gap. Walk from the
		// nearest possible column to this pixel's own; the first column that
		// reaches the pixel wins.
		float face = 0.0;                          // 0 top, 1 south side
		float layer = 0.0;
		float u = body * 0.6 / max(vox, 1.0);      // one layer, in quad units
		if (vox > 0.0 && big0 > 0.0 && quality > 0 && kind != 3) {
			for (int k = 4; k >= 0; k--) {
				float t = float(k) * 0.5;
				float rr;
				vec3 pj = q_to_spx(q + vec2(0.0, t * u), ct, st, rotA, rr);
				if (rr > 1.0) {
					continue;
				}
				float e_;
				float sd_;
				float mj_;
				vec3 T = vtile(pj, vox, Ls, e_, sd_, mj_);
				float H = hlev(T);
				if (H >= t - 0.01) {
					float rr2;
					vec3 ptop = q_to_spx(q + vec2(0.0, H * u), ct, st, rotA, rr2);
					float e2;
					float sd2;
					float mj2;
					vec3 T2 = vtile(ptop, vox, Ls, e2, sd2, mj2);
					if (rr2 <= 1.0 && length(T2 - T) < 1e-4) {
						spx = ptop;
					} else {
						spx = pj;
						face = 1.0;
						tedge = 1e3;
					}
					layer = H;
					s = vtile(spx, vox, Ls, tedge, tside, tmaj);
					if (face > 0.0) {
						tedge = 1e3;
					}
					break;
				}
			}
		}
		float tpx = pix / max(abs(tmaj), 0.5) / mu0;    // one pixel in face units
		float big = step(4.0 * tpx, 1.0 / max(vox, 1.0)); // tiles wide enough to show seams
		vec3 nvox = turn(s, -rotA);                // voxel face normal, planet frame
		vec3 tid = floor(s * 997.0);
		float pr = length(nvox.xy) * (nvox.z < 0.0 ? 2.0 : 1.0);
		vec3 sp = s * 2.3 + vec3(sd0);
		float h = 0.5;
		float h2 = fbm(sp * 1.7 + 4.0, octs(3));
		vec3 col = pal[0].rgb;
		vec3 emit = vec3(0.0);
		float em = 0.0;
		bool land = false;
		bool water = false;
		float rough = 0.0;
		float gloss = 0.0;
		float step_h = 0.0;                        // terrace height: stronger bevel on high blocks
		if (kind == 0) {
			vec3 wv = vec3(fbm(sp * 0.9 + 11.0, octs(3)), fbm(sp * 0.9 + 23.0, octs(3)), fbm(sp * 0.9 + 37.0, octs(3))) - 0.5;
			vec3 cp = sp + wv * 1.25;
			h = fbm(cp, octs(6));
			float mtn = ridged(cp * 2.2 + 5.0, octs(4));
			float lat = abs(nvox.z);
			float moist = fbm(sp * 1.3 + 51.0, octs(3));
			float cap = 0.935 + (fbm(sp * 5.0 + 2.0, octs(4)) - 0.5) * 0.08;
			if (h < sea) {
				float dpt = clamp((sea - h) / 0.16, 0.0, 1.0);
				dpt = floor(dpt * 4.0) / 4.0;           // depth terraces
				col = mix(pal[2].rgb, pal[1].rgb, smoothstep(0.0, 0.3, dpt));
				col = mix(col, pal[0].rgb, smoothstep(0.3, 1.0, dpt));
				water = true;
				gloss = 1.0;
				if (lat > cap + 0.03) {
					col = mix(pal[7].rgb, pal[2].rgb, 0.25);
					water = false;
					step_h = 0.4;
				}
			} else {
				land = true;
				float e = (h - sea) / (1.0 - sea);
				float temp = 1.0 - pow(lat, 8.0) * 0.9 - e * 0.55 + (moist - 0.5) * 0.15;
				vec3 forest = pal[3].rgb * vec3(0.82, 0.92, 0.82);
				vec3 grass = pal[4].rgb;
				vec3 steppe = pal[5].rgb;
				vec3 desert = mix(pal[6].rgb, vec3(0.86, 0.7, 0.47), 0.45);
				vec3 tundra = mix(pal[5].rgb, vec3(0.55, 0.55, 0.5), 0.6);
				col = mix(desert, steppe, step(0.4, moist));
				col = mix(col, grass, step(0.5, moist));
				col = mix(col, forest, step(0.6, moist));
				col = mix(mix(pal[6].rgb, vec3(0.85, 0.8, 0.6), 0.5), col, step(0.03, e));
				col = mix(col, tundra, step(temp, 0.33));
				float m = step(0.55, mtn) * step(0.08, e);
				col = mix(col, vec3(0.46, 0.42, 0.38), m * 0.85);
				rough = m;
				float snow = step(0.78, mtn * 0.6 + e * 0.7) * step(0.2, e) + step(temp, 0.2);
				col = mix(col, pal[7].rgb, clamp(snow, 0.0, 1.0) * 0.92);
				// per-block colour jitter, like hand-placed voxels
				col *= 0.94 + 0.12 * hash(tid * 0.37 + 3.0);
				step_h = 0.5 + floor(e * 4.0) * 0.25 + m * 0.5;
				h = 0.5 + e * 0.5 + m * 0.25;
			}
			if (lat > cap) {
				col = pal[7].rgb * (0.95 + 0.08 * hash(tid * 0.37));
				land = false;
				water = false;
				step_h = 0.6;
			}
		} else if (kind == 1) {
			h = fbm(sp, octs(5));
			col = ramp(floor((h * 1.1 + h2 * 0.2 - 0.15) * 5.0) / 5.0, 0, 4);
			float crack = abs(fbm(sp * 1.4 + 9.0, octs(4)) - 0.5);
			float glow = step(crack, 0.018);
			emit = mix(hi.rgb, pal[5].rgb, step(crack, 0.007));
			em = glow * (0.75 + 0.25 * sin(TIME * 2.0 + h * 20.0));
			vec3 vv = voro(sp * 1.1 + 3.0);
			float cal = step(vv.x, 0.12) * step(0.7, vv.z);
			emit = mix(emit, pal[5].rgb, cal);
			em = max(em, cal * (0.8 + 0.2 * sin(TIME * 3.0 + vv.z * 40.0)));
			land = h > 0.45;
			step_h = 0.6 + floor(h * 4.0) * 0.2;
		} else if (kind == 2) {
			h = fbm(sp, octs(5));
			col = ramp(floor((h * 1.1 + 0.1) * 5.0) / 5.0, 0, 4);
			col = mix(col, pal[4].rgb, step(abs(h2 - 0.5), 0.016));
			land = h > 0.55;
			gloss = 0.5;
			step_h = 0.5;
		} else if (kind == 3) {
			vec3 ts = s;
			float colat0 = acos(clamp(nvox.z, -1.0, 1.0));
			ts = turn(ts, sin(colat0 * 9.0) * rotA * 3.0);
			vec3 tp = ts * 2.3 + vec3(sd0);
			vec3 tw = vec3(fbm(tp * vec3(2.0, 2.0, 5.0), octs(4)), fbm(tp * vec3(2.0, 2.0, 5.0) + 17.0, octs(4)), 0.0) - 0.5;
			vec3 sw = normalize(ts + tw * 0.06);
			float colat = acos(clamp(sw.z, -1.0, 1.0));
			float turb = fbm(sw * vec3(3.0, 3.0, 11.0) + sd0, octs(5));
			float v = sin((colat + (turb - 0.5) * 0.35) * 14.0 + sin(colat * 5.0) * 1.3) * 0.5 + 0.5;
			col = ramp(v * 0.8 + (turb - 0.5) * 0.5 + 0.1, 0, 5);
			float streak = fbm(vec3(colat * 60.0, atan(sw.y, sw.x) * 2.0, sd0), octs(3));
			col *= 0.88 + streak * 0.24;
			float slon = atan(ts.y, ts.x);
			vec2 so = vec2(colat - 1.95, slon - sd0 * 0.7);
			so.y = mod(so.y + 3.14159, 6.28318) - 3.14159;
			so *= vec2(1.0 / 0.13, 1.0 / 0.26);
			float sdist = length(so);
			if (sdist < 1.6 && storm > 0.0) {
				float ang = atan(so.y, so.x) + sdist * 3.5 - TIME * 0.6;
				float sp_ = sin(ang * 2.0) * 0.5 + 0.5;
				vec3 sc = mix(hi.rgb, hi.rgb * 0.6 + vec3(0.25, 0.1, 0.05), sp_);
				col = mix(col, mix(sc, pal[4].rgb, smoothstep(0.8, 1.6, sdist) * 0.6), smoothstep(1.6, 0.7, sdist) * storm);
				col = mix(col, col * 0.75, smoothstep(0.12, 0.0, abs(sdist - 1.15)) * storm);
			}
			float ang = atan(s.y, s.x);
			float swirl = sin(ang * 2.0 + log(max(pr, 0.01)) * 7.0 - TIME * 0.4);
			if (pr < 0.16 && swirl > 0.2) {
				col = mix(col, pal[0].rgb, 0.5);
			}
			h = turb;
			step_h = 0.25;
		} else if (kind == 4) {
			h = fbm(sp, octs(5));
			vec3 v = voro(sp * 1.6);
			col = ramp(v.z * 0.75 + h * 0.35, 0, 5);
			gloss = edge_glow > 0.5 ? 0.8 : 0.35;
			if (v.y < 0.06) {
				if (edge_glow > 0.5) {
					emit = hi.rgb;
					em = 0.6 + 0.4 * sin(TIME * 1.5 + v.z * 30.0);
				} else {
					col *= 0.55;
				}
			}
			land = true;
			step_h = 0.4 + v.z * 0.8;
		} else if (kind == 5) {
			float w = fbm(sp + vec3(fbm(sp * 1.3, octs(3))) * 1.6 + vec3(0.0, 0.0, TIME * 0.02), octs(4));
			h = w;
			col = ramp(floor((w * 1.3 - 0.15) * 6.0) / 6.0, 0, 5);
			emit = hi.rgb;
			em = step(abs(w - 0.5), 0.02) * 0.9;
			land = true;
			step_h = 0.5;
		} else if (kind == 6) {
			h = fbm(sp, octs(5));
			float dune = sin(sp.x * 7.0 + h * 9.0) * 0.5 + 0.5;
			col = ramp(floor((dune * 0.45 + h * 0.75 - 0.1) * 6.0) / 6.0, 0, 5);
			land = true;
			step_h = 0.5 + floor(h * 4.0) * 0.15;
		} else {
			h = fbm(sp, octs(5));
			col = ramp(floor((h * 1.2 - 0.1) * 5.0) / 5.0, 0, 4);
			float oval = 0.34 + (fbm(vec3(s.xy * 3.0, TIME * 0.05) + sd0, 3) - 0.5) * 0.22;
			float d = abs(pr - oval);
			emit = mix(pal[4].rgb, pal[5].rgb, step(d, 0.018));
			em = step(d, 0.04) * (0.55 + 0.35 * sin(TIME * 1.7 + atan(nvox.y, nvox.x) * 5.0));
			land = true;
			step_h = 0.5;
		}
		// voxel bevel on the surface blocks
		vec2 bv = vec2(tedge / tpx, tside);
		float edge = step(bv.x, 1.0) * big;
		// cloud deck: its own coarser voxel grid, a little above the surface
		float cden = 0.0;
		float cshadow = 0.0;
		vec2 cbv = vec2(1e3, 0.0);
		float cface = 0.0;
		if (cloud_amt > 0.0) {
			float crot = TIME * spin * 1.7;
			float cvox = vox * cloud_vox;
			vec3 cLs = turn(L, crot);
			float ce;
			float cside;
			float cmaj;
			bool lifted = vox > 0.0 && big0 > 0.0 && quality > 0;
			float hc = lifted ? 3.3 : 0.0;          // deck floats above the peaks
			float th = 1.2;                         // deck thickness, in layers
			float rr;
			vec3 cpx = q_to_spx(q + vec2(0.0, (hc + th) * u * (lifted ? 1.0 : 0.0)), ct, st, crot, rr);
			cden = rr <= 1.0 ? cloud_den(cpx, cvox, cLs, ce, cside, cmaj) : 0.0;
			if (cden > 0.0 && cvox > 0.0) {
				float ctpx = pix / max(abs(cmaj), 0.5) / mu0;
				cbv = vec2(ce / ctpx, cside * step(4.0 * ctpx, 1.0 / cvox));
			}
			if (cden <= 0.0 && lifted) {
				// the deck's south face
				for (int k = 0; k < 3; k++) {
					vec3 cpx3 = q_to_spx(q + vec2(0.0, (hc + th * 0.4 * float(k)) * u), ct, st, crot, rr);
					float ce3;
					float cs3;
					float cm3;
					float d3 = rr <= 1.0 ? cloud_den(cpx3, cvox, cLs, ce3, cs3, cm3) : 0.0;
					if (d3 > 0.0) {
						cden = d3;
						cface = 1.0;
						break;
					}
				}
			}
			// shadow on the ground: the deck a little way toward the sun
			vec3 cpx2 = turn(normalize(n - L * 0.05), crot);
			float ce2;
			float cside2;
			float cmaj2;
			cshadow = cloud_den(cpx2, cvox, cLs, ce2, cside2, cmaj2) > 0.0 ? 1.0 : 0.0;
			cshadow *= 1.0 - step(0.01, cden);
		}
		// the ring casts its lanes across the planet: trace toward the sun
		float t = (ring_h * (1.0 - tilt / 1.2) - n.z) / max(L.z, 0.05);
		vec2 hit = n.xy + L.xy * t;
		float rshadow = ring_density(length(hit)) * (1.0 - clear * 0.85);
		// lighting on the flat voxel face (smooth wrap keeps a soft terminator);
		// south sides face down the screen
		vec3 nface = nvox;
		if (face > 0.0) {
			vec3 dvw = normalize(vec3(0.0, 1.0, 0.0) - nv * nv.y + vec3(0.0, 0.0, 0.25));
			vec3 dpl = vec3(dvw.x, dvw.y * ct + dvw.z * st, -dvw.y * st + dvw.z * ct);
			nface = normalize(dpl - nvox * dot(dpl, nvox) * 0.6);
		}
		float ndl = dot(nface, L);
		float diff = clamp(ndl, 0.0, 1.0);
		float wrap = clamp((ndl + 0.18) / 1.18, 0.0, 1.0);
		float lit = mix(diff, wrap, 0.4);
		lit *= 1.0 - cshadow * 0.35;
		lit *= 1.0 - rshadow * 0.55;
		float term = smoothstep(0.35, 0.0, abs(ndl - 0.02));
		vec3 sunc = mix(vec3(1.0, 0.98, 0.94), sunset, term * 0.7 * atmo);
		vec3 shaded = col * lit * sunc * 1.08;
		shaded += col * vec3(0.03, 0.05, 0.1) * (1.0 - wrap);
		if (face > 0.0) {
			// side faces: darker, with skylight fill so they stay readable
			float dayf = smoothstep(-0.2, 0.3, dot(nvox, L));
			shaded = col * (0.38 * dayf + 0.06) * sunc + col * vec3(0.04, 0.06, 0.12);
		}
		// block edges: lit rim toward the sun, dark seam away from it
		if (edge > 0.0) {
			float k = (water ? 0.0 : 1.0) * clamp(step_h, 0.2, 1.5);
			if (bv.y > 0.0) {
				shaded += col * 0.28 * k * wrap;
			} else {
				shaded *= 1.0 - 0.32 * k;
			}
		}
		if (water) {
			vec3 V2 = V;
			vec3 hv = normalize(L + V2);
			float spec = pow(max(dot(n, hv), 0.0), 180.0) * (1.0 - rshadow) * (1.0 - cshadow);
			float fres = pow(1.0 - max(dot(nvox, V2), 0.0), 4.0);
			shaded += rim.rgb * fres * 0.25 * wrap;
			shaded += vec3(1.0, 0.92, 0.78) * step(0.3, spec) * 0.7;
			shaded += vec3(1.0, 0.92, 0.78) * pow(max(dot(nvox, hv), 0.0), 18.0) * 0.08;
		} else if (gloss > 0.0) {
			vec3 hv = normalize(L + V);
			shaded += hi.rgb * pow(max(dot(nvox, hv), 0.0), 40.0) * 0.3 * gloss * (1.0 - rshadow);
		}
		// civilisation: whole voxels light up on the night side
		float cityamt = clamp(base_lights + lights, 0.0, 1.2);
		if (land && cityamt > 0.0 && kind == 0 && face < 0.5) {
			float night = smoothstep(0.1, -0.1, ndl);
			float cl = hash(tid * 0.731 + 5.0);
			float region = fbm(sp * 3.5 + 71.0, octs(3));
			float dens = smoothstep(0.64 - cityamt * 0.25, 0.8, region);
			float road = step(abs(fbm(sp * 6.0 + 13.0, octs(3)) - 0.5), 0.03) * step(0.52 - cityamt * 0.2, region);
			float city = max(step(1.0 - dens * 0.6, cl), road * step(0.4, cl));
			vec3 lc = cl > 0.95 ? vec3(1.0, 0.95, 0.82) : vec3(1.0, 0.66, 0.28);
			if (city * night > 0.5) {
				emit = lc * (edge > 0.0 ? 0.7 : 1.0);
				em = night * (1.0 - step(0.5, cden) * 0.8);
			}
		}
		shaded = mix(shaded, emit, clamp(em, 0.0, 1.0));
		// clouds over everything: their own voxel faces and bevels
		if (cden > 0.0) {
			float clit = clamp((dot(n, L) + 0.18) / 1.18, 0.0, 1.0) * (1.0 - rshadow * 0.5);
			vec3 ccol = mix(cloud.rgb * vec3(0.8, 0.85, 0.92), cloud.rgb, step(0.8, cden));
			vec3 cl = ccol * (clit * mix(vec3(1.0), sunc, 0.5) * 1.22 + vec3(0.03, 0.04, 0.08));
			if (cface > 0.0) {
				cl = ccol * vec3(0.72, 0.78, 0.92) * (smoothstep(-0.2, 0.3, dot(n, L)) * 0.62 + 0.1);
			} else if (cbv.x < 1.0 && cbv.y != 0.0) {
				cl = cbv.y > 0.0 ? cl + vec3(0.12) * clit : cl * 0.72;
			}
			shaded = mix(shaded, cl, 0.95);
		}
		// atmospheric scattering over the blocks
		float mu = max(nv.z, 0.0);
		float limb = pow(1.0 - mu, 2.2);
		float dayhaze = smoothstep(-0.25, 0.4, dot(n, L));
		vec3 sky = mix(rim.rgb, vec3(0.75, 0.93, 1.0), 0.25);
		shaded = mix(shaded, sky * 1.1, clamp(limb * dayhaze * 0.6 + (1.0 - mu) * 0.04 * dayhaze, 0.0, 0.8) * atmo);
		shaded += sky * pow(1.0 - mu, 6.0) * dayhaze * 0.55 * atmo;
		shaded += sunset * term * limb * 0.4 * atmo;
		shaded += rim.rgb * pow(1.0 - mu, 4.0) * 0.08 * (1.0 - dayhaze) * atmo;
		shaded = quant(max(shaded, vec3(0.0)), levels, 0.0);
		COLOR = vec4(shaded, fade);
	}
}
