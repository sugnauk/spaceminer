shader_type canvas_item;
render_mode unshaded;
// A field of flowers in the wind (planets/meadow.gd): one picture of a plant for each instance, bent
// here, so the wind costs the processor nothing. INSTANCE_CUSTOM: which picture, when the wind
// reaches it, how easily it bends, the slower wind. COLOR: its foot, in 64s and what is left. The gusts cross the field in
// long waves; feet push the flowers aside, and lamps (an antler, a shot) shine on them.
#include "res://shaders/pressed.gdshaderinc"
const int CELLS = 96;
const int FEET = 40;
const int LAMPS = 12;
uniform sampler2D sheet : filter_nearest;
uniform vec4 cells[CELLS];          // place in the sheet, 0..1
uniform float t = 0.0;
uniform float sway = 1.0;
uniform bool front = false;         // only what stands before somebody's legs, drawn over them
uniform int feet_n = 0;
uniform vec4 feet[FEET];            // where, how wide, how fresh (over 1: standing there now; over 2: something big)
uniform int lamp_n = 0;
uniform vec4 lamps[LAMPS];          // where on the ground, radius, strength (under 0: a shade)
uniform vec4 lamp_cols[LAMPS];
uniform vec3 tone = vec3(1.0);
uniform vec2 boxes[CELLS];          // how high the picture is, and how much of that is over its foot
varying flat vec4 src;
varying vec3 glow;
varying flat float lying;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	src = cells[int(c.x + 0.5)];
	vec2 foot = COLOR.xz * 64.0 + COLOR.yw;
	vec2 box = boxes[int(c.x + 0.5)];
	vec2 unit = VERTEX + 0.5;                         // a mesh's up is the screen's down
	UV = unit;
	float gust = 0.5 + 0.5 * sin(c.y - t * 1.15);
	gust *= 0.72 + 0.28 * sin(c.w - t * 0.43);
	float give = min(1.0, c.z * 5.0);                 // crystal doesn't bend at all
	float lean = (gust * 0.62 - 0.10 + 0.035 * sin(t * 2.7 + c.y * 9.0)) * c.z * sway;
	float down = 1.0 - 0.10 * gust * c.z * sway;
	bool shown = !front;
	for (int i = 0; i < feet_n; i++) {
		vec2 d = foot - feet[i].xy;
		float r = feet[i].z;
		if (feet[i].w > 1.0 && d.y > 1.0 && d.y < (feet[i].w > 2.5 ? 10.0 : 44.0) && abs(d.x) < (feet[i].w > 2.5 ? 15.0 : r + 16.0)) shown = true;
		float k = clamp(1.4 * (1.0 - length(d * vec2(1.0, 1.25)) / r), 0.0, 1.0) * min(feet[i].w, 1.0) * give;
		if (k > 0.0) {
			lean += k * 0.95 * (abs(d.x) > 1.5 ? sign(d.x) : 0.4);
			down *= 1.0 - 0.42 * k;
		}
	}
	vec3 laid = pressed_at(foot, c.y) * give;
	lying = laid.z;
	lean = lean * (1.0 - 0.8 * laid.z) + laid.x * 0.85;
	down *= 1.0 - 0.62 * laid.z;
	float h = box.y - unit.y * box.x;    // over its foot
	vec2 off = vec2(h * lean, h * (1.0 - down) + abs(h) * lean * 0.10 + h * laid.y * 0.55);
	VERTEX += off / vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy));
	glow = vec3(0.0);
	for (int i = 0; i < lamp_n; i++) {
		float k = max(0.0, 1.0 - length((foot - lamps[i].xy) * vec2(1.0, 1.15)) / lamps[i].z);
		glow += lamp_cols[i].rgb * lamps[i].w * k * k;
	}
	if (!shown) VERTEX = vec2(-1e6);
}
void fragment() {
	vec4 p = texture(sheet, src.xy + UV * src.zw);
	if (p.a < 0.5) discard;
	COLOR = vec4(p.rgb * (1.0 - 0.27 * lying) * max(tone + glow * 1.5, vec3(0.12)) + max(glow, vec3(0.0)) * 0.05, 1.0);
}
