shader_type canvas_item;
render_mode unshaded;
// Petals on the wind over a field of flowers (planets/meadow.gd). They follow the view round, so a
// hundred of them do for any field. INSTANCE_CUSTOM: where it starts (0..1, 0..1), how high, its own seed.
uniform float t = 0.0;
uniform vec2 view = vec2(0.0);      // the view's corner, and how much ground goes round again
uniform vec2 room = vec2(900.0, 700.0);
uniform vec2 wind = vec2(0.93, 0.36);
uniform float view_tan = 0.9;
varying flat vec4 col;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float a = t * (0.7 + 0.6 * c.w) + c.w * 40.0;
	vec2 p = c.xy * room + wind * a * 34.0 + vec2(-wind.y, wind.x) * 14.0 * sin(a * 0.9 + c.w * 20.0);
	p = view + mod(p - view, room);
	float z = 14.0 + 60.0 * c.z + 9.0 * sin(a * 1.7);
	float turn = a * 2.6 + c.w * 9.0;
	vec2 v = VERTEX * vec2(3.0, 1.1 + 1.5 * abs(sin(turn * 0.8)));      // it tumbles
	v = vec2(v.x * cos(turn) - v.y * sin(turn), v.x * sin(turn) + v.y * cos(turn));
	VERTEX = p + v - vec2(0.0, z * view_tan);
	col = COLOR * (0.8 + 0.3 * sin(turn));
}
void fragment() {
	COLOR = vec4(col.rgb, 1.0);
}
