shader_type canvas_item;
render_mode unshaded;
// Hot air over a fire, a forge or an engine (src/art/air.gd): what is behind
// it swims. UV -1..1 across the quad; COLOR.a = how hard.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float clock = 0.0;
varying vec4 ink;

void vertex() {
	ink = COLOR;
}

void fragment() {
	vec2 q = UV;
	float y = 0.5 - q.y * 0.5;
	float on = smoothstep(1.0, 0.3, abs(q.x)) * smoothstep(0.0, 0.15, y) * (1.0 - y);
	vec2 d = vec2(sin(y * 26.0 - clock * 7.0 + q.x * 4.0) + 0.6 * sin(y * 47.0 - clock * 11.0), 0.5 * sin(q.x * 9.0 + clock * 5.0));
	vec2 off = d * on * ink.a * 0.0022;
	COLOR = vec4(textureLod(screen, SCREEN_UV + off, 0.0).rgb, smoothstep(0.0, 0.2, on));
}
