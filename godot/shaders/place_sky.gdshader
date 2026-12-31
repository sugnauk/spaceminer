shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// Behind everything in art/place_view.gd: the picture of space and the planet.
uniform sampler2D sky : filter_linear, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

void fragment() {
	ALBEDO = textureLod(sky, SCREEN_UV, 0.0).rgb;
	DEPTH = 1e-6;                // as far off as there is (depth runs backwards)
}
