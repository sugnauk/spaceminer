shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// A lamp's glow in art/place_view.gd: a square that always faces you, a small
// block of light in the middle of it.

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s.x, INV_VIEW_MATRIX[1] * s.x, INV_VIEW_MATRIX[2] * s.x, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float k = pow(max(1.0 - d, 0.0), 3.0) * 0.55 + (max(abs(q.x), abs(q.y)) < 0.09 ? 1.0 : 0.0);
	ALBEDO = COLOR.rgb * COLOR.a * k;
	ALPHA = 1.0;
}
