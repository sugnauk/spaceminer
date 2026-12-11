shader_type canvas_item;
// Voxel planet with an HD-2D finish. The terrain lives in a tile atlas baked
// once per planet by planet_bake.gdshader (one texel per voxel tile on a
// cube-sphere grid); this shader only looks tiles up, so it stays cheap on
// the web build. Each tile is a block column (sea 0, lowland 1, highland 2,
// peaks 3 layers) seen slightly from the south: tops carry a small pixel
// texture per material and a one-pixel bevel, south sides show dirt under
// grass, rock strata and snow fringes. A cloud deck of bigger blocks floats
// above and casts shadows. Smooth cinematic light sits on top: Rayleigh-style
// scattering (cyan limb, warm terminator, soft outer glow), ring shadows,
// ocean glint and city blocks on the night side. Seen from above the pole
// under the ring, or tilted for backdrop planets.

uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform vec2 atlas_size = vec2(720.0, 336.0);
uniform float vox = 60.0;         // N: tiles per half cube face (0 = no atlas yet)
uniform float cvox = 36.0;        // cloud grid N
uniform float res = 440.0;        // planet pixels across the quad
uniform float body = 0.88;        // planet radius / quad half-size
uniform int kind = 0;
uniform vec4 pal[8] : source_color;
uniform vec4 hi : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 cloud : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float cloud_amt = 0.0;
uniform float lights = 0.0;
uniform float base_lights = 0.18;
uniform float spin = 0.006;
uniform vec3 light_dir = vec3(-0.55, -0.6, 0.58);
uniform float ring_in = 1.7;
uniform float ring_out = 2.3;
uniform float ring_h = 1.3;
uniform float ring_seed = 0.0;
uniform float clear = 0.0;
uniform float tilt = 0.0;
uniform int quality = 2;          // 0: flat tiles, 1+: raised columns and textures
uniform float atmo = 1.0;
uniform float levels = 24.0;
uniform float fade = 1.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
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


// Cube-sphere tile under point p (turning frame). Returns the tile centre
// direction; cell = atlas column/row of the tile within its region
// (face * 2N + i, j); f = position inside the tile (0..1); edge = distance to
// the nearest tile border in face units; side = +1 if that border faces the
// light; major = the dominant axis component (for pixel size estimates).
vec3 vtile(vec3 p, float n, vec3 ls, out vec2 cell, out vec2 f, out float edge, out float side, out float major) {
	vec3 a = abs(p);
	vec3 du;
	vec3 dv;
	vec3 dm;
	float face;
	if (a.x >= a.y && a.x >= a.z) {
		dm = vec3(sign(p.x), 0.0, 0.0);
		du = vec3(0.0, 1.0, 0.0);
		dv = vec3(0.0, 0.0, 1.0);
		face = p.x > 0.0 ? 0.0 : 1.0;
	} else if (a.y >= a.z) {
		dm = vec3(0.0, sign(p.y), 0.0);
		du = vec3(1.0, 0.0, 0.0);
		dv = vec3(0.0, 0.0, 1.0);
		face = p.y > 0.0 ? 2.0 : 3.0;
	} else {
		dm = vec3(0.0, 0.0, sign(p.z));
		du = vec3(1.0, 0.0, 0.0);
		dv = vec3(0.0, 1.0, 0.0);
		face = p.z > 0.0 ? 4.0 : 5.0;
	}
	float m = dot(p, dm);
	major = m;
	vec2 uv = vec2(dot(p, du), dot(p, dv)) / m;
	vec2 g = uv * n;
	vec2 gi = clamp(floor(g), vec2(-n), vec2(n - 1.0));
	f = clamp(g - gi, 0.0, 1.0);
	cell = vec2(face * 2.0 * n + gi.x + n, gi.y + n);
	float e0 = f.x;
	float e1 = 1.0 - f.x;
	float e2 = f.y;
	float e3 = 1.0 - f.y;
	edge = e0;
	side = -dot(ls, du);
	if (e1 < edge) { edge = e1; side = dot(ls, du); }
	if (e2 < edge) { edge = e2; side = -dot(ls, dv); }
	if (e3 < edge) { edge = e3; side = dot(ls, dv); }
	edge /= n;
	side = side > 0.0 ? 1.0 : -1.0;
	vec2 c = (gi + 0.5) / n;
	return normalize(dm + du * c.x + dv * c.y);
}

vec4 surf_at(vec2 cell) {
	return texture(atlas, (cell + 0.5) / atlas_size);
}

vec4 aux_at(vec2 cell) {
	return texture(atlas, (cell + vec2(0.5, 0.5 + 2.0 * vox)) / atlas_size);
}

float cloud_at(vec2 cell) {
	return texture(atlas, (cell + vec2(0.5, 0.5 + 4.0 * vox)) / atlas_size).r;
}

// Settlements: tiles whose city priority clears the current threshold are
// built up; the most important ones rise as towers.
float city_level(vec4 ax, float cityamt) {
	if (kind != 0 || ax.g <= 1.0 - cityamt * 0.6) {
		return 0.0;
	}
	return 1.0 + step(0.965, ax.g) + step(0.99, ax.g);
}

vec3 q_to_spx(vec2 qq, float ct, float st, float rot, out float rr) {
	rr = length(qq) / body;
	vec3 nv_ = vec3(qq / body, sqrt(max(0.0, 1.0 - rr * rr)));
	vec3 n_ = vec3(nv_.x, nv_.y * ct + nv_.z * st, -nv_.y * st + nv_.z * ct);
	return turn(n_, rot);
}

// Per-material pixel texture on a block top: a 4x4 grain inside each tile.
vec3 top_texture(vec3 col, float mat, vec2 cell, vec2 f, float t, float gs) {
	vec2 sub = floor(f * gs);
	float k = hash(vec3(cell * 0.173, 0.0) + vec3(sub * 0.71, 1.3));
	float k2 = hash(vec3(cell * 0.311, 2.0) + vec3(floor(f * 2.0) * 0.53, 4.1));
	if (mat < 0.5) {
		// water: drifting glints
		float w = hash(vec3(cell * 0.21, floor(t * 1.5)) + vec3(sub, 0.0));
		return col * (w > 0.93 ? 1.18 : 1.0);
	} else if (mat < 1.5) {
		// sand: soft ripples
		return col * (0.95 + 0.07 * step(0.5, fract(sub.y * 0.5 + sub.x * 0.25)) + 0.04 * k);
	} else if (mat < 2.5) {
		// grass: speckled with darker tufts
		return col * (0.9 + 0.16 * k) * (k > 0.86 ? 0.82 : 1.0);
	} else if (mat < 3.5) {
		// forest: canopy clumps, each lit on its upper-left texel
		float lit_ = step(0.5, k2);
		vec3 c = col * mix(0.74, 1.06, lit_);
		return c * (0.94 + 0.1 * k);
	} else if (mat < 4.5) {
		// rock: rough with dark cracks
		return col * (0.84 + 0.26 * k) * (k < 0.1 ? 0.7 : 1.0);
	} else if (mat < 5.5) {
		return col * (0.96 + 0.06 * k);
	} else if (mat < 6.5) {
		return col * (0.82 + 0.28 * k);
	}
	return col * (0.93 + 0.1 * k);
}

// South face of a column: material under the top, darker toward the base.
vec3 side_texture(vec3 top, float mat, float t, float H, vec2 f) {
	float band = mod(floor(t * 2.0 + 0.01), 2.0);   // half-layer strata
	float fringe = step(H - 0.6, t);                // topmost half layer
	vec3 dirt = vec3(0.45, 0.32, 0.22);
	vec3 rock = vec3(0.42, 0.4, 0.39);
	vec3 c;
	if (mat > 1.5 && mat < 3.5) {
		c = fringe > 0.0 ? top * 0.92 : dirt * (band > 0.0 ? 0.92 : 1.0);
	} else if (mat > 3.5 && mat < 4.5) {
		c = rock * (band > 0.0 ? 0.86 : 1.0);
	} else if (mat > 4.5 && mat < 5.5) {
		c = fringe > 0.0 ? top * 0.95 : mix(rock, vec3(0.62, 0.72, 0.82), 0.35) * (band > 0.0 ? 0.88 : 1.0);
	} else if (mat > 0.5 && mat < 1.5) {
		c = top * vec3(0.86, 0.8, 0.72) * (band > 0.0 ? 0.9 : 1.0);
	} else {
		c = top * (band > 0.0 ? 0.68 : 0.78);
	}
	float base = clamp(t / max(H, 0.5), 0.0, 1.0);
	return c * mix(0.72, 1.0, base);
}

// Built-up block: rooftops split by streets on top, a window grid on the
// sides (windows are lit at night in fragment()).
vec3 city_texture(vec2 cell, vec2 f, float face, float t, float H) {
	float k = hash(vec3(cell * 0.41, 7.0));
	if (face > 0.0) {
		vec3 facade = mix(vec3(0.52, 0.53, 0.56), vec3(0.66, 0.6, 0.52), k);
		vec2 w = vec2(fract(f.x * 3.0), fract(t * 2.0));
		float win = step(0.25, w.x) * step(w.x, 0.75);
		return facade * mix(1.0, 0.42, win) * mix(0.8, 1.0, clamp(t / max(H, 0.5), 0.0, 1.0));
	}
	vec2 sub = floor(f * 2.0);
	float kr = hash(vec3(cell * 0.29, 3.0) + vec3(sub, 0.0));
	vec3 roof = kr > 0.6 ? vec3(0.66, 0.38, 0.27) : (kr > 0.25 ? vec3(0.6, 0.6, 0.63) : vec3(0.36, 0.38, 0.42));
	vec2 g = fract(f * 2.0);
	float street = 1.0 - step(0.12, g.x) * step(0.12, g.y);
	return mix(roof, vec3(0.2, 0.2, 0.22), street);
}

void fragment() {
	vec2 pcell = floor(UV * res);
	vec2 q = ((pcell + 0.5) / res) * 2.0 - 1.0;
	float r = length(q) / body;
	vec3 L = normalize(light_dir);
	float ct = cos(tilt);
	float st = sin(tilt);
	vec3 Lp = vec3(L.x, L.y * ct + L.z * st, -L.y * st + L.z * ct);
	vec3 sunset = vec3(1.0, 0.48, 0.2);
	if (r > 1.0) {
		// outer atmosphere: exponential glow, brightest on the sunward limb
		float h = r - 1.0;
		vec2 dir = normalize(q);
		float side = dot(dir, normalize(L.xy + vec2(1e-4)));
		float sunw = clamp(side * 0.6 + 0.5, 0.0, 1.0);
		float glow = exp(-h * 30.0) * 1.0 + exp(-h * 8.0) * 0.3;
		glow *= mix(0.12, 1.25, sunw * sunw * sunw) * atmo;
		glow *= smoothstep(1.0 / body, 1.0 / body - 0.06, r);   // reach zero inside the quad
		vec3 c = mix(rim.rgb, vec3(0.78, 0.96, 1.0), exp(-h * 50.0) * 0.6);
		c = mix(c, sunset, smoothstep(0.55, 0.0, abs(side + 0.05)) * 0.45 * exp(-h * 25.0));
		float a = clamp(glow, 0.0, 1.0);
		a = floor(a * 12.0 + 0.5) / 12.0;
		COLOR = vec4(c * 1.15, a * fade);
	} else {
	vec3 nv = vec3(q / body, sqrt(max(0.0, 1.0 - r * r)));
	vec3 n = vec3(nv.x, nv.y * ct + nv.z * st, -nv.y * st + nv.z * ct);
	L = Lp;
	vec3 V = vec3(0.0, st, ct);
	float rotA = TIME * spin;
	vec3 Ls = turn(L, rotA);
	float pix = 1.0 / max(res * body * 0.5, 1.0);
	float mu0 = max(nv.z, 0.25);
	vec3 spx = turn(n, rotA);
	vec2 cell;
	vec2 fin;
	float tedge;
	float tside;
	float tmaj;
	vec3 s = vtile(spx, vox, Ls, cell, fin, tedge, tside, tmaj);
	float tpx = pix / max(abs(tmaj), 0.5) / mu0;          // one pixel in face units
	float tile_px = 1.0 / max(vox, 1.0) / tpx;            // tile width in pixels
	// Raised columns: walk from the nearest column that could reach this
	// pixel back to its own; the first that reaches it wins.
	float face = 0.0;
	float hit_t = 0.0;
	float cityamt = clamp(base_lights + lights, 0.0, 1.2);
	float H = surf_at(cell).a * 4.0;
	float u = body * 0.5 / max(vox, 1.0);
	bool lifted = quality > 0 && tile_px >= 3.0 && kind != 3;
	if (lifted) {
		H = 0.0;
		for (int k = 12; k >= 0; k--) {
			float t = float(k) * 0.5;
			float rr;
			vec3 pj = q_to_spx(q + vec2(0.0, t * u), ct, st, rotA, rr);
			if (rr > 1.0) {
				continue;
			}
			vec2 cj;
			vec2 fj;
			float e_;
			float sd_;
			float mj_;
			vtile(pj, vox, Ls, cj, fj, e_, sd_, mj_);
			float Hj = floor(surf_at(cj).a * 4.0 + 0.5) + city_level(aux_at(cj), cityamt);
			if (Hj >= t - 0.01) {
				float rr2;
				vec3 ptop = q_to_spx(q + vec2(0.0, Hj * u), ct, st, rotA, rr2);
				vec2 c2;
				vec2 f2;
				float e2;
				float sd2;
				float mj2;
				vtile(ptop, vox, Ls, c2, f2, e2, sd2, mj2);
				H = Hj;
				hit_t = t;
				if (rr2 <= 1.0 && c2 == cj) {
					spx = ptop;
				} else {
					spx = pj;
					face = 1.0;
				}
				s = vtile(spx, vox, Ls, cell, fin, tedge, tside, tmaj);
				break;
			}
		}
	}
	vec4 sf = surf_at(cell);
	vec4 ax = aux_at(cell);
	vec3 col = sf.rgb;
	float mat = floor(ax.a * 8.0 + 0.5);
	bool water = mat < 0.5 && kind == 0;
	vec3 nvox = turn(s, -rotA);
	float built = city_level(ax, cityamt);
	if (built > 0.0) {
		mat = 8.0;
	}
	if (lifted || kind == 3) {
		col = mat > 7.5 ? city_texture(cell, fin, face, hit_t, H) : face > 0.0 ? side_texture(col, mat, hit_t, H, fin) : (kind == 3 ? col : top_texture(col, mat, cell, fin, TIME, tile_px >= 10.0 ? 4.0 : (tile_px >= 5.0 ? 2.0 : 1.0)));
	}
	// emissive features pulse a little
	vec3 emit = vec3(0.0);
	float em = 0.0;
	if (ax.r > 0.0) {
		emit = ax.r >= 0.75 ? pal[5].rgb : hi.rgb;
		em = 0.75 + 0.25 * sin(TIME * 2.0 + hash(vec3(cell, 3.0)) * 6.28);
		if (face > 0.0) {
			em *= 0.5;
		}
	}
	// cloud deck: bigger blocks floating above the peaks
	float cden = 0.0;
	float cface = 0.0;
	float cshadow = 0.0;
	vec2 cbv = vec2(1e3, 0.0);
	if (cloud_amt > 0.0) {
		float crot = TIME * spin * 1.7;
		vec3 cLs = turn(L, crot);
		float hc = lifted ? 4.3 : 0.0;
		float th = 1.2;
		float rr;
		vec2 cc;
		vec2 cf;
		float ce;
		float cside;
		float cmaj;
		vec3 cpx = q_to_spx(q + vec2(0.0, (hc + th) * u * (lifted ? 1.0 : 0.0)), ct, st, crot, rr);
		if (rr <= 1.0) {
			vtile(cpx, cvox, cLs, cc, cf, ce, cside, cmaj);
			cden = cloud_at(cc);
			float ctpx = pix / max(abs(cmaj), 0.5) / mu0;
			cbv = vec2(ce / ctpx, cside * step(4.0 * ctpx, 1.0 / cvox));
		}
		if (cden <= 0.0 && lifted) {
			for (int k = 0; k < 3; k++) {
				vec3 cpx3 = q_to_spx(q + vec2(0.0, (hc + th * 0.4 * float(k)) * u), ct, st, crot, rr);
				if (rr > 1.0) {
					continue;
				}
				vtile(cpx3, cvox, cLs, cc, cf, ce, cside, cmaj);
				float d3 = cloud_at(cc);
				if (d3 > 0.0) {
					cden = d3;
					cface = 1.0;
					break;
				}
			}
		}
		vec3 cpx2 = turn(normalize(n - L * 0.05), crot);
		vtile(cpx2, cvox, cLs, cc, cf, ce, cside, cmaj);
		cshadow = cloud_at(cc) > 0.0 ? 1.0 : 0.0;
		cshadow *= 1.0 - step(0.01, cden);
	}
	// ring shadow lanes
	float t_ = (ring_h * (1.0 - tilt / 1.2) - n.z) / max(L.z, 0.05);
	vec2 hit = n.xy + L.xy * t_;
	float rshadow = ring_density(length(hit)) * (1.0 - clear * 0.85);
	// lighting on the flat block face; south sides face down the screen
	float dayf = smoothstep(-0.2, 0.3, dot(nvox, L));
	float ndl = dot(nvox, L);
	float diff = clamp(ndl, 0.0, 1.0);
	float wrap = clamp((ndl + 0.18) / 1.18, 0.0, 1.0);
	float lit = mix(diff, wrap, 0.4);
	lit *= 1.0 - cshadow * 0.35;
	lit *= 1.0 - rshadow * 0.55;
	float term = smoothstep(0.35, 0.0, abs(ndl - 0.02));
	vec3 sunk = vec3(1.0, 0.945, 0.84) * 1.35;                 // warm, powerful key light
	vec3 sunc = mix(sunk, sunset * 1.3, term * 0.75 * atmo);
	lit = pow(lit, 0.85);
	vec3 shaded;
	if (face > 0.0) {
		shaded = col * (0.5 * dayf * (1.0 - cshadow * 0.3) * (1.0 - rshadow * 0.5) + 0.05) * sunc + col * vec3(0.1, 0.16, 0.3) * 0.2;
	} else {
		shaded = col * lit * sunc + col * vec3(0.1, 0.16, 0.3) * 0.25 * (1.0 - wrap);
		// bevel: lit rim toward the sun, dark seam away from it
		if (lifted && !water && mat < 7.5 && tile_px >= 6.0 && tedge / tpx < 1.0) {
			shaded = tside > 0.0 ? shaded + col * 0.24 * wrap : shaded * 0.7;
		}
	}
	if (water && face < 0.5) {
		vec3 hv = normalize(L + V);
		float spec = pow(max(dot(n, hv), 0.0), 180.0) * (1.0 - rshadow) * (1.0 - cshadow);
		float fres = pow(1.0 - max(dot(nvox, V), 0.0), 4.0);
		shaded += rim.rgb * fres * 0.25 * wrap;
		shaded += vec3(1.0, 0.92, 0.78) * step(0.3, spec) * 1.1;
		shaded += vec3(1.0, 0.85, 0.6) * pow(max(dot(n, hv), 0.0), 40.0) * 0.35 * (1.0 - cshadow);
		shaded += vec3(1.0, 0.92, 0.78) * pow(max(dot(nvox, hv), 0.0), 18.0) * 0.08;
	} else if (ax.b > 0.0 && face < 0.5) {
		vec3 hv = normalize(L + V);
		shaded += hi.rgb * pow(max(dot(nvox, hv), 0.0), 40.0) * 0.3 * ax.b * (1.0 - rshadow);
	}
	// settlements: lit windows on the night side (and a few by day),
	// glowing streets on the roofs
	if (built > 0.0) {
		float night = smoothstep(0.15, -0.1, ndl);
		float hb = hash(vec3(cell, 9.0));
		vec3 lc = hb > 0.85 ? vec3(1.0, 0.95, 0.82) : vec3(1.0, 0.64, 0.26);
		float glow = 0.0;
		if (face > 0.0) {
			vec2 w = vec2(fract(fin.x * 3.0), fract(hit_t * 2.0));
			float win = step(0.25, w.x) * step(w.x, 0.75);
			float on = step(0.3, hash(vec3(cell, floor(hit_t * 2.0)) + vec3(floor(fin.x * 3.0), 0.0, 2.0)));
			glow = win * on * mix(0.12, 1.0, night);
		} else if (lifted) {
			vec2 g = fract(fin * 2.0);
			float street = 1.0 - step(0.12, g.x) * step(0.12, g.y);
			glow = street * night * 0.9 + step(0.92, hash(vec3(cell, 4.0) + vec3(floor(fin * 4.0), 0.0))) * night;
		} else {
			glow = night * step(0.3, hb);
		}
		if (glow > 0.0) {
			emit = lc;
			em = max(em, glow * (1.0 - step(0.5, cden) * 0.8));
		}
	}
	shaded = mix(shaded, emit, clamp(em, 0.0, 1.0));
	if (cden > 0.0) {
		float clit = clamp((dot(n, L) + 0.18) / 1.18, 0.0, 1.0) * (1.0 - rshadow * 0.5);
		vec3 ccol = mix(cloud.rgb * vec3(0.8, 0.85, 0.92), cloud.rgb, step(0.8, cden));
		vec3 cl = ccol * (clit * mix(vec3(1.0), sunc, 0.5) * 1.22 + vec3(0.03, 0.04, 0.08));
		if (cface > 0.0) {
			cl = ccol * vec3(0.72, 0.78, 0.92) * (smoothstep(-0.2, 0.3, dot(n, L)) * 0.62 + 0.1);
		} else if (cbv.x < 1.0 && cbv.y != 0.0) {
			cl = cbv.y > 0.0 ? cl + vec3(0.12) * clit : cl * 0.78;
		}
		shaded = mix(shaded, cl, 0.95);
	}
	// atmospheric scattering over the blocks
	float mu = max(nv.z, 0.0);
	float limb = pow(1.0 - mu, 2.2);
	float dayhaze = smoothstep(-0.25, 0.4, dot(n, L));
	vec3 sky = mix(rim.rgb, vec3(0.75, 0.93, 1.0), 0.25);
	shaded = mix(shaded, sky * 1.1, clamp(limb * dayhaze * 0.6 + (1.0 - mu) * 0.04 * dayhaze, 0.0, 0.8) * atmo);
	shaded += sky * pow(1.0 - mu, 6.0) * dayhaze * 0.9 * atmo;
	shaded += sunset * term * limb * 0.4 * atmo;
	shaded += rim.rgb * pow(1.0 - mu, 4.0) * 0.08 * (1.0 - dayhaze) * atmo;
	shaded = quant(max(shaded, vec3(0.0)), levels, 0.0);
	COLOR = vec4(shaded, vox > 0.0 ? fade : 0.0);
}
}
