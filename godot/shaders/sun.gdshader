shader_type canvas_item;
render_mode blend_add;
// The system's star in the backdrop: a blazing white-hot disc with a warm
// corona, slowly turning rays, an anamorphic glare streak and a wide soft
// bloom, all in smooth gradients at full resolution. Additive, so it
// brightens whatever lies behind it.

uniform vec2 centre = vec2(120.0, 90.0);   // window pixels
uniform float radius = 22.0;               // disc radius, window pixels
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float block = 3.0;
uniform float power = 1.0;

float h1(float x) {
	return fract(sin(x * 91.7) * 43758.5453);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h1(i), h1(i + 1.0), f);
}

float steps(float v, float n) {
	return clamp(v, 0.0, 1.0);   // smooth (the pixel-art version posterised here)
}

void fragment() {
	vec2 fc = FRAGCOORD.xy;
	vec2 d = fc - centre;
	float r = length(d) / radius;
	float ang = atan(d.y, d.x);
	vec3 col = vec3(0.0);
	// disc: white-hot core, warm limb
	float aa = 1.5 / radius;
	float disc = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
	// granulation: the surface boils slowly
	float gran = n1(ang * 14.0 + TIME * 0.3) * n1(r * 9.0 - TIME * 0.2);
	col = mix(vec3(1.0, 1.0, 0.97), tint.rgb * 1.2, smoothstep(0.35, 1.0, r) + gran * 0.08) * 1.4 * disc;
	// corona
	float cor = exp(-max(r - 1.0, 0.0) * 2.6) * smoothstep(1.0 - aa, 1.0 + aa, r);
	col += tint.rgb * steps(cor, 6.0) * 0.9;
	// rays: angular noise, slowly turning, fading with distance
	float rays = n1(ang * 9.0 + TIME * 0.05) * n1(ang * 23.0 - TIME * 0.08 + 4.0);
	rays = pow(rays, 2.0) * exp(-max(r - 1.0, 0.0) * 0.3) * smoothstep(0.9, 1.4, r) * 0.8;
	col += tint.rgb * steps(rays, 5.0) * 0.55;
	// anamorphic streak and bloom
	float streak = exp(-abs(d.y) / (radius * 0.07)) * exp(-abs(d.x) / (radius * 10.0)) * 0.7;
	col += mix(tint.rgb, vec3(0.6, 0.8, 1.0), 0.35) * steps(streak, 6.0) * 0.5;
	float bloom = exp(-r * 0.16);
	col += tint.rgb * steps(bloom, 10.0) * 0.22;
	// wide warm wash over this side of the sky
	col += tint.rgb * steps(exp(-r * 0.035), 12.0) * 0.07;
	COLOR = vec4(col * power, 1.0);
}
