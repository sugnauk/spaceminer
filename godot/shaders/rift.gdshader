shader_type canvas_item;
// A crack that runs over the moon (galaxy/deep/wound.gd draws it as a ribbon):
// UV.x -1..1 across it, UV.y world units along it. COLOR: r how far it gapes,
// g how hot, b how much of it is left (it closes over as it cools).
uniform sampler2D puff : filter_linear, repeat_enable;
uniform float t = 0.0;
varying vec2 at;
varying vec4 how;

float heap(vec2 p) { return clamp((textureLod(puff, p, 0.0).r - 0.24) * 1.9, 0.0, 1.0); }

void vertex() { at = VERTEX; how = COLOR; }

void fragment() {
	vec2 c = floor(at / 1.6) * 1.6;
	float jag = heap(c / 240.0) - 0.45 + 0.7 * (heap(c.yx / 85.0) - 0.45);
	float x = abs(UV.x + jag * 0.34) + 0.16 * (heap(c / 60.0) - 0.4);
	float wide = 0.44 * how.r;
	float k = wide - x;                       // over 0: in it
	float a = heap(c / 420.0 + vec2(t * 0.02, 0.0));
	float b = heap(c.yx / 160.0 - vec2(t * 0.03, a * 0.1));
	vec3 hot = mix(vec3(1.0, 0.34, 0.05), vec3(1.0, 0.80, 0.38), smoothstep(0.0, 0.20, k) * (1.0 - 0.6 * b));
	hot = mix(hot, vec3(1.0, 0.96, 0.78), smoothstep(0.30, 0.05, b) * 0.7);
	hot = mix(vec3(0.05, 0.035, 0.04), hot, smoothstep(0.0, 0.7, how.g + 0.25 * (0.5 - b) * step(0.02, how.g)));
	float inside = smoothstep(0.0, 0.03, k);
	float lip = smoothstep(-0.10, -0.02, k) * (1.0 - inside);
	float glow = how.g * pow(clamp(1.0 + k * 1.7, 0.0, 1.0), 3.0) * 0.55 * (1.0 - smoothstep(0.75, 1.0, abs(UV.x)));
	vec3 col = mix(vec3(1.0, 0.40, 0.10), vec3(0.03, 0.022, 0.028), lip);
	col = mix(col, hot, inside);
	COLOR = vec4(col, max(max(inside, lip * 0.9), glow) * how.b);
}
