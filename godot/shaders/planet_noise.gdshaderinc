// Shared noise for the HD planet (planet_hd_bake.gdshader bakes with it,
// planet_hd.gdshader adds close-up detail with it). Gradient noise, so the
// terrain reads smooth and natural rather than blocky.

vec3 pn_hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

float pn_hash1(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Perlin-style gradient noise, roughly -1..1.
float gnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(mix(dot(pn_hash3(i), f), dot(pn_hash3(i + vec3(1.0, 0.0, 0.0)), f - vec3(1.0, 0.0, 0.0)), u.x),
				mix(dot(pn_hash3(i + vec3(0.0, 1.0, 0.0)), f - vec3(0.0, 1.0, 0.0)), dot(pn_hash3(i + vec3(1.0, 1.0, 0.0)), f - vec3(1.0, 1.0, 0.0)), u.x), u.y),
			mix(mix(dot(pn_hash3(i + vec3(0.0, 0.0, 1.0)), f - vec3(0.0, 0.0, 1.0)), dot(pn_hash3(i + vec3(1.0, 0.0, 1.0)), f - vec3(1.0, 0.0, 1.0)), u.x),
				mix(dot(pn_hash3(i + vec3(0.0, 1.0, 1.0)), f - vec3(0.0, 1.0, 1.0)), dot(pn_hash3(i + vec3(1.0, 1.0, 1.0)), f - vec3(1.0, 1.0, 1.0)), u.x), u.y), u.z);
}

// Fractal sum mapped to about 0..1 (0.5 average).
float pfbm(vec3 p, int oct) {
	float a = 0.5;
	float s = 0.0;
	float norm = 0.0;
	for (int i = 0; i < 10; i++) {
		if (i >= oct) {
			break;
		}
		s += a * gnoise(p);
		norm += a;
		p = p * 2.02 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return clamp(s / norm * 0.85 + 0.5, 0.0, 1.0);
}

// Ridged fractal: sharp crests for mountain chains, 0..1.
float pridge(vec3 p, int oct) {
	float a = 0.5;
	float s = 0.0;
	float norm = 0.0;
	float prev = 1.0;
	for (int i = 0; i < 8; i++) {
		if (i >= oct) {
			break;
		}
		float r = 1.0 - abs(gnoise(p));
		r *= r;
		s += a * r * prev;
		prev = r;
		norm += a;
		p = p * 2.07 + vec3(4.1, 1.3, 7.7);
		a *= 0.5;
	}
	return s / norm;
}

// Voronoi: x = distance to the nearest site, y = gap to the second, z = cell id.
vec3 pvoro(vec3 p) {
	vec3 b = floor(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float id = 0.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 c = b + vec3(float(x), float(y), float(z));
				vec3 site = c + vec3(pn_hash1(c), pn_hash1(c + 7.1), pn_hash1(c + 3.3));
				float d = length(site - p);
				if (d < f1) {
					f2 = f1;
					f1 = d;
					id = pn_hash1(c + 1.9);
				} else if (d < f2) {
					f2 = d;
				}
			}
		}
	}
	return vec3(f1, f2 - f1, id);
}

// Cube-sphere atlas: 6 faces laid out 3 x 2. Direction -> face and face uv (-1..1).
vec3 cube_uv(vec3 d) {
	vec3 a = abs(d);
	if (a.x >= a.y && a.x >= a.z) {
		return d.x > 0.0 ? vec3(-d.z / a.x, -d.y / a.x, 0.0) : vec3(d.z / a.x, -d.y / a.x, 1.0);
	} else if (a.y >= a.z) {
		return d.y > 0.0 ? vec3(d.x / a.y, d.z / a.y, 2.0) : vec3(d.x / a.y, -d.z / a.y, 3.0);
	}
	return d.z > 0.0 ? vec3(d.x / a.z, -d.y / a.z, 4.0) : vec3(-d.x / a.z, -d.y / a.z, 5.0);
}

vec3 cube_dir(float face, vec2 uv) {
	int f = int(face + 0.5);
	vec3 d;
	if (f == 0) {
		d = vec3(1.0, -uv.y, -uv.x);
	} else if (f == 1) {
		d = vec3(-1.0, -uv.y, uv.x);
	} else if (f == 2) {
		d = vec3(uv.x, 1.0, uv.y);
	} else if (f == 3) {
		d = vec3(uv.x, -1.0, -uv.y);
	} else if (f == 4) {
		d = vec3(uv.x, -uv.y, 1.0);
	} else {
		d = vec3(-uv.x, -uv.y, -1.0);
	}
	return normalize(d);
}
