shader_type canvas_item;
// Your likeness in the mural of you (src/art/aftermath.gd): a picture of you
// lit like the rendered scene it stands in (tools/murals.py): a warm key from
// the front, two rim lights in the scene's colours, dark towards the feet,
// and a soft shadow round you that parts you from what is behind.

uniform sampler2D soft : filter_linear;        // the same picture, blurred right out
uniform vec3 key : source_color = vec3(1.0, 0.9, 0.8);
uniform vec3 rim_l : source_color = vec3(1.0, 0.6, 0.3);
uniform vec3 rim_r : source_color = vec3(0.4, 0.8, 1.0);
uniform vec3 dark : source_color = vec3(0.1, 0.04, 0.16);
uniform float lift = 1.0;                      // over 1 brightens someone dressed in black
uniform vec2 px = vec2(0.002);                 // one pixel of the mural, in UV

float solid(sampler2D t, vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return 0.0;
	return smoothstep(0.3, 0.7, texture(t, uv).a);
}

// how much of the way out to one side is already open sky
float open(sampler2D t, vec2 uv, vec2 way) {
	float a = 0.0;
	for (int i = 1; i <= 6; i++) a += (1.0 - solid(t, uv + way * float(i) * px)) / 6.0;
	return a;
}

void fragment() {
	vec4 p = texture(TEXTURE, UV);
	float in_ = solid(TEXTURE, UV);
	float near = 0.0;
	for (int i = 0; i < 32; i++) {
		float k = 2.39996 * float(i);
		near += solid(TEXTURE, UV + vec2(cos(k), sin(k)) * sqrt(float(i) / 32.0) * 24.0 * px) / 32.0;
	}
	vec3 c = p.rgb / max(p.a, 0.01);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float by = texture(soft, UV).r;
	c *= 1.0 + 0.7 * (l - by);                 // each part told from its neighbours
	c = pow(clamp(c * lift, 0.0, 1.0), vec3(0.92)) * mix(vec3(1.0), key, 0.7) * 1.18;
	c = mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 1.04);
	c += rim_l * pow(open(TEXTURE, UV, vec2(-1.4, -0.8)), 1.5) * 0.6;
	c += rim_r * pow(open(TEXTURE, UV, vec2(1.4, -0.8)), 1.5) * 0.6;
	c = mix(c, dark, smoothstep(0.62, 1.0, UV.y) * 0.55);
	COLOR = mix(vec4(dark * 0.5, smoothstep(0.0, 0.7, near) * 0.62), vec4(clamp(c, 0.0, 1.0), 1.0), in_);
}
