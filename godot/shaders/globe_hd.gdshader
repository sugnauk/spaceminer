shader_type canvas_item;
render_mode unshaded;
// Planet landings (v0.29): the site map's globes (Map > Landing). A smooth,
// lit sphere at full resolution: continents and seas or a cratered lunar
// face from 3D noise on the sphere, a soft terminator, drifting clouds and a
// glowing atmosphere rim. No pixel quantisation.

#include "res://shaders/landing_common.gdshaderinc"

uniform int biome = 0;               // 0 = temperate (Terra), 1 = lunar (Selka)
uniform float seed = 2.0;
uniform float atmo = 1.0;
uniform float body = 0.86;           // sphere radius as a fraction of the rect half-size
uniform float time = 0.0;
uniform vec3 sun = vec3(-0.62, -0.38, 0.68);   // toward the sun (x right, y down, z to the viewer)

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 / body;
	float r = length(p);
	float aa = fwidth(r) * 1.5;
	vec3 L = normalize(sun);
	vec4 outc = vec4(0.0);
	if (r < 1.0 + aa) {
		vec3 n = vec3(p, sqrt(max(1.0 - r * r, 0.0)));
		// a fixed tilt, slow spin for the clouds only (sites stay put)
		vec3 q = n;
		vec3 col;
		float lit = smoothstep(-0.12, 0.35, dot(n, L));
		if (biome == 1) {
			float mare = lh_fbm3(q * 1.6 + seed, 5);
			float hi = lh_fbm3(q * 7.0 + seed * 2.0, 5);
			// craters on the sphere: sample a 2D crater field on a cube-ish projection
			vec2 cp = q.xy / (1.2 + q.z) * 9.0 + seed;
			vec2 cr = lh_craters(cp, fwidth(cp.x));
			vec2 cr2 = lh_craters(cp * 3.1 + 4.0, fwidth(cp.x) * 3.1);
			float h = cr.x * 1.2 + cr2.x * 0.5 + (hi - 0.5) * 0.3;
			vec2 gd = vec2(dFdx(h), dFdy(h)) / max(fwidth(p.x), 1e-4);
			vec3 nn = normalize(n + vec3(-gd * 0.02, 0.0));
			col = lh_lunar(mare, smoothstep(0.7, 0.9, hi) * 0.3);
			float d = max(dot(nn, L), 0.0);
			col *= 0.04 + 1.25 * d;
		} else {
			float h = lh_fbm3(q * 1.8 + seed + lh_fbm3(q * 2.2 - seed, 3) * 0.9, 7);
			float moist = lh_fbm3(q * 4.0 + 3.0, 4);
			col = lh_temperate(h, moist, 0.0, q.y);
			if (h < 0.5) {
				vec3 R = reflect(vec3(0.0, 0.0, -1.0), n);
				col += vec3(1.0, 0.9, 0.7) * pow(max(dot(R, L), 0.0), 60.0) * 0.8;
			}
			// clouds drift slowly round the globe
			float ca = time * 0.01;
			vec3 cq = vec3(q.x * cos(ca) - q.z * sin(ca), q.y, q.x * sin(ca) + q.z * cos(ca));
			float cl = smoothstep(0.52, 0.7, lh_fbm3(cq * 3.0 + vec3(0.0, 0.0, 7.0), 6));
			float d = max(dot(n, L), 0.0);
			col *= 0.06 + 1.15 * d;
			col = mix(col, vec3(1.0) * (0.08 + 1.05 * d), cl * 0.85);
			// night side city lights along the coasts
			float night = 1.0 - lit;
			float city = step(0.5, h) * smoothstep(0.62, 0.7, lh_fbm3(q * 30.0, 3)) * smoothstep(0.56, 0.5, h);
			col += vec3(1.0, 0.75, 0.4) * city * night * 0.6;
		}
		// atmosphere: fresnel glow on the lit limb
		float fres = pow(1.0 - n.z, 3.0);
		col += vec3(0.35, 0.6, 1.0) * fres * atmo * (0.25 + lit) * 0.9;
		float a = smoothstep(1.0 + aa, 1.0 - aa, r);
		outc = vec4(col, a);
	}
	// halo beyond the limb
	if (atmo > 0.5 && r >= 1.0 - aa) {
		float halo = exp(-(r - 1.0) * 22.0) * smoothstep(-0.3, 0.6, dot(normalize(vec3(p, 0.0)), L));
		vec3 hc = vec3(0.35, 0.6, 1.0) * halo * 0.9;
		outc = vec4(mix(hc, outc.rgb, outc.a), max(outc.a, halo * 0.9));
	}
	COLOR = outc;
}
