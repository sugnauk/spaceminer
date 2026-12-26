shader_type canvas_item;
// Tracks in the ground (planets/tracks.gd): one quad a print, on the ground's own
// 0.75 grid. A print is a hollow: its floor is in shade, darkest under the edge
// toward the sun, and loose ground (sand, snow, ash) has a lit rim on the far side.
// INSTANCE_CUSTOM: when it was made, heading, which shape, how big.
// COLOR: how dark, how bright its rim, seconds it lasts, height of the ground.

uniform sampler2D shapes : filter_nearest, repeat_disable;    // tracks.gd SHAPES, side by side
uniform float shape_n = 8.0;
uniform float now = 0.0;
uniform float view_tan = 0.8;
uniform vec3 flat_col : source_color = vec3(0.1);            // tracks.gd FLOOR
uniform vec3 tone = vec3(1.0);               // the hour (daylight.gd)

varying vec2 at;
varying flat vec4 mark;
varying flat vec4 ground;

void vertex() {
	mark = INSTANCE_CUSTOM;
	ground = COLOR;
	float size = 13.5 * mark.w + 1.5;            // as tracks.gd _put(): the shape turned any way, and its rim
	at = VERTEX * size;
	VERTEX.y -= ground.w * view_tan / size;
}

float pressed(vec2 p) {
	p = floor(p / 0.75) * 0.75 + 0.375;
	float c = cos(mark.y), s = sin(mark.y);
	vec2 q = vec2(c * p.x + s * p.y, c * p.y - s * p.x) / (0.75 * mark.w) + 6.0;
	if (q.x < 0.0 || q.y < 0.0 || q.x >= 12.0 || q.y >= 12.0) return 0.0;
	return step(0.5, texture(shapes, vec2((mark.z * 12.0 + floor(q.x) + 0.5) / (shape_n * 12.0), (floor(q.y) + 0.5) / 12.0)).r);
}

void fragment() {
	float old = (now - mark.x) / max(ground.z, 0.01);
	float k = 1.0 - smoothstep(0.55, 1.0, old);
	float in_ = pressed(at);
	float sunward = pressed(at + vec2(-0.75, -0.75));
	COLOR = vec4(0.0);
	if (in_ > 0.5) {
		COLOR = vec4(flat_col * tone * (sunward > 0.5 ? 1.0 : 0.5), min(ground.x * k * (sunward > 0.5 ? 1.0 : 1.3), 0.95));
	} else if (sunward > 0.5) {
		COLOR = vec4(vec3(1.0, 0.98, 0.93) * tone, ground.y * k);
	}
}
