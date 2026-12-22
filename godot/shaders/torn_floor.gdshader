shader_type canvas_item;
render_mode unshaded;
// A baked floor whose far end has fallen away (stations/site_finale.gd): what
// lies above the line cut_y (world units, down is +) is gone along a ragged
// edge, and the plating next to it glows where it tore.

uniform float cut_y = -100000.0;
uniform vec4 rect;                 // the floor's own world rect (x, y, w, h)
uniform sampler2D noise : repeat_enable, filter_nearest;
uniform float voxel = 1.5;

void fragment() {
	vec2 p = rect.xy + UV * rect.zw;
	p = floor(p / voxel) * voxel;                    // tears along the voxels
	float n = textureLod(noise, vec2(p.x / 190.0, 0.31), 0.0).r * 0.7 + textureLod(noise, p / 70.0, 0.0).r * 0.5;
	float d = p.y - (cut_y + (n - 0.6) * 62.0);      // how far inside what is left
	vec4 c = texture(TEXTURE, UV);
	if (d < 0.0) discard;
	float heat = 1.0 - smoothstep(0.0, 13.0, d);
	float flick = 0.85 + 0.15 * sin(TIME * 9.0 + p.x * 0.11);
	c.rgb *= mix(1.0, 0.35, smoothstep(34.0, 8.0, d));   // scorched
	c.rgb += c.a * mix(vec3(0.55, 0.10, 0.02), vec3(1.0, 0.62, 0.2), heat * heat) * heat * flick;
	COLOR = c;
}
