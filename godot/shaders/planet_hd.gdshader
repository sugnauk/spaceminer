shader_type canvas_item;
// HD planet. Samples the cube-sphere atlases baked once per planet by
// planet_hd_bake.gdshader (albedo, normals, clouds / cities / emissive) and
// lights them smoothly every frame: terrain relief under a soft day/night
// terminator with a warm scattering band, Rayleigh-style atmosphere (blue
// limb haze on the day side, an outer glow that reddens at the terminator),
// a cloud deck that floats above the ground with parallax and casts shadows,
// ocean sun glint, city lights that glow on the night side, emissive lava or
// aurora, and the asteroid ring's shadow. Close up (photo mode, flying low,
// future landings) procedural detail fades in under the baked texels.

#include "res://shaders/planet_noise.gdshaderinc"

uniform sampler2D surf : filter_linear_mipmap, repeat_disable;
uniform sampler2D nrm : filter_linear_mipmap, repeat_disable;
uniform sampler2D misc : filter_linear_mipmap, repeat_disable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;   // tiling bump noise for close-ups
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;    // tiling smooth noise: albedo and cloud detail
uniform float F = 512.0;          // atlas texels per face edge
uniform float G = 8.0;            // gutter texels around each face
uniform float ready = 0.0;        // 0 until the atlas is baked
uniform float body = 0.88;        // planet radius / quad half-size
uniform int kind = 0;
uniform vec4 hi : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 cloud : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform vec4 city_col : source_color = vec4(1.0, 0.78, 0.45, 1.0);
uniform float cloud_amt = 0.0;
uniform float lights = 0.0;       // city lights from ring clearance (0..1)
uniform float base_lights = 0.0;  // lights the world has before you clear anything
uniform float spin = 0.006;
uniform vec3 light_dir = vec3(-0.55, -0.6, 0.58);
uniform float ring_in = 1.7;
uniform float ring_out = 2.3;
uniform float ring_h = 1.3;
uniform float ring_seed = 0.0;
uniform float clear = 0.0;
uniform float tilt = 0.0;         // view tilt (radians): 0 = looking down the pole
uniform float atmo = 1.0;         // atmosphere thickness
uniform float fade = 1.0;         // overall opacity (backdrop giant sits behind haze)
uniform int quality = 2;          // 0 web-lite, 1 web, 2 desktop: close-up detail octaves

float rh1(float x) {
	return fract(sin(x * 127.1 + ring_seed * 3.7) * 43758.5453);
}

float rn1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(rh1(i), rh1(i + 1.0), f);
}

// Same radial lanes as ring.gdshader, so the shadow matches the dust.
float ring_density(float d) {
	float x = (d - ring_in) / (ring_out - ring_in);
	if (x < -0.06 || x > 1.06) {
		return 0.0;
	}
	float v = rn1(x * 6.0) * 0.4 + rn1(x * 28.0) * 0.4 + rn1(x * 95.0) * 0.25;
	v *= smoothstep(-0.06, 0.08, x) * (1.0 - smoothstep(0.92, 1.06, x));
	v *= smoothstep(0.08, 0.2, abs(fract(x * 4.3 + 0.37) - 0.5));
	return v;
}

vec3 turn(vec3 n, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec3(c * n.x - s * n.y, s * n.x + c * n.y, n.z);
}

// Triplanar slope of the tiling detail noise at p (3 taps, no seams).
vec3 detail_grad(vec3 p, vec3 w) {
	vec2 a = texture(detail_tex, p.yz).rg - 0.5;
	vec2 b = texture(detail_tex, p.xz).rg - 0.5;
	vec2 c = texture(detail_tex, p.xy).rg - 0.5;
	return w.x * vec3(0.0, a.x, a.y) + w.y * vec3(b.x, 0.0, b.y) + w.z * vec3(c.x, c.y, 0.0);
}

// Triplanar scalar of the detail noise at p, about 0..1 (0.5 average).
float detail_val(vec3 p, vec3 w) {
	return w.x * texture(grain_tex, p.yz).r + w.y * texture(grain_tex, p.xz).r + w.z * texture(grain_tex, p.xy).r;
}

vec2 atlas_uv(vec3 d) {
	vec3 c = cube_uv(d);
	float S = F + 2.0 * G;
	vec2 local = clamp(c.xy * 0.5 + 0.5, 0.0, 1.0) * F + G;
	vec2 cell = vec2(mod(c.z, 3.0), floor(c.z / 3.0));
	return (cell * S + local) / (vec2(3.0, 2.0) * S);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q) / body;
	float aa = max(fwidth(r), 1e-4);
	vec3 L0 = normalize(light_dir);
	float ct = cos(tilt);
	float st = sin(tilt);
	vec3 L = vec3(L0.x, L0.y * ct + L0.z * st, -L0.y * st + L0.z * ct);
	vec3 V = vec3(0.0, st, ct);
	float aw = 0.07 * atmo;
	vec4 outc = vec4(0.0);
	// outer atmosphere: a soft glow past the limb, bright on the sunward side,
	// warm where the terminator meets the limb
	if (r > 1.0 - aa * 2.0 && atmo > 0.0) {
		vec3 ln = vec3(q / max(length(q), 1e-4), 0.0);
		ln = vec3(ln.x, ln.y * ct + ln.z * st, -ln.y * st + ln.z * ct);
		float ld = dot(ln, L);
		float side = smoothstep(-0.35, 0.55, ld);
		float h = max(r - 1.0, 0.0) / aw;
		float g = exp(-h * 2.6) * (1.0 - smoothstep(0.7, 1.0, h));
		vec3 warm = vec3(1.0, 0.55, 0.32);
		vec3 ac = mix(warm, rim.rgb, smoothstep(-0.05, 0.4, ld));
		outc = vec4(ac * (1.0 + exp(-h * 9.0) * 0.6), g * 0.85 * side * min(atmo, 1.0));
	}
	if (r < 1.0 + aa) {
		vec3 nv = vec3(q / body, sqrt(max(0.0, 1.0 - min(r * r, 1.0))));
		vec3 n = vec3(nv.x, nv.y * ct + nv.z * st, -nv.y * st + nv.z * ct);
		float ang = TIME * spin;
		vec3 s = turn(n, ang);
		// texels per screen pixel: pick the mip, and fade in detail when magnified
		float pix = max(length(fwidth(s)), 1e-5);
		float tpp = pix * F * 0.5;
		float lod = clamp(log2(max(tpp, 1.0)), 0.0, 3.0);
		vec2 auv = atlas_uv(s);
		vec4 A = textureLod(surf, auv, lod);
		vec4 N = textureLod(nrm, auv, lod);
		vec4 M = textureLod(misc, auv, lod);
		vec3 col = A.rgb;
		float shine = N.a;                          // specular strength; 1.0 = open water
		float water = smoothstep(0.84, 0.97, shine);   // crystal and metal top out lower
		vec3 nb = turn(normalize(N.xyz * 2.0 - 1.0), -ang);
		// open water: the smooth sphere (8-bit baked normals would band the glint)
		nb = normalize(mix(nb, n, water));
		float mag = 1.0 / tpp;
		float det = smoothstep(1.2, 3.0, mag) * (quality > 0 ? 1.0 : 0.0);
		if (det > 0.0) {
			// close up: one or two octaves of fine relief below the texel
			vec3 w = pow(abs(s), vec3(4.0));
			w /= w.x + w.y + w.z;
			vec3 dp = s * F / 96.0;
			vec3 gr = detail_grad(dp, w) * 6.0;
			if (quality > 1) {
				gr += detail_grad(dp * 3.7 + 0.31, w) * 3.0;
			}
			// albedo breakup at two scales, so ground keeps texture below the texel
			float d0 = (detail_val(dp * 0.37, w) - 0.5) * 2.0 + (detail_val(dp * 1.9 + 0.5, w) - 0.5) * 1.2;
			gr = turn(gr, -ang);
			float k = mix(0.2, 0.012, water) * det;
			nb = normalize(nb - (gr - nb * dot(gr, nb)) * k);
			col *= 1.0 + d0 * 0.18 * det * (1.0 - water);
		}
		float ndl_s = dot(n, L);
		float term = smoothstep(-0.18, 0.12, ndl_s);
		float dif = clamp(dot(nb, L) * 0.85 + 0.15, 0.0, 1.0) * term;
		// clouds: a deck floating above the ground (parallax), with shadows
		float cl = 0.0;
		float csh = 0.0;
		float cl_lit = 1.0;
		float cdv = 0.0;
		if (cloud_amt > 0.0) {
			float ch = 0.018;
			float ca = TIME * spin * 1.6;
			vec3 cdir = turn(normalize(n + V * ch / max(dot(n, V), 0.25)), ca);
			vec2 cuv = atlas_uv(cdir);
			cl = textureLod(misc, cuv, lod).r;
			if (det > 0.0 && cl > 0.0) {
				// close up: wispy, crisp edges and billows instead of a blurred texel
				vec3 cw = pow(abs(cdir), vec3(4.0));
				cw /= cw.x + cw.y + cw.z;
				vec3 cp = cdir * F / 160.0;
				float dv = detail_val(cp, cw) * 0.7 + detail_val(cp * 2.7 + 0.7, cw) * 0.3;
				float edge = cl * (1.0 - cl) * 4.0;
				cl = clamp(cl + (dv - 0.5) * 1.6 * edge * det, 0.0, 1.0);
				cl = mix(cl, smoothstep(0.25, 0.75, cl), det * 0.6);
				cdv = (dv - 0.5) * 0.35 * det;
			}
			vec3 sdir = turn(normalize(n + L * ch * 2.0 / max(ndl_s, 0.2)), ca);
			csh = textureLod(misc, atlas_uv(sdir), lod + 1.0).r;
			// self-shadowing: thicker cloud toward the sun darkens this side
			vec3 Lc = turn(L, ca);
			float toward = textureLod(misc, atlas_uv(normalize(cdir + Lc * 0.012)), lod).r;
			cl_lit = clamp(0.8 + (cl - toward) * 1.6, 0.45, 1.15) * (1.0 + cdv);
		}
		// the ring casts its lanes across the planet: trace toward the sun
		float t = (ring_h * (1.0 - tilt / 1.2) - n.z) / max(L.z, 0.05);
		vec2 hit = n.xy + L.xy * t;
		float rsh = ring_density(length(hit)) * (1.0 - clear * 0.85) * step(0.0, t);
		float shadow = (1.0 - csh * 0.5 * (1.0 - cl)) * (1.0 - rsh * 0.5);
		// warm light along the terminator (sunlight through more air)
		float band = exp(-pow((ndl_s - 0.04) / 0.16, 2.0)) * atmo;
		vec3 sun = mix(vec3(1.0, 0.98, 0.94), vec3(1.0, 0.6, 0.38), clamp(band * 0.8, 0.0, 1.0));
		vec3 night = vec3(0.035, 0.045, 0.08);
		vec3 lit = col * (sun * dif * shadow * 1.1 + night);
		// ocean and ice: sun glint with a fresnel edge
		if (shine > 0.01) {
			vec3 hv = normalize(L + V);
			float fres = pow(1.0 - max(dot(n, V), 0.0), 5.0);
			// water: one tight glint; crystal, metal and ice: broader sheen that
			// follows their facets and tints with the surface colour
			float nh = max(dot(nb, hv), 0.0);
			float sp = water > 0.5 ? pow(nh, 180.0) * 2.2 + pow(nh, 18.0) * 0.12 : pow(nh, 60.0) * 1.4 + pow(nh, 8.0) * 0.15;
			vec3 sc = water > 0.5 ? vec3(1.0, 0.95, 0.85) : mix(vec3(1.0, 0.95, 0.85), col * 1.6 + 0.2, 0.5);
			lit += sc * sp * shine * term * shadow * (1.0 - cl);
			lit = mix(lit, rim.rgb * 0.5 * term, fres * 0.5 * water);
		}
		// cloud deck
		if (cl > 0.0) {
			vec3 cc = cloud.rgb * (sun * clamp(dot(n, L) * 0.9 + 0.2, 0.0, 1.0) * term * cl_lit * (1.0 - rsh * 0.45) + night * 2.0);
			lit = mix(lit, cc, cl);
		}
		// emissive: lava, crystal seams, aurora, anomalies
		float em = M.b;
		if (em > 0.0) {
			float pulse = 0.8 + 0.2 * sin(TIME * 1.7 + s.x * 20.0 + s.y * 13.0);
			lit += hi.rgb * em * pulse * mix(1.2, 0.55, term) * (1.0 - cl * 0.7);
		}
		// city lights on the night side, with a soft glow from a blurrier mip
		float lights_on = clamp(lights + base_lights, 0.0, 1.0);
		if (lights_on > 0.0) {
			float dark = 1.0 - smoothstep(-0.12, 0.1, ndl_s);
			float cg = M.g + textureLod(misc, auv, lod + 2.5).g * 0.9;
			lit += city_col.rgb * cg * dark * lights_on * (1.0 - cl * 0.85) * 1.3;
		}
		// atmosphere seen through the limb: blue haze on the day side
		float limb = pow(1.0 - nv.z, 2.2);
		float day = smoothstep(-0.2, 0.45, ndl_s);
		lit = mix(lit, rim.rgb * mix(0.25, 1.0, day), clamp(limb * (0.15 + 0.6 * day) * atmo, 0.0, 0.8));
		lit += rim.rgb * pow(1.0 - nv.z, 5.0) * day * 0.35 * atmo;
		float body_a = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
		body_a *= ready;
		float oa = outc.a * (1.0 - body_a);
		float ta = body_a + oa;
		outc = vec4((lit * body_a + outc.rgb * oa) / max(ta, 1e-4), ta);
		if (ready < 0.5) {
			outc.a = 0.0;
		}
	}
	COLOR = vec4(outc.rgb, outc.a * fade);
}
