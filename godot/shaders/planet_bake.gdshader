shader_type canvas_item;
render_mode blend_disabled;
// Bakes one planet into a small tile atlas, once, when the planet loads, so
// the per-frame planet shader (planet.gdshader) only does texture lookups.
// One texel per voxel tile: the sphere is cut into 6 cube faces of 2N x 2N
// tiles (the same cube-sphere grid as vtile() in planet.gdshader).
//   rows [0, 2N)        surface: rgb albedo, a = block height / 4
//   rows [2N, 4N)       aux: r emissive (0 none, <0.75 rim colour, >=0.75 core
//                       colour), g city priority, b gloss, a material / 8
//   rows [4N, 4N + 2cN) clouds (cloud grid cN): r density (0, 0.6, 1)
// Materials: 0 water, 1 sand, 2 grass, 3 forest, 4 rock, 5 snow/ice,
// 6 volcanic crust, 7 other.

uniform float N = 60.0;
uniform float cN = 36.0;
uniform vec2 size = vec2(720.0, 336.0);
uniform int kind = 0;
uniform vec4 pal[8] : source_color;
uniform vec4 hi : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float cloud_amt = 0.0;
uniform float sea = 0.5;
uniform float seed = 0.0;
uniform float edge_glow = 0.0;
uniform float storm = 1.0;
const int quality = 2;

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


vec3 face_dir(int f, vec2 uv) {
	vec3 dm;
	vec3 du;
	vec3 dv;
	if (f < 2) {
		dm = vec3(f == 0 ? 1.0 : -1.0, 0.0, 0.0);
		du = vec3(0.0, 1.0, 0.0);
		dv = vec3(0.0, 0.0, 1.0);
	} else if (f < 4) {
		dm = vec3(0.0, f == 2 ? 1.0 : -1.0, 0.0);
		du = vec3(1.0, 0.0, 0.0);
		dv = vec3(0.0, 0.0, 1.0);
	} else {
		dm = vec3(0.0, 0.0, f == 4 ? 1.0 : -1.0);
		du = vec3(1.0, 0.0, 0.0);
		dv = vec3(0.0, 1.0, 0.0);
	}
	return normalize(dm + du * uv.x + dv * uv.y);
}

// albedo, height, aux for the tile whose centre direction is s
void surface(vec3 s, out vec3 col, out float H, out vec4 aux) {
	float sd0 = mod(seed, 17.0);
	vec3 sp = s * 2.3 + vec3(sd0);
	float h2 = fbm(sp * 1.7 + 4.0, octs(3));
	col = pal[0].rgb;
	H = 0.0;
	float emit = 0.0;
	float city = 0.0;
	float gloss = 0.0;
	float mat = 7.0;
	float lat = abs(s.z);
	vec3 tid = floor(s * 997.0);
	if (kind == 0) {
		vec3 wv = vec3(fbm(sp * 0.9 + 11.0, octs(3)), fbm(sp * 0.9 + 23.0, octs(3)), fbm(sp * 0.9 + 37.0, octs(3))) - 0.5;
		vec3 cp = sp + wv * 1.25;
		float h = fbm(cp, octs(6));
		float mtn = ridged(cp * 2.2 + 5.0, octs(4));
		float moist = fbm(sp * 1.3 + 51.0, octs(3));
		float cap = 0.935 + (fbm(sp * 5.0 + 2.0, octs(4)) - 0.5) * 0.08;
		if (h < sea) {
			float dpt = clamp((sea - h) / 0.16, 0.0, 1.0);
			dpt = floor(dpt * 4.0) / 4.0;
			col = mix(pal[2].rgb, pal[1].rgb, smoothstep(0.0, 0.3, dpt));
			col = mix(col, pal[0].rgb, smoothstep(0.3, 1.0, dpt));
			mat = 0.0;
			gloss = 1.0;
		} else {
			float e = (h - sea) / (1.0 - sea);
			float temp = 1.0 - pow(lat, 8.0) * 0.9 - e * 0.55 + (moist - 0.5) * 0.15;
			vec3 forest = pal[3].rgb * vec3(0.82, 0.92, 0.82);
			vec3 grass = pal[4].rgb;
			vec3 steppe = pal[5].rgb;
			vec3 desert = mix(pal[6].rgb, vec3(0.86, 0.7, 0.47), 0.45);
			vec3 tundra = mix(pal[5].rgb, vec3(0.55, 0.55, 0.5), 0.6);
			col = desert;
			mat = 1.0;
			if (moist >= 0.4) { col = steppe; mat = 2.0; }
			if (moist >= 0.5) { col = grass; mat = 2.0; }
			if (moist >= 0.6) { col = forest; mat = 3.0; }
			if (e < 0.03) { col = mix(pal[6].rgb, vec3(0.85, 0.8, 0.6), 0.5); mat = 1.0; }
			if (temp <= 0.33) { col = tundra; mat = 2.0; }
			float m = step(0.55, mtn) * step(0.08, e);
			if (m > 0.0) { col = mix(col, vec3(0.46, 0.42, 0.38), 0.85); mat = 4.0; }
			float snow = step(0.78, mtn * 0.6 + e * 0.7) * step(0.2, e) + step(temp, 0.2);
			if (snow > 0.0) { col = pal[7].rgb; mat = 5.0; }
			col *= 0.94 + 0.12 * hash(tid * 0.37 + 3.0);
			H = 1.0 + step(0.3, e) + m;
			// cities: dense regions and corridors; the priority lets them
			// spread as the ring is cleared
			float region = fbm(sp * 3.5 + 71.0, octs(3));
			float road = step(abs(fbm(sp * 6.0 + 13.0, octs(3)) - 0.5), 0.03);
			float cl = hash(tid * 0.731 + 5.0);
			city = clamp(smoothstep(0.45, 0.8, region) * (0.5 + cl * 0.5) + road * 0.35 * cl, 0.0, 1.0);
			if (mat == 4.0 || mat == 5.0) { city *= 0.2; }
		}
		if (lat > cap) {
			col = pal[7].rgb * (0.95 + 0.08 * hash(tid * 0.37));
			mat = 5.0;
			H = 2.0;
			city = 0.0;
		}
	} else if (kind == 1) {
		float h = fbm(sp, octs(5));
		col = ramp(floor((h * 1.1 + h2 * 0.2 - 0.15) * 5.0) / 5.0, 0, 4);
		float crack = abs(fbm(sp * 1.4 + 9.0, octs(4)) - 0.5);
		emit = step(crack, 0.018) * 0.5 + step(crack, 0.007) * 0.5;
		vec3 vv = voro(sp * 1.1 + 3.0);
		if (vv.x < 0.12 && vv.z > 0.7) { emit = 1.0; }
		mat = 6.0;
		H = emit > 0.0 ? 0.0 : step(0.47, h) + step(0.6, h);
	} else if (kind == 2) {
		float h = fbm(sp, octs(5));
		col = ramp(floor((h * 1.1 + 0.1) * 5.0) / 5.0, 0, 4);
		if (abs(h2 - 0.5) < 0.016) { col = pal[4].rgb; H = 0.0; } else { H = step(0.47, h) + step(0.6, h); }
		gloss = 0.5;
		mat = 5.0;
	} else if (kind == 3) {
		vec3 ts = s;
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
			float ang = atan(so.y, so.x) + sdist * 3.5;
			float sp_ = sin(ang * 2.0) * 0.5 + 0.5;
			vec3 sc = mix(hi.rgb, hi.rgb * 0.6 + vec3(0.25, 0.1, 0.05), sp_);
			col = mix(col, mix(sc, pal[4].rgb, smoothstep(0.8, 1.6, sdist) * 0.6), smoothstep(1.6, 0.7, sdist) * storm);
			col = mix(col, col * 0.75, smoothstep(0.12, 0.0, abs(sdist - 1.15)) * storm);
		}
		float pr = length(s.xy);
		float ang = atan(s.y, s.x);
		float swirl = sin(ang * 2.0 + log(max(pr, 0.01)) * 7.0);
		if (pr < 0.16 && s.z > 0.0 && swirl > 0.2) {
			col = mix(col, pal[0].rgb, 0.5);
		}
		mat = 7.0;
	} else if (kind == 4) {
		float h = fbm(sp, octs(5));
		vec3 v = voro(sp * 1.6);
		col = ramp(v.z * 0.75 + h * 0.35, 0, 5);
		gloss = edge_glow > 0.5 ? 0.8 : 0.35;
		H = 1.0 + floor(v.z * 2.99);
		if (v.y < 0.06) {
			if (edge_glow > 0.5) { emit = 0.5; } else { col *= 0.55; }
			H = 0.0;
		}
		mat = 7.0;
	} else if (kind == 5) {
		float w = fbm(sp + vec3(fbm(sp * 1.3, octs(3))) * 1.6, octs(4));
		col = ramp(floor((w * 1.3 - 0.15) * 6.0) / 6.0, 0, 5);
		emit = step(abs(w - 0.5), 0.02) * 0.5;
		H = step(0.47, w) + step(0.6, w);
		mat = 7.0;
	} else if (kind == 6) {
		float h = fbm(sp, octs(5));
		float dune = sin(sp.x * 7.0 + h * 9.0) * 0.5 + 0.5;
		col = ramp(floor((dune * 0.45 + h * 0.75 - 0.1) * 6.0) / 6.0, 0, 5);
		H = step(0.47, h) + step(0.6, h);
		mat = 1.0;
	} else {
		float h = fbm(sp, octs(5));
		col = ramp(floor((h * 1.2 - 0.1) * 5.0) / 5.0, 0, 4);
		float pr = length(s.xy) * (s.z < 0.0 ? 2.0 : 1.0);
		float oval = 0.34 + (fbm(vec3(s.xy * 3.0, 0.0) + sd0, 3) - 0.5) * 0.22;
		float d = abs(pr - oval);
		emit = step(d, 0.04) * 0.5 + step(d, 0.018) * 0.5;
		H = emit > 0.0 ? 0.0 : step(0.47, h) + step(0.6, h);
		mat = 4.0;
	}
	aux = vec4(emit, city, gloss, mat / 8.0);
}

float cloud_at(vec3 cs) {
	float sd0 = mod(seed, 17.0);
	vec3 cw = cyclones(cs, sd0 + 9.0);
	vec3 cq = cw * 3.0 + vec3(sd0 + 20.0);
	vec3 cwarp = vec3(fbm(cq * 0.7, octs(3)), fbm(cq * 0.7 + 5.2, octs(3)), 0.0) - 0.5;
	float c = fbm(cq + cwarp * 1.6, octs(5));
	float thr = 0.68 - cloud_amt * 0.3;
	return cloud_amt <= 0.0 ? 0.0 : step(thr, c) * (c > thr + 0.08 ? 1.0 : 0.6);
}

void fragment() {
	vec2 px = floor(UV * size);
	float n2 = 2.0 * N;
	if (px.y < 2.0 * n2) {
		float row = px.y < n2 ? px.y : px.y - n2;
		int f = int(floor(px.x / n2));
		if (f > 5) {
			COLOR = vec4(0.0);
		} else {
			float i = px.x - float(f) * n2;
			vec2 uv = (vec2(i, row) - N + 0.5) / N;
			vec3 s = face_dir(f, uv);
			vec3 col;
			float H;
			vec4 aux;
			surface(s, col, H, aux);
			COLOR = px.y < n2 ? vec4(clamp(col, 0.0, 1.0), H / 4.0) : aux;
		}
	} else {
		float c2 = 2.0 * cN;
		float row = px.y - 2.0 * n2;
		int f = int(floor(px.x / c2));
		if (f > 5 || row >= c2) {
			COLOR = vec4(0.0);
		} else {
			float i = px.x - float(f) * c2;
			vec2 uv = (vec2(i, row) - cN + 0.5) / cN;
			COLOR = vec4(cloud_at(face_dir(f, uv)), 0.0, 0.0, 1.0);
		}
	}
}
