shader_type canvas_item;
render_mode unshaded;
// The small picture of the nebula (nebula.gdshader) over the whole sky.

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * 0.5;
	// four taps between texels: no squares show, however far it is stretched
	vec3 c = texture(TEXTURE, UV + vec2(px.x, px.y)).rgb + texture(TEXTURE, UV + vec2(-px.x, px.y)).rgb
		+ texture(TEXTURE, UV + vec2(px.x, -px.y)).rgb + texture(TEXTURE, UV - vec2(px.x, px.y)).rgb;
	float n = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 61.0, vec2(127.1, 311.7))) * 43758.5453);
	COLOR = vec4(c * 0.125 + (n - 0.5) / 255.0, 1.0);          // no bands in the dark
}
