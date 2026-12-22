shader_type canvas_item;
render_mode unshaded;
// Planet landings (v0.29): the descent and ascent view. A real perspective
// camera above a curved planet, ray-cast per pixel at full resolution:
// lit terrain with soft relief (band-limited fbm, analytic-free normals from
// small offsets), sea glint, a cloud deck with shadows on the ground,
// atmospheric haze and a sky that darkens to stars with altitude. Airless
// moons get black sky, stars, crater fields and Terra hanging overhead.
// Drawn on a full-screen ColorRect (src/planets/descent.gd).

#include "res://shaders/landing_common.gdshaderinc"

uniform vec2 view_size = vec2(1920.0, 1080.0);
uniform float alt = 80.0;            // camera altitude, km
uniform float pitch = 0.5;           // radians from straight down toward "ahead" (screen up)
uniform float bank = 0.0;            // roll, radians
uniform float fov = 1.05;            // vertical field of view, radians
uniform vec2 travel = vec2(0.0);     // ground offset under the camera, km
uniform int biome = 0;               // 0 = Terra (temperate), 1 = Selka (lunar)
uniform float atmo = 1.0;            // 1 with an atmosphere, 0 airless
uniform float planet_r = 1400.0;     // km (small, so the curve shows from high up)
uniform float cloud_alt = 6.0;       // km
uniform float cloud_cover = 0.48;    // 0..1
uniform float cloud_fog = 0.0;       // 0..1: inside the cloud deck
uniform float time = 0.0;
uniform vec3 sun = vec3(-0.45, 0.55, 0.62);   // toward the sun: x right, y ahead, z up
uniform float seed = 3.0;
uniform float heat = 0.0;            // entry plasma: warms the edges of the view
uniform float rush = 0.0;            // speed streaks through the cloud deck
uniform float relief_k = 24.0;       // vertical exaggeration of the terrain relief
// The planet's orbital HD look (src/galaxy/planet_hd.gd atlases): far ground
// and the far cloud deck blend into it, so the world you saw from orbit is the
// one you fall into, with the procedural detail taking over close up.
uniform sampler2D hd_surf : filter_linear_mipmap, repeat_disable;
uniform sampler2D hd_misc : filter_linear_mipmap, repeat_disable;
uniform float hd_on = 0.0;
uniform float hd_F = 1024.0;
uniform float hd_G = 8.0;
uniform sampler2D city_tex : filter_linear_mipmap, repeat_disable;   // a capital from the air (city_air.gd)
uniform vec4 city_at = vec4(0.0);    // its middle from the camera's foot (km: x right, y ahead) and size; 0 = none
uniform float city_sea = 0.0;        // 1 = it stands in the sea, 0 = on dry land
uniform mat3 hd_basis = mat3(1.0);   // local (east, north, up) -> planet directions

vec3 hd_cube_uv(vec3 d) {
	vec3 a = abs(d);
	if (a.x >= a.y && a.x >= a.z) {
		return d.x > 0.0 ? vec3(-d.z / a.x, -d.y / a.x, 0.0) : vec3(d.z / a.x, -d.y / a.x, 1.0);
	} else if (a.y >= a.z) {
		return d.y > 0.0 ? vec3(d.x / a.y, d.z / a.y, 2.0) : vec3(d.x / a.y, -d.z / a.y, 3.0);
	}
	return d.z > 0.0 ? vec3(d.x / a.z, -d.y / a.z, 4.0) : vec3(-d.x / a.z, -d.y / a.z, 5.0);
}

vec2 hd_uv(vec3 n_local) {
	vec3 c = hd_cube_uv(normalize(hd_basis * n_local));
	float S = hd_F + 2.0 * hd_G;
	vec2 local = clamp(c.xy * 0.5 + 0.5, 0.0, 1.0) * hd_F + hd_G;
	vec2 cell = vec2(mod(c.z, 3.0), floor(c.z / 3.0));
	return (cell * S + local) / (vec2(3.0, 2.0) * S);
}

vec3 sun_n() { return normalize(sun); }

// ray / sphere (centre c, radius r): nearest positive t, or -1
float sphere_t(vec3 ro, vec3 rd, vec3 c, float r, bool far_side) {
	vec3 oc = ro - c;
	float b = dot(oc, rd);
	float cc = dot(oc, oc) - r * r;
	float h = b * b - cc;
	if (h < 0.0) return -1.0;
	h = sqrt(h);
	float t = far_side ? -b + h : -b - h;
	if (t < 0.0) t = -b + h;
	return t > 0.0 ? t : -1.0;
}

// terrain height (0..1, sea 0.5 on Terra) at ground coords q (km)
float terrain(vec2 q, float px) {
	if (biome == 1) {
		float m = lh_fbm(q * 0.012 + seed, px * 0.012, 5);
		float d = lh_fbm(q * 0.6 + seed * 3.1, px * 0.6, 8) * 0.06;
		vec2 c1 = lh_craters(q * 0.03 + seed, px * 0.03);
		vec2 c2 = lh_craters(q * 0.22 + seed * 1.7, px * 0.22);
		vec2 c3 = lh_craters(q * 1.6 + seed * 2.3, px * 1.6);
		return 0.5 + (m - 0.5) * 0.25 + d + c1.x * 0.5 + c2.x * 0.12 + c3.x * 0.03;
	}
	vec2 w = vec2(lh_fbm(q * 0.004 + seed, px * 0.004, 4), lh_fbm(q * 0.004 - seed, px * 0.004, 4));
	float h = lh_fbm(q * 0.0045 + w * 1.6 + seed * 1.3, px * 0.0045, 13);
	// ridges inland
	float r = 1.0 - abs(lh_fbm(q * 0.02 + 11.0, px * 0.02, 9) * 2.0 - 1.0);
	h += smoothstep(0.52, 0.7, h) * r * r * 0.12;
	return h;
}

float clouds(vec2 q, float px) {
	vec2 drift = vec2(time * 0.012, time * 0.004);
	float c = lh_fbm(q * 0.035 + drift + seed * 0.7, px * 0.035, 7);
	c += (lh_fbm(q * 0.006 - seed, px * 0.006, 3) - 0.5) * 0.5;
	return smoothstep(1.0 - cloud_cover - 0.1, 1.0 - cloud_cover + 0.16, c);
}

vec3 sky(vec3 rd, float elev) {
	float space = smoothstep(18.0, 90.0, alt) * atmo + (1.0 - atmo);
	vec3 zen = mix(vec3(0.16, 0.36, 0.78), vec3(0.004, 0.008, 0.02), space);
	vec3 hor = mix(vec3(0.62, 0.78, 0.96), vec3(0.18, 0.36, 0.7), space * 0.8);
	vec3 col = mix(hor, zen, pow(clamp(elev * 2.4 + 0.1, 0.0, 1.0), 0.6));
	if (atmo < 0.5) col = vec3(0.004, 0.006, 0.012);
	// stars where the sky is dark
	float dark = atmo > 0.5 ? space : 1.0;
	if (dark > 0.05) {
		vec2 sp = vec2(atan(rd.x, rd.y), asin(clamp(rd.z, -1.0, 1.0))) * 220.0;
		vec2 cell = floor(sp);
		vec2 r = lh_hash22(cell);
		float d = length(fract(sp) - r);
		float s = smoothstep(0.09, 0.0, d) * step(0.86, lh_hash2(cell + 3.1));
		col += vec3(0.9, 0.95, 1.0) * s * dark * (0.5 + lh_hash2(cell + 9.0));
	}
	// sun glow
	float sd = max(dot(rd, sun_n()), 0.0);
	col += vec3(1.0, 0.9, 0.7) * pow(sd, 400.0) * 3.0 + vec3(1.0, 0.75, 0.5) * pow(sd, 12.0) * 0.25 * atmo;
	// Terra overhead, seen from the moon
	if (biome == 1) {
		vec3 tdir = normalize(vec3(0.35, 0.8, 0.5));
		float ang = acos(clamp(dot(rd, tdir), -1.0, 1.0));
		float tr = 0.16;
		if (ang < tr * 1.08) {
			vec3 ax = normalize(cross(tdir, vec3(0.0, 0.0, 1.0)));
			vec3 ay = cross(ax, tdir);
			vec2 dp = vec2(dot(rd, ax), dot(rd, ay)) / sin(tr);
			float rr = length(dp);
			if (rr < 1.0) {
				vec3 n = normalize(vec3(dp, sqrt(1.0 - rr * rr)));
				float th = lh_fbm3(n * 3.0 + 4.0, 6);
				float cl = smoothstep(0.5, 0.65, lh_fbm3(n * 4.5 + vec3(time * 0.01, 0.0, 9.0), 5));
				vec3 base = lh_temperate(th, lh_fbm3(n * 7.0, 3), 0.0, n.y);
				base = mix(base, vec3(0.95), cl * 0.85);
				vec3 L = normalize(vec3(-0.7, 0.2, 0.5));
				float lit = smoothstep(-0.15, 0.4, dot(n, L));
				col = base * (0.03 + lit * 1.1) + vec3(0.35, 0.6, 1.0) * pow(1.0 - n.z, 3.0) * 0.6 * lit;
			} else {
				col += vec3(0.3, 0.55, 1.0) * smoothstep(1.08, 1.0, rr) * 0.5;
			}
		}
	}
	return col;
}

void fragment() {
	vec2 frag = UV * view_size;
	vec2 p = (frag - 0.5 * view_size) / view_size.y;    // -0.5..0.5 vertically
	p.y = -p.y;                                          // up the screen
	float tf = tan(fov * 0.5) * 2.0;
	vec3 fwd = normalize(vec3(0.0, sin(pitch), -cos(pitch)));
	vec3 right = vec3(1.0, 0.0, 0.0);
	vec3 up = normalize(cross(right, fwd));
	float cb = cos(bank), sb = sin(bank);
	vec3 r2 = right * cb + up * sb;
	vec3 u2 = up * cb - right * sb;
	vec3 rd = normalize(fwd + (r2 * p.x + u2 * p.y) * tf);
	vec3 ro = vec3(0.0, 0.0, alt);
	vec3 C = vec3(0.0, 0.0, -planet_r);
	float pix_ang = tf / view_size.y;                    // radians per pixel

	vec3 col;
	float t = sphere_t(ro, rd, C, planet_r, false);
	float elev = rd.z;
	if (t > 0.0) {
		vec3 P = ro + rd * t;
		vec3 N0 = normalize(P - C);
		vec2 q = P.xy + travel;
		float px = t * pix_ang / max(abs(dot(rd, N0)), 0.12);
		float h = terrain(q, px);
		float e = max(px * 1.5, 0.004);
		float hx = terrain(q + vec2(e, 0.0), px);
		float hy = terrain(q + vec2(0.0, e), px);
		float relief = biome == 1 ? 3.2 : 1.6;
		if (city_at.z > 0.0 && biome == 0) {     // the ground a city was built on
			vec2 cd = (P.xy - city_at.xy) / city_at.zw;
			float site = 1.0 - smoothstep(0.45, 1.5, length(cd * vec2(1.0, 0.6)));
			float want = city_sea > 0.5 ? 0.47 : 0.53;
			h = mix(h, want + (h - 0.5) * 0.08, site);
			hx = mix(hx, want + (hx - 0.5) * 0.08, site);
			hy = mix(hy, want + (hy - 0.5) * 0.08, site);
		}
		// soften the relief from far away so the sphere shape dominates
		relief *= mix(1.0, 0.35, smoothstep(40.0, 400.0, t));
		vec2 g = vec2(hx - h, hy - h) / e;
		bool sea = biome == 0 && h < 0.5;
		if (sea) g *= 0.04;
		vec3 n = normalize(N0 + vec3(-g * relief * relief_k, 0.0));
		// far away, the ground is the planet as seen from orbit: its albedo,
		// and its seas lie flat (and glint) where the orbital map has water
		float hd_w = hd_on * smoothstep(18.0, 110.0, t);
		vec3 hd_alb = vec3(0.0);
		float hd_sea = 0.0;
		if (hd_w > 0.001) {
			hd_alb = textureLod(hd_surf, hd_uv(N0), clamp(log2(px * hd_F / (planet_r * 1.57)), 0.0, 6.0)).rgb;
			hd_sea = smoothstep(0.03, 0.12, hd_alb.b - max(hd_alb.r, hd_alb.g * 0.9));
			n = normalize(mix(n, N0, hd_w * max(hd_sea, 0.6)));
			sea = mix(sea ? 1.0 : 0.0, hd_sea, hd_w) > 0.5;
			if (city_at.z > 0.0 && t < 60.0) sea = h < 0.5;
		}
		vec3 L = sun_n();
		float diff = max(dot(n, L), 0.0);
		float slope = clamp(length(g) * 0.15, 0.0, 1.0);
		vec3 alb;
		if (biome == 1) {
			float mare = lh_fbm(q * 0.008 + seed * 2.0, px * 0.008, 4);
			float bright = smoothstep(0.78, 0.9, lh_fbm(q * 0.05 + 5.0, px * 0.05, 4)) * 0.4;
			alb = lh_lunar(mare, bright) * (0.9 + 0.2 * lh_fbm(q * 2.0, px * 2.0, 4));
		} else {
			float moist = lh_fbm(q * 0.03 + 3.3, px * 0.03, 6);
			alb = lh_temperate(h, moist, slope, 0.0);
			// field patchwork near the ground
			float fields = smoothstep(14.0, 2.0, t) * step(0.505, h) * step(h, 0.62);
			if (fields > 0.0) {
				vec2 fq = q * 1.8;
				vec2 fc = floor(fq + lh_noise2(fq * 0.3) * 0.6);
				float pick = lh_hash2(fc);
				vec3 fcol = mix(vec3(0.48, 0.56, 0.26), vec3(0.62, 0.58, 0.32), pick);
				fcol = mix(fcol, vec3(0.25, 0.42, 0.18), step(0.7, pick));
				alb = mix(alb, fcol, fields * 0.45 * smoothstep(0.35, 0.7, lh_fbm(q * 0.15, px * 0.15, 3)));
			}
		}
		if (hd_w > 0.001) alb = mix(alb, hd_alb, hd_w);
		// cloud shadows on the ground
		float shade = 1.0;
		if (atmo > 0.5 && cloud_cover > 0.01) {
			vec2 sq = q + L.xy / max(L.z, 0.2) * cloud_alt;
			shade = 1.0 - 0.55 * clouds(sq, px);
		}
		vec4 town = vec4(0.0);
		if (city_at.z > 0.0) {
			vec2 cuv = (P.xy - city_at.xy) / city_at.zw + 0.5;
			cuv.y = 1.0 - cuv.y;
			if (cuv.x > 0.0 && cuv.x < 1.0 && cuv.y > 0.0 && cuv.y < 1.0) town = texture(city_tex, cuv);
			if (town.a > 0.3) sea = false;
		}
		vec3 amb = atmo > 0.5 ? vec3(0.32, 0.42, 0.6) : vec3(0.05, 0.055, 0.07);
		col = alb * (amb * (0.55 + 0.45 * n.z) + vec3(1.0, 0.95, 0.86) * 1.25 * diff * shade);
		if (sea) {
			// waves, as long as the view can still show
			float wl = max(px * 9.0, 0.25);
			vec2 wq2 = q / wl;
			float ph = time * 1.1;
			vec2 swell = vec2(cos(wq2.x * 1.1 + wq2.y * 0.5 + 1.6 * sin(wq2.y * 0.4 + ph * 0.3) + ph), cos(wq2.y * 1.3 - wq2.x * 0.6 + 1.6 * sin(wq2.x * 0.3) - ph * 0.8));
			vec3 R = reflect(rd, normalize(n + vec3(swell * 0.05, 0.0)));
			float glint = pow(max(dot(R, L), 0.0), 120.0) * shade;
			col += vec3(1.0, 0.92, 0.75) * glint * 1.6;
			col += vec3(0.08, 0.16, 0.24) * pow(1.0 - max(dot(-rd, n), 0.0), 4.0);
		}
		// airless terminator bite and long crater shadows
		if (biome == 1) col *= 0.75 + 0.35 * smoothstep(-0.05, 0.3, dot(n, L));
		// the city: its own lights, brighter than the ground round it
		col = mix(col, town.rgb * 1.25, town.a);
		// haze
		if (atmo > 0.5) {
			float dens = exp(-alt / 9.0) * 0.06 + 0.0025;
			float fog = 1.0 - exp(-t * dens);
			vec3 haze = mix(vec3(0.62, 0.76, 0.94), vec3(0.5, 0.66, 0.92), smoothstep(10.0, 80.0, alt));
			col = mix(col, haze, clamp(fog, 0.0, 0.92));
		}
		// cloud deck between the camera and the ground
		if (atmo > 0.5 && alt > cloud_alt) {
			float tc = sphere_t(ro, rd, C, planet_r + cloud_alt, false);
			if (tc > 0.0 && tc < t) {
				vec3 Pc = ro + rd * tc;
				vec2 cq = Pc.xy + travel;
				float cpx = tc * pix_ang;
				float c = clouds(cq, cpx);
				float hd_c = hd_on * smoothstep(25.0, 140.0, tc);
				if (hd_c > 0.001) {
					vec3 Nc = normalize(Pc - C);
					c = mix(c, textureLod(hd_misc, hd_uv(Nc), 1.0).r, hd_c);
				}
				if (city_at.z > 0.0) {     // the clouds part over the city
					vec2 cd = (Pc.xy - city_at.xy * (1.0 - cloud_alt / max(alt, 7.0))) / (city_at.zw * 0.75);
					c *= smoothstep(0.35, 0.95, length(cd * vec2(1.0, 0.6)));
				}
				float self = clouds(cq + L.xy * 1.2, cpx);
				vec3 ccol = mix(vec3(0.62, 0.68, 0.78), vec3(1.0, 0.99, 0.97), clamp(1.0 - self * 0.6 + diff * 0.2, 0.0, 1.0));
				float cfog = 1.0 - exp(-tc * (exp(-alt / 9.0) * 0.05 + 0.002));
				ccol = mix(ccol, vec3(0.7, 0.8, 0.95), cfog * 0.6);
				col = mix(col, ccol, c * 0.95);
			}
		}
		// thin bright limb where the atmosphere meets space
		if (atmo > 0.5) {
			float graze = 1.0 - abs(dot(rd, N0));
			col += vec3(0.35, 0.55, 0.9) * pow(graze, 6.0) * smoothstep(20.0, 120.0, alt) * 0.8;
		}
	} else {
		col = sky(rd, elev);
		// glowing atmosphere band over the horizon
		if (atmo > 0.5) {
			vec3 oc = ro - C;
			float b = dot(oc, rd);
			float closest = sqrt(max(dot(oc, oc) - b * b, 0.0)) - planet_r;
			float band = exp(-max(closest, 0.0) / (6.0 + alt * 0.05));
			col = mix(col, vec3(0.45, 0.68, 1.0), band * 0.8 * smoothstep(8.0, 60.0, alt));
		}
	}

	// inside the cloud deck: soft wisps rushing past in depth layers
	if (cloud_fog > 0.001) {
		float acc = 0.0;
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			float z = fract(time * (0.35 + rush * 0.9) + fi * 0.25);
			float sc = mix(3.5, 0.6, z);
			vec2 wq = p * sc + vec2(fi * 7.3, fi * 3.1 + time * 0.2);
			float w = lh_fbm(wq * 2.0, sc * 2.0 / view_size.y, 6);
			float a = smoothstep(0.4, 0.75, w) * sin(z * 3.14159);
			acc = max(acc, a);
		}
		vec3 wcol = mix(vec3(0.72, 0.78, 0.86), vec3(0.98, 0.99, 1.0), acc);
		col = mix(col, wcol, clamp(cloud_fog * (0.55 + 0.45 * acc), 0.0, 1.0));
	}

	// entry heat: the plasma lights the edges of the view
	if (heat > 0.001) {
		float edge = smoothstep(0.25, 0.9, length(p * vec2(0.8, 1.2)));
		float flick = 0.85 + 0.15 * lh_noise2(vec2(time * 9.0, p.x * 4.0));
		col += vec3(1.0, 0.42, 0.12) * heat * edge * 0.55 * flick;
		col = mix(col, col * vec3(1.15, 0.9, 0.8), heat * 0.35);
	}
	// lens vignette
	col *= 1.0 - 0.28 * smoothstep(0.45, 1.05, length(p * vec2(0.85, 1.0)));
	// gentle filmic curve so highlights roll off instead of clipping
	col = col / (1.0 + col * 0.18);
	COLOR = vec4(col * 1.12, 1.0);
}
