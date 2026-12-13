shader_type canvas_item;
render_mode unshaded;
// Planet landings (v0.29): the ground of a landing site during the final
// approach and lift-off, under the voxel buildings and your ship (same sun
// as the voxel shader). World space, full resolution: band-limited fbm
// terrain lit from its own slopes, concrete aprons with slab seams, landing
// pads with painted rings and lamps, distance haze toward the horizon.
// Drawn by a ColorRect in the scaled world of src/planets/descent.gd.

#include "res://shaders/landing_common.gdshaderinc"

uniform vec2 origin = vec2(0.0);       // world position of the rect's top-left
uniform int biome = 0;                 // 0 = Terra grassland, 1 = Selka regolith
uniform float seed = 1.0;
uniform vec3 sun_dir = vec3(-0.25, -0.45, 0.86);   // toward the sun (+y down), as voxel.gdshader
uniform vec4 pads[8];                  // x, y, radius, style (1 = concrete pad, 2 = marked ground)
uniform int pad_count = 0;
uniform int pad_hi = -1;               // the pad the tower gave you
uniform vec4 apron = vec4(0.0);        // concrete apron x0, y0, x1, y1 (0 size = none)
uniform float time = 0.0;
uniform float haze = 0.25;             // haze toward the top of the screen (atmosphere)
uniform float dust = 0.0;              // touchdown dust darkening round the pad
uniform vec2 dust_at = vec2(0.0);
uniform vec4 spot = vec4(0.0);         // ship's landing lights: x, y, radius, intensity
uniform vec4 engine = vec4(0.0);       // engine wash glow: x, y, radius, intensity

varying vec2 wpos;

void vertex() {
	wpos = VERTEX + origin;
}

float ground_h(vec2 q, float px) {
	if (biome == 1) {
		float h = lh_fbm(q / 900.0 + seed, px / 900.0, 6) * 2.0;
		vec2 c1 = lh_craters(q / 260.0 + seed * 3.0, px / 260.0);
		vec2 c2 = lh_craters(q / 60.0 + seed * 5.0, px / 60.0);
		vec2 c3 = lh_craters(q / 14.0 + seed * 7.0, px / 14.0);
		return h + c1.x * 3.0 + c2.x * 0.9 + c3.x * 0.22 + lh_fbm(q / 6.0, px / 6.0, 4) * 0.08;
	}
	float h = lh_fbm(q / 700.0 + seed, px / 700.0, 6) * 2.0;
	h += lh_fbm(q / 40.0 + 3.0, px / 40.0, 5) * 0.2;
	h += lh_fbm(q / 5.0 + 9.0, px / 5.0, 3) * 0.05;
	return h;
}

// signed distance to the apron rectangle (negative inside)
float apron_d(vec2 q) {
	if (apron.z <= apron.x) return 1e5;
	vec2 c = (apron.xy + apron.zw) * 0.5;
	vec2 hs = (apron.zw - apron.xy) * 0.5;
	vec2 d = abs(q - c) - hs + 18.0;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - 18.0;
}

void fragment() {
	vec2 q = wpos;
	float px = max(length(dFdx(wpos)), length(dFdy(wpos)));
	float e = max(px, 0.6);
	float h = ground_h(q, px);
	vec2 g = vec2(ground_h(q + vec2(e, 0.0), px) - h, ground_h(q + vec2(0.0, e), px) - h) / e;
	vec3 n = normalize(vec3(-g * (biome == 1 ? 9.0 : 6.0), 1.0));
	vec3 L = normalize(sun_dir);
	vec3 alb;
	if (biome == 1) {
		float mare = lh_fbm(q / 1400.0 + seed * 2.0, px / 1400.0, 4);
		float fine = lh_fbm(q / 3.0, px / 3.0, 4);
		alb = lh_lunar(mare, 0.0) * (0.86 + 0.28 * fine);
		// pebbles
		vec2 pc = floor(q / 9.0);
		vec2 pr = lh_hash22(pc);
		float pd = length(fract(q / 9.0) - pr);
		float peb = smoothstep(0.16, 0.08, pd) * step(0.72, lh_hash2(pc + 2.0)) * smoothstep(3.0, 1.0, px);
		alb = mix(alb, alb * 1.35, peb);
		n = normalize(n + vec3((fract(q / 9.0) - pr) * peb * 3.0, 0.0));
	} else {
		float pat = lh_fbm(q / 220.0 + seed, px / 220.0, 5);
		float tuft = lh_fbm(q / 2.2 + 4.0, px / 2.2, 4);
		vec3 g1 = vec3(0.30, 0.47, 0.20);
		vec3 g2 = vec3(0.45, 0.58, 0.25);
		vec3 g3 = vec3(0.22, 0.38, 0.17);
		alb = mix(g1, g2, smoothstep(0.35, 0.65, pat));
		alb = mix(alb, g3, smoothstep(0.55, 0.75, lh_fbm(q / 60.0 + 7.0, px / 60.0, 4)));
		alb *= 0.82 + 0.36 * tuft;
		// dry earth patches and stones
		float dirt = smoothstep(0.66, 0.74, lh_fbm(q / 90.0 + 13.0, px / 90.0, 5));
		alb = mix(alb, vec3(0.45, 0.38, 0.27) * (0.85 + 0.3 * tuft), dirt * 0.8);
		vec2 pc = floor(q / 11.0);
		vec2 pr = lh_hash22(pc);
		float peb = smoothstep(0.14, 0.07, length(fract(q / 11.0) - pr)) * step(0.84, lh_hash2(pc + 5.0)) * smoothstep(3.0, 1.0, px);
		alb = mix(alb, vec3(0.55, 0.53, 0.5), peb);
	}
	// concrete apron
	float ad = apron_d(q);
	float in_apron = smoothstep(px, -px, ad);
	if (in_apron > 0.0) {
		vec2 slab = q / 48.0;
		vec2 sf = abs(fract(slab) - 0.5);
		float seam = smoothstep(0.5 - 0.6 * px / 48.0 - 0.012, 0.5 - 0.006, max(sf.x, sf.y));
		float stain = lh_fbm(q / 30.0 + 21.0, px / 30.0, 5);
		vec3 cc = biome == 1 ? vec3(0.50, 0.50, 0.51) : vec3(0.56, 0.57, 0.58);
		cc *= 0.88 + 0.12 * lh_hash2(floor(slab)) + (stain - 0.5) * 0.2;
		cc *= 1.0 - seam * 0.35;
		// painted taxi line along the apron's long axis
		float midy = (apron.y + apron.w) * 0.5;
		float line = smoothstep(1.8 + px, 1.8 - px, abs(q.y - midy)) * step(0.5, fract(q.x / 40.0));
		cc = mix(cc, vec3(0.85, 0.66, 0.15), line * 0.85);
		alb = mix(alb, cc, in_apron);
		n = normalize(mix(n, vec3(0.0, 0.0, 1.0), in_apron * 0.85));
	}
	float glow = 0.0;
	vec3 glow_col = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= pad_count) break;
		vec4 pd = pads[i];
		float r = pd.z;
		float d = length(q - pd.xy);
		if (d > r * 1.25) continue;
		float rr = d / r;
		float inside = smoothstep(1.0 + px / r, 1.0 - px / r, rr);
		bool hi = i == pad_hi;
		if (pd.w < 1.5) {
			// concrete pad: darker slab, yellow ring with hazard dashes, white inner ring
			vec3 pc = vec3(0.36, 0.37, 0.39) * (0.9 + 0.1 * lh_fbm(q / 12.0 + float(i), px / 12.0, 4));
			float ang = atan(q.y - pd.y, q.x - pd.x);
			float ring = smoothstep(0.84 - px / r, 0.85, rr) * smoothstep(0.93 + px / r, 0.92, rr);
			float dash = step(0.5, fract(ang * 24.0 / 6.28318));
			pc = mix(pc, vec3(0.9, 0.68, 0.12), ring);
			pc = mix(pc, vec3(0.08, 0.08, 0.09), ring * dash * step(0.88, rr));
			float inner = smoothstep(0.56 - 1.5 * px / r, 0.56, rr) * smoothstep(0.6 + 1.5 * px / r, 0.6, rr);
			pc = mix(pc, vec3(0.86, 0.87, 0.85), inner * 0.9);
			// raised slab: lit northern lip, shaded southern lip
			float lip = smoothstep(0.95, 1.0, rr) * inside;
			float face = (q.y - pd.y) / max(d, 1e-3);
			pc *= 1.0 + lip * (-face) * 0.35;
			alb = mix(alb, pc, inside);
			n = normalize(mix(n, vec3(0.0, 0.0, 1.0), inside));
			// lamps round the rim
			float la = fract(ang * 16.0 / 6.28318) - 0.5;
			float lamp = smoothstep(0.06, 0.0, length(vec2(la * 6.28318 / 16.0 * r, d - r * 0.965)) / max(r, 1.0) * 6.0);
			float blink = hi ? 0.6 + 0.4 * sin(time * 6.0 - ang * 2.0) : 0.55;
			glow += lamp * blink;
			glow_col = hi ? vec3(0.3, 1.0, 0.55) : vec3(1.0, 0.75, 0.3);
		} else {
			// marked ground: flattened, a little darker, corner chevrons and lamps
			vec3 gc = alb * 0.82;
			float ang = atan(q.y - pd.y, q.x - pd.x);
			float ring = smoothstep(0.9 - px / r, 0.91, rr) * smoothstep(0.95 + px / r, 0.94, rr) * step(0.62, fract(ang * 8.0 / 6.28318 + 0.19));
			gc = mix(gc, vec3(0.86, 0.72, 0.3), ring * 0.8);
			alb = mix(alb, gc, inside);
			n = normalize(mix(n, vec3(0.0, 0.0, 1.0), inside * 0.7));
			float la = fract(ang * 8.0 / 6.28318) - 0.5;
			float lamp = smoothstep(0.06, 0.0, length(vec2(la * 6.28318 / 8.0 * r, d - r * 0.99)) / max(r, 1.0) * 6.0);
			glow += lamp * (hi ? 0.6 + 0.4 * sin(time * 6.0) : 0.5);
			glow_col = hi ? vec3(0.3, 1.0, 0.55) : vec3(1.0, 0.75, 0.3);
		}
		if (hi) {
			// the tower's highlight: a soft pulsing halo round your pad
			float halo = exp(-pow((rr - 1.06) / 0.05, 2.0)) * (0.55 + 0.45 * sin(time * 3.0));
			glow += halo * 0.7;
			glow_col = vec3(0.3, 1.0, 0.6);
		}
	}
	float diff = max(dot(n, L), 0.0);
	vec3 amb = biome == 1 ? vec3(0.10, 0.11, 0.14) : vec3(0.34, 0.42, 0.55);
	vec3 col = alb * (amb * (0.6 + 0.4 * n.z) + vec3(1.0, 0.96, 0.88) * (biome == 1 ? 1.45 : 1.2) * diff);
	// dust thrown up round the touchdown point
	if (dust > 0.0) {
		float dd = length(q - dust_at);
		col = mix(col, (biome == 1 ? vec3(0.55, 0.54, 0.52) : vec3(0.55, 0.48, 0.36)), dust * smoothstep(260.0, 60.0, dd) * 0.35);
	}
	if (spot.w > 0.0) {
		float sd = length(q - spot.xy) / max(spot.z, 1.0);
		col += alb * vec3(1.0, 0.95, 0.85) * spot.w * pow(clamp(1.0 - sd, 0.0, 1.0), 2.0);
	}
	if (engine.w > 0.0) {
		float ed = length(q - engine.xy) / max(engine.z, 1.0);
		col += alb * vec3(0.45, 0.7, 1.0) * engine.w * pow(clamp(1.0 - ed, 0.0, 1.0), 2.0);
	}
	col += glow_col * glow * 1.4;
	// depth haze toward the top of the screen (further from the camera)
	float far = 1.0 - SCREEN_UV.y;
	vec3 hz = biome == 1 ? vec3(0.02, 0.025, 0.035) : vec3(0.62, 0.74, 0.88);
	col = mix(col, hz, haze * smoothstep(0.35, 1.25, far));
	COLOR = vec4(col, 1.0);
}
