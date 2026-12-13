shader_type canvas_item;
// Deep-space backdrop: base colour, two nebula layers at different depths and
// a dark dust lane, in smooth gradients at full resolution. Each layer drifts with the camera at its own parallax rate.

uniform vec4 base : source_color = vec4(0.03, 0.04, 0.08, 1.0);
uniform vec4 c0 : source_color = vec4(0.2, 0.3, 0.5, 1.0);
uniform vec4 c1 : source_color = vec4(0.4, 0.2, 0.5, 1.0);
uniform vec4 c2 : source_color = vec4(0.7, 0.4, 0.5, 1.0);
uniform vec2 cam = vec2(0.0);
uniform vec2 vs = vec2(1920.0, 1080.0);
uniform float block = 4.0;
uniform float seed = 0.0;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * n2(p);
		p = p * 2.02 + vec2(5.3, 1.7);
		a *= 0.5;
	}
	return s / 0.96875;
}

float steps(float v, float n) {
	return clamp(v, 0.0, 1.0);   // smooth (the pixel-art version posterised here)
}

void fragment() {
	vec2 fc = FRAGCOORD.xy;
	vec2 p = fc / vs.y;
	// far layer: broad clouds
	vec2 p1 = p * 1.4 + cam * 0.000012 + vec2(seed * 0.13);
	vec2 warp = vec2(fbm(p1 * 1.3), fbm(p1 * 1.3 + 7.7)) - 0.5;
	float v1 = fbm(p1 + warp * 0.9);
	float a1 = steps(smoothstep(0.42, 0.8, v1), 5.0);
	vec3 n1c = mix(c0.rgb, c1.rgb, steps(fbm(p1 * 0.7 + 3.0), 3.0));
	// near layer: brighter filaments, moves faster
	vec2 p2 = p * 2.3 + cam * 0.00004 + vec2(4.1, seed * 0.07);
	float v2 = fbm(p2 + warp * 1.6);
	float fil = 1.0 - abs(v2 - 0.5) * 2.0;
	float a2 = steps(smoothstep(0.78, 0.97, fil) * smoothstep(0.35, 0.65, v1), 4.0);
	// dark dust lane
	float dust = steps(smoothstep(0.55, 0.75, fbm(p * 0.9 + cam * 0.00002 + 11.0)), 3.0);
	vec3 col = base.rgb;
	col = mix(col, n1c, a1 * 0.5);
	col = mix(col, c2.rgb, a2 * 0.42);
	col *= 1.0 - dust * 0.45;
	// faint glow toward the system's star (upper left)
	float sun = 1.0 - smoothstep(0.0, 1.3, length(fc / vs - vec2(0.05, 0.06)));
	col += c2.rgb * steps(sun, 6.0) * 0.07;
	// a whisper of noise so the smooth gradients never band
	col += (h2(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5) / 255.0;
	COLOR = vec4(col, 1.0);
}
