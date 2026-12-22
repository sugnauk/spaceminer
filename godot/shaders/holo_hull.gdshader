shader_type canvas_item;
// A hull as a blueprint hologram (stations/ship_editor.gd): a bright outline
// round a faint, ruled fill with the plating's own seams showing through.
// TEXTURE is the hull seen from straight above (voxel_world.thumb).
uniform vec4 ink : source_color = vec4(0.36, 0.9, 1.0, 1.0);
uniform float edge = 3.5;          // outline width in texels
uniform float rule = 26.0;         // ruling, in texels
uniform float gain = 1.0;           // how solid the fill is
uniform float reveal = 1.0;        // 0..1: how much of it is drawn, tail to nose

varying vec4 shade;

void vertex() {
	shade = COLOR;
}

float a_at(sampler2D t, vec2 uv) {
	return step(0.4, texture(t, uv).a);
}

float lum(sampler2D t, vec2 uv) {
	return dot(texture(t, uv).rgb, vec3(0.3, 0.6, 0.1));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float a = a_at(TEXTURE, UV);
	float out_a = 0.0;
	float ring = 1.0;
	for (int i = 0; i < 8; i++) {
		vec2 d = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854)) * px * edge;
		out_a = max(out_a, a_at(TEXTURE, UV + d));
		ring = min(ring, a_at(TEXTURE, UV + d * 2.0));
	}
	float line = clamp(out_a - a, 0.0, 1.0) + a * (1.0 - ring) * 0.7;
	float seam = abs(lum(TEXTURE, UV + vec2(px.x, 0.0)) - lum(TEXTURE, UV - vec2(px.x, 0.0)))
		+ abs(lum(TEXTURE, UV + vec2(0.0, px.y)) - lum(TEXTURE, UV - vec2(0.0, px.y)));
	vec2 q = fract(UV / px / rule);
	float grid = max(step(q.x, 2.5 / rule), step(q.y, 2.5 / rule));
	float sweep = fract(TIME * 0.12);
	float scan = smoothstep(0.05, 0.0, abs(UV.x - sweep));
	float body = a * gain * (0.24 + grid * 0.16 + clamp(seam * 0.7, 0.0, 0.22) + scan * 0.35);
	float front = smoothstep(0.03, 0.0, abs(UV.x - reveal)) * step(reveal, 0.99) * out_a;
	float al = clamp(line + body, 0.0, 1.0) * step(UV.x, reveal) + front;
	COLOR = vec4(mix(ink.rgb, vec3(1.0), clamp(line * 0.35 + front, 0.0, 1.0)), clamp(al, 0.0, 1.0) * ink.a) * shade;
}
