shader_type canvas_item;
render_mode unshaded;
// Surface weather (v0.84, src/planets/weather.gd): a full-screen veil of
// blown sand, snow or ash over a planet site. Clear round you, thickening
// to a wall past how far you can see; streaks blow along the wind, and ash
// fall carries the odd ember. Smooth noise only, no pixel steps.

uniform float strength = 0.0;            // 0 calm .. 1 full storm
uniform vec2 centre = vec2(800.0, 450.0); // screen px of the player
uniform float clear_r = 400.0;           // screen px you can see clearly
uniform vec3 col : source_color = vec3(0.86, 0.68, 0.42);
uniform vec3 streak : source_color = vec3(1.0, 0.86, 0.6);
uniform vec2 wind = vec2(1.0, 0.2);
uniform float speed = 400.0;             // px a second the streaks blow
uniform float streak_len = 1.0;          // 1 long sand streaks .. 0.25 flakes
uniform float ember = 0.0;
uniform float t = 0.0;
uniform vec2 size = vec2(1600.0, 900.0);    // the veil's size in px

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), u.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), u.x), u.y);
}

// one layer of particles: cells along the wind, a short dash in some
float layer(vec2 px, float cell, float len, float tm) {
	vec2 w = normalize(wind);
	vec2 n = vec2(-w.y, w.x);
	vec2 q = vec2(dot(px, w), dot(px, n)) - vec2(tm * speed, 0.0);
	vec2 c = vec2(cell * (1.0 + 5.0 * len), cell);
	vec2 id = floor(q / c);
	vec2 f = fract(q / c) - 0.5;
	float r = h21(id);
	if (r > 0.45) return 0.0;
	f.y += (h21(id + 3.1) - 0.5) * 0.6;
	float dx = smoothstep(0.5, 0.0, abs(f.x) / max(0.08, len * 0.9 + 0.1));
	float dy = smoothstep(0.08, 0.0, abs(f.y));
	return dx * dy * (0.4 + r);
}

void fragment() {
	vec2 px = UV * size;
	float d = length(px - centre);
	// the wall: clear round you, thick past what you can see
	float far = smoothstep(clear_r * 0.45, clear_r * 1.2, d);
	vec2 drift = wind * t * speed * 0.05;
	float billow = vn((px + drift) / 260.0) * 0.6 + vn((px - drift * 0.7) / 90.0) * 0.4;
	float a = strength * (0.16 + 0.8 * far) * (0.75 + 0.5 * billow);
	vec3 c = col * (0.85 + 0.3 * billow);
	// streaks
	float s = layer(px, 26.0, streak_len, t) + layer(px + 913.0, 17.0, streak_len, t * 1.3) * 0.7;
	s *= strength;
	c = mix(c, streak, clamp(s, 0.0, 1.0));
	a = max(a, s * 0.55);
	// ash: slow embers glowing through
	if (ember > 0.5) {
		float e = layer(px + 377.0, 60.0, 0.05, t * 0.4);
		c = mix(c, vec3(1.0, 0.45, 0.15), clamp(e * 2.0, 0.0, 1.0) * strength);
		a = max(a, e * strength * 0.9);
	}
	COLOR = vec4(c, clamp(a, 0.0, 0.94));
}
