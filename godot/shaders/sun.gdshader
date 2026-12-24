shader_type canvas_item;
render_mode blend_add;
// The system's star in the backdrop: a blazing white-hot disc with a warm
// corona, slowly turning rays, an anamorphic glare streak and a wide soft
// bloom, all in smooth gradients at full resolution. Additive, so it
// brightens whatever lies behind it. It can throw a flare, have a companion,
// be a pulsar whose beams sweep the sky, and be eclipsed (the moon in front
// is drawn by background.gd; here the glare goes and the corona comes out).

uniform vec2 centre = vec2(120.0, 90.0);   // window pixels
uniform float radius = 22.0;               // disc radius, window pixels
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float block = 3.0;
uniform float power = 1.0;
uniform float flare = 0.0;                  // 0..1: one is going up now
uniform float flare_at = 0.0;               // where on its edge, radians
uniform float hidden = 0.0;                 // 0..1 of the disc behind a moon
uniform float moon = 30.0;                  // that moon's radius, window pixels
uniform float pulsar = 0.0;                 // the angle of its beams; 0: none
uniform vec3 mate = vec3(0.0);              // a second star: offset, radius (window pixels)

float h1(float x) {
	return fract(sin(x * 91.7) * 43758.5453);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h1(i), h1(i + 1.0), f);
}

void fragment() {
	vec2 fc = FRAGCOORD.xy;
	vec2 d = fc - centre;
	float r = length(d) / radius;
	float ang = atan(d.y, d.x);
	float glare = 1.0 - 0.82 * smoothstep(0.55, 1.0, hidden);
	vec3 col = vec3(0.0);
	// disc: white-hot core, warm limb
	float aa = 1.5 / radius;
	float disc = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
	// granulation: the surface boils slowly
	float gran = n1(ang * 14.0 + TIME * 0.3) * n1(r * 9.0 - TIME * 0.2);
	col = mix(vec3(1.0, 1.0, 0.97), tint.rgb * 1.2, smoothstep(0.35, 1.0, r) + gran * 0.08) * 1.4 * disc;
	// corona, and its long white streamers once the disc is covered
	float out_ = smoothstep(1.0 - aa, 1.0 + aa, r);
	col += tint.rgb * exp(-max(r - 1.0, 0.0) * 2.6) * out_ * 0.9 * (glare + flare * 0.5);
	float bare = smoothstep(0.7, 1.0, hidden);
	if (bare > 0.0) {
		float st = 0.35 + 0.65 * pow(n1(ang * 3.0 + 5.0) * 0.6 + n1(ang * 11.0 + TIME * 0.04) * 0.4, 1.6) * 1.8;
		float m = length(d) / max(moon, radius);         // it stands out from behind the moon
		vec3 pearl = mix(tint.rgb, vec3(0.92, 0.96, 1.0), 0.65);
		col += pearl * (exp(-max(m - 1.0, 0.0) / (0.55 * st)) * st * 0.95 + exp(-max(m - 1.0, 0.0) * 14.0) * 0.8) * bare;
		// the last bead of sunlight on the rim
		vec2 bead = d - vec2(0.78, -0.62) * max(moon, radius);
		col += vec3(1.0) * exp(-length(bead) / (radius * 0.16)) * bare * (1.0 - smoothstep(0.985, 1.0, hidden)) * 1.6;
	}
	// rays: angular noise, slowly turning, fading with distance
	float rays = n1(ang * 9.0 + TIME * 0.05) * n1(ang * 23.0 - TIME * 0.08 + 4.0);
	rays = pow(rays, 2.0) * exp(-max(r - 1.0, 0.0) * 0.3) * smoothstep(0.9, 1.4, r) * 0.8;
	col += tint.rgb * rays * 0.55 * glare * (1.0 + flare);
	// a flare: a loop of fire standing on the edge, and a burst behind it
	if (flare > 0.0) {
		vec2 u = vec2(cos(flare_at), sin(flare_at));
		vec2 e = vec2(dot(d, u), dot(d, vec2(-u.y, u.x))) / radius - vec2(1.0, 0.0);
		float hgt = 0.25 + 1.1 * flare;
		float loop_ = length(vec2(e.x / hgt, e.y / 0.42));
		float w = n1(atan(e.y, e.x) * 7.0 + TIME * 1.4) * 0.25;
		float fire = exp(-pow((loop_ - 1.0 + w * 0.5) / 0.13, 2.0)) + 0.35 * exp(-pow((loop_ - 0.62 + w) / 0.16, 2.0));
		col += mix(vec3(1.0, 0.92, 0.75), tint.rgb, clamp(e.x, 0.0, 1.0)) * fire * step(-0.15, e.x) * sqrt(flare) * 1.1;
		col += tint.rgb * exp(-length(e) * 1.1) * flare * flare * 0.55;
	}
	// anamorphic streak and bloom
	float streak = exp(-abs(d.y) / (radius * 0.07)) * exp(-abs(d.x) / (radius * (10.0 + 14.0 * flare))) * 0.7;
	col += mix(tint.rgb, vec3(0.6, 0.8, 1.0), 0.35) * streak * 0.5 * glare;
	col += tint.rgb * exp(-r * 0.16) * 0.22 * glare * (1.0 + flare * 0.9);
	// wide warm wash over this side of the sky
	col += tint.rgb * exp(-r * 0.035) * 0.07 * glare * (1.0 + flare * 1.6);
	if (mate.z > 0.0) {
		float m = length(d - mate.xy) / mate.z;
		vec3 mt = mix(tint.rgb, vec3(0.75, 0.86, 1.0), 0.7);
		col += vec3(1.2) * (1.0 - smoothstep(1.0 - 1.5 / mate.z, 1.0 + 1.5 / mate.z, m)) + mt * (exp(-max(m - 1.0, 0.0) * 1.9) * 0.6 + exp(-m * 0.2) * 0.16);
	}
	if (pulsar != 0.0) {                    // two thin beams, swinging round like a lighthouse
		vec2 u = vec2(cos(pulsar), sin(pulsar) * 0.45);
		float along = dot(d, normalize(u)) / radius;
		float side = abs(dot(d, normalize(vec2(-u.y, u.x)))) / radius;
		float beam = exp(-side * side / (0.10 + abs(along) * abs(along) * 0.0016)) * exp(-abs(along) * 0.035);
		col += vec3(0.62, 0.84, 1.0) * beam * length(u) * 0.55;
	}
	COLOR = vec4(col * power, 1.0);
}
