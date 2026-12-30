shader_type canvas_item;
render_mode unshaded;
// The ground of a planet giant's own place (planets/giants/den_floor.gd): a picture that was built and lit
// beforehand, and what moves on it. `plate_map`: g water (or clear ice), b lightning glass.
#include "res://shaders/pressed.gdshaderinc"
uniform sampler2D plate : filter_linear, repeat_disable;
uniform sampler2D plate_map : filter_linear, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;      // a texel a tile: is it here at all
uniform vec2 size = vec2(3072.0, 1152.0);
uniform vec2 origin = vec2(0.0);
uniform int kind = 0;               // 0 dunes, 1 the lake's shore, 2 slate, 3 star pools
uniform float t = 0.0;
uniform float still = 0.0;
uniform float view_tan = 0.9;
uniform float flash = 0.0;
uniform vec3 tone = vec3(1.0);
uniform int rings_n = 0;
uniform vec4 rings[14];             // where, how old 0..1, how hard
uniform int lamp_n = 0;
uniform vec4 lamps[8];              // where on the ground, radius, strength
uniform vec4 lamp_cols[8];
varying vec2 w;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = UV * size; }

void fragment() {
	vec2 p = floor(w / 1.5) * 1.5 + 0.75;
	float here = texture(mask, w / size).r + (noise(p / 11.0) - 0.5) * 0.5 + (noise(p / 3.0) - 0.5) * 0.2;
	here = min(here, (size.y - 8.0 - p.y) / 90.0 + (noise(p / 40.0) - 0.5) * 0.9 + (noise(p / 9.0) - 0.5) * 0.3);      // it ends in a ragged line
	if (here < 0.5) discard;
	vec2 uv = w / size;
	vec3 col = texture(plate, uv).rgb;
	vec4 m = texture(plate_map, uv);
	vec2 at = w + origin;                                     // on the ground
	if (kind == 0) {
		vec3 laid = pressed_at(at, noise(p / 6.0) * 6.0);
		if (laid.z > 0.02) {                                  // the ripples wiped off: loose sand, darker where it is deep
			vec3 s = vec3(0.0);
			for (int i = 0; i < 6; i++) {
				float a = float(i) * 1.047 + 0.4;
				s += texture(plate, uv + vec2(cos(a), sin(a)) * (4.5 + 3.0 * float(i & 1)) / size).rgb;
			}
			float grain = (hash(p) - 0.5) * 0.10;
			col = mix(col, s / 6.0 * (0.90 + grain), smoothstep(0.02, 0.45, laid.z));
		}
	} else if (kind >= 2 && m.g > 0.5) {
		vec2 push = vec2(0.0);
		float crest = 0.0;
		for (int i = 0; i < rings_n; i++) {
			vec2 d = at - rings[i].xy;
			float r = length(d * vec2(1.0, 1.12)), old = rings[i].z;
			float x = r - (4.0 + 62.0 * old * sqrt(rings[i].w));
			float k = min(rings[i].w, 1.3) * (1.0 - old) * exp(-x * x / 26.0);
			push += d / max(r, 1.0) * sin(x * 0.8) * k * 5.0;
			crest += k * smoothstep(0.2, 1.0, cos(x * 0.8));
		}
		vec2 q = p + push;
		vec2 wave = vec2(noise(p / 14.0 + t * 0.35), noise(p / 14.0 + 40.0 - t * 0.3)) - 0.5;
		vec3 there = texture(plate, (q + wave * 3.0 * (1.0 - still)) / size).rgb;
		float in_it = step(0.5, texture(plate_map, (q + wave * 3.0) / size).g);
		col = mix(col, there, in_it);
		if (kind == 2) {                                      // rain on it
			for (int k = 0; k < 2; k++) {
				float cell = 24.0 + 9.0 * float(k);
				vec2 c = floor(p / cell);
				float when = t * (0.9 + 0.3 * float(k)) + hash(c + 7.0 * float(k)) * 9.0;
				vec2 o = (vec2(hash(c + floor(when) * 3.1), hash(c.yx + floor(when) * 5.7)) - 0.5) * cell * 0.55;
				float r = length(p - (c + 0.5) * cell - o), old = fract(when);
				col += vec3(0.34, 0.46, 0.54) * step(abs(r - old * 7.5), 0.8) * (1.0 - old) * (1.0 - still) * 0.85;
			}
			col += vec3(0.42, 0.56, 0.64) * clamp(crest, 0.0, 1.0) * 0.6;
		} else {                                              // the sky lies in it, and it isn't the one above you
			vec2 s = q + wave * 2.0;
			vec2 c = floor(s / 15.0);
			float n = hash(c);
			if (n > 0.42) {
				vec2 o = abs(s - (c + 0.2 + 0.6 * vec2(hash(c + 3.0), hash(c + 9.0))) * 15.0);
				float big = step(0.93, n);
				float lit = step(max(o.x, o.y), 0.76) + big * step(min(o.x, o.y), 0.76) * step(max(o.x, o.y), 3.2) * 0.55;
				col += mix(vec3(0.55, 0.72, 1.0), vec3(1.0, 0.93, 0.85), hash(c + 21.0)) * lit * (0.55 + 0.45 * sin(t * (0.6 + n) + n * 40.0) * (1.0 - still)) * (0.45 + 0.75 * big);
			}
			col += vec3(0.42, 0.50, 0.95) * clamp(crest, 0.0, 1.0) * 0.55;
		}
	}
	vec3 glow = vec3(0.0);
	for (int i = 0; i < lamp_n; i++) {
		float k = max(0.0, 1.0 - length((at - lamps[i].xy) * vec2(1.0, 1.15)) / lamps[i].z);
		glow += lamp_cols[i].rgb * lamps[i].w * k * k;
	}
	vec3 lit = col * max(tone + glow * 1.4, vec3(0.05)) + max(glow, vec3(0.0)) * 0.03;
	if (kind == 2) {                                          // lightning glass: never quite out
		float beat = 0.35 + 0.25 * noise(vec2(t * 2.3, floor(p.x / 220.0) * 7.0)) + flash * (0.6 + 0.6 * noise(vec2(t * 31.0, p.x / 60.0)));
		float is_glass = m.b * smoothstep(0.35, 0.75, min(col.g, col.b) - col.r * 0.6);
		lit += col * is_glass * beat * 1.1 + vec3(0.10, 0.34, 0.42) * m.b * beat * 0.30;
	}
	COLOR = vec4(lit, 1.0);
}
