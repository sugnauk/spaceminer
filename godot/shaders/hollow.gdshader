shader_type canvas_item;
// The inside of the Moon worm's moon (galaxy/deep/hollow.gd). The rock is a
// picture made once (art/voxel/pipeline/moon_hollow.py) with the light that
// never moves already on it; `geo` says which way every texel faces and how
// high it is, so whatever moves in here still lights the rock it passes. The
// leviathan's places use it too (galaxy/deep/sea.gd): bones that stand in a sea
// of cloud, and its throat.
uniform sampler2D geo : filter_nearest, repeat_disable;
uniform vec4 rect;                          // the picture, this node's units
uniform float tall = 371.0;                 // the picture's highest rock ...
uniform float z0 = 150.0;                   // ... and the height the ships fly at in it
uniform float view_tan = 0.78;
uniform vec4 lamp[24];                      // x, y, height over the ships, reach
uniform vec4 lamp_col[24];
uniform int lamps = 0;
uniform float t = 0.0;
uniform float dim = 1.0;                    // the light that never moves
uniform bool lid = false;                   // only the rock at the ships' height and over it
uniform float sea = -9999.0;                // what is lower than this is lost in cloud
uniform vec3 tone = vec3(0.62, 0.64, 0.74); // how it takes a lamp's light
uniform vec3 mist = vec3(0.035, 0.085, 0.17);
varying vec2 at;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { at = VERTEX; }

void fragment() {
	vec4 px = texture(TEXTURE, UV);
	if (px.a < (lid ? 0.75 : 0.25)) discard;
	vec4 q = texture(geo, UV);
	vec3 n = vec3((q.rg * 255.0 - 128.0) / 127.0, 0.0);
	n.z = sqrt(max(0.02, 1.0 - dot(n.xy, n.xy)));
	float h = q.b * tall - z0;
	vec3 w = vec3(at.x, at.y + h * view_tan, h);
	float cold = clamp((px.b - px.r * 1.25) * 2.2, 0.0, 1.0);          // crystal and its light
	float beat = 0.86 + 0.14 * sin(t * 1.3 + w.x * 0.008 + w.y * 0.011) + 0.10 * (noise(w.xy * 0.01 + t * 0.2) - 0.5);
	vec3 col = px.rgb * dim * mix(1.0, beat, cold);
	vec3 skin = mix(tone, vec3(0.45, 0.75, 1.0), cold * smoothstep(0.35, 0.7, px.b)) * (q.a * 0.85 + 0.06);
	vec3 add = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		if (i >= lamps) break;
		vec3 d = lamp[i].xyz - w;
		float r = length(d);
		float k = clamp(1.0 - r / lamp[i].w, 0.0, 1.0);
		if (k <= 0.0) continue;
		float f = max(0.0, dot(n, d / max(r, 1.0))) * 0.82 + 0.18;
		add += lamp_col[i].rgb * lamp_col[i].a * k * k * f;
	}
	col += skin * add * 1.9;
	// mist lying in the bottom, lit by whatever goes through it
	float low = smoothstep(-40.0, -135.0, h);
	float m = noise(w.xy * 0.006 + vec2(t * 0.035, -t * 0.02)) * 0.6 + noise(w.xy * 0.017 - vec2(t * 0.05, t * 0.015)) * 0.4;
	m = low * smoothstep(0.42, 0.85, m);
	col += m * (mist * dim + add * 0.11);
	float a = 1.0;
	if (sea > -9000.0) a = smoothstep(-26.0, 20.0, h - sea + (noise(w.xy * 0.021 + vec2(t * 0.11, t * 0.03)) - 0.5) * 64.0);
	COLOR = vec4(col / (1.0 + max(vec3(0.0), col - 0.75) * 0.6), a);
}
