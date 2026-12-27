// Plants laid flat by something big, and waves of wind (planets/pressed.gd). For a plant's vertex():
// pressed_at(its foot, a number of its own) -> which way and how far it leans, and how flat it lies, 0..1.
uniform sampler2D pressed : filter_nearest, repeat_disable;
uniform vec4 pressed_box = vec4(0.0, 0.0, 1.0, 1.0);      // the ground it covers: corner, size
uniform float pressed_t = 0.0;
uniform int gust_n = 0;
uniform vec4 gusts[6];              // where, how far out the wave is, how strong

vec3 pressed_at(vec2 foot, float own) {
	vec2 uv = (foot + 7.0 * vec2(sin(own * 37.0), cos(own * 53.0)) - pressed_box.xy) / pressed_box.zw;      // or the squares show
	vec4 x = textureLod(pressed, uv, 0.0);
	float hard = length(x.rg);
	vec3 o = vec3(0.0);
	if (hard > 0.0) {
		float age = pressed_t - x.a + 0.6 * sin(own * 91.0);
		float u = (age - 4.0 * hard) / (1.5 + 9.0 * hard);                       // it lies, then stands up, each in its own time
		float k = hard * (1.0 - smoothstep(0.0, 1.0, u)) * smoothstep(-0.65, -0.45, age);
		k *= 1.0 + 0.10 * sin(age * 5.0) * exp(-age * 1.2);
		o = vec3(x.rg / hard * k, k);
	}
	for (int i = 0; i < gust_n; i++) {
		vec2 d = foot - gusts[i].xy;
		float far = length(d);
		float k = gusts[i].w * (1.0 - smoothstep(0.0, 70.0, abs(far - gusts[i].z)));
		o.xy += d / max(far, 1.0) * k * (1.0 - o.z);
	}
	return o;
}
