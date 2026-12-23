shader_type canvas_item;
// Your likeness as spray paint (src/art/aftermath.gd): a small picture of you
// in six coats, dark to light, with ink between its parts, a thick outline,
// a flat shadow and a line of neon round it. tools/murals.py figure() paints
// the bosses the same way.

uniform sampler2D soft : filter_linear;        // the same picture, blurred right out
uniform vec4 coats[6] : source_color;
uniform vec4 neon : source_color;
uniform vec2 range = vec2(0.0, 1.0);           // its darkest and lightest, once soft is taken off
uniform float lift = 1.0;                      // under 1 brings the dark parts up
uniform vec2 px = vec2(0.002);                 // one pixel of the mural, in UV
const float AT[6] = float[6](0.0, 0.16, 0.36, 0.58, 0.78, 0.92);

float solid(sampler2D t, vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return 0.0;
	return texture(t, uv).a;
}

float near(sampler2D t, vec2 uv, float r) {
	float a = solid(t, uv);
	for (int i = 0; i < 24; i++) {
		float k = 6.28318 * float(i) / 24.0;
		a = max(a, solid(t, uv + vec2(cos(k), sin(k)) * r * px));
	}
	return smoothstep(0.4, 0.6, a);
}

vec4 over(vec4 low, vec4 top) {
	float a = top.a + low.a * (1.0 - top.a);
	return a <= 0.0 ? vec4(0.0) : vec4((top.rgb * top.a + low.rgb * low.a * (1.0 - top.a)) / a, a);
}

void fragment() {
	vec4 c = vec4(coats[1].rgb, near(TEXTURE, UV + vec2(18.0, -11.0) * px, 5.0));
	float glow = 0.0;
	for (int i = 1; i <= 5; i++) glow += near(TEXTURE, UV, 8.0 + float(i) * 4.0) / 5.0;
	c = over(c, vec4(neon.rgb, glow * 0.45));
	c = over(c, vec4(mix(neon.rgb, vec3(1.0), 0.6), near(TEXTURE, UV, 8.0)));
	c = over(c, vec4(0.055, 0.047, 0.078, near(TEXTURE, UV, 5.0)));
	vec4 p = texture(TEXTURE, UV);
	float in_ = smoothstep(0.4, 0.6, solid(TEXTURE, UV));
	float l = dot(p.rgb, vec3(0.299, 0.587, 0.114)) - 0.62 * texture(soft, UV).r;
	l = pow(clamp((l - range.x) / (range.y - range.x), 0.0, 1.0), lift);
	vec3 paint = coats[0].rgb;
	for (int i = 1; i < 6; i++) paint = mix(paint, coats[i].rgb, smoothstep(AT[i] - 0.012, AT[i] + 0.012, l));
	vec3 dx = abs(texture(TEXTURE, UV + vec2(1.6, 0.0) * px).rgb - texture(TEXTURE, UV - vec2(1.6, 0.0) * px).rgb);
	vec3 dy = abs(texture(TEXTURE, UV + vec2(0.0, 1.6) * px).rgb - texture(TEXTURE, UV - vec2(0.0, 1.6) * px).rgb);
	float e = max(max(max(dx.r, dx.g), dx.b), max(max(dy.r, dy.g), dy.b));
	paint = mix(paint, coats[0].rgb, smoothstep(0.24, 0.40, e) * 0.84);
	c = over(c, vec4(paint, in_));
	COLOR = c;
}
