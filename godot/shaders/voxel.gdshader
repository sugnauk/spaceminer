shader_type canvas_item;
render_mode unshaded;
// Beltbreaker voxel renderer. Draws a voxel object from its top-down data map
// (one texel per voxel column: R = height in voxels, G = material id, B = baked
// ambient occlusion, A = column present) as bevelled voxel tops with height
// shading, cast shadows from the sun, emissive materials and local lights.
// Works at any zoom and rotation: the texel <-> screen mapping comes from
// screen-space derivatives, so the sun stays fixed while objects spin.
//
// Per draw, the modulate colour carries: r = primary tint index / 255,
// g = secondary tint index / 255, b = heat / flash (0..1), a = opacity.
// Tint indices look up `tints` (resource colours) for material ids 240-243.

uniform sampler2D palette : filter_nearest;     // 256 x 2: colour; (emit/4, metal)
uniform sampler2D tints : filter_nearest;       // 64 x 1: mineral colours
uniform vec3 sun_dir = vec3(-0.55, -0.6, 0.58); // toward the sun; game axes (+y down)
uniform vec3 sun_col : source_color = vec3(1.0, 0.945, 0.84);   // #FFF1D6, shared with the planet
uniform float sun_power = 1.35;
uniform vec3 rim_col : source_color = vec3(1.0, 0.48, 0.2);     // #FF7A33 warm rim on sun-facing edges
uniform vec3 amb_col : source_color = vec3(0.102, 0.165, 0.302); // #1A2A4D cool fill
uniform vec3 rock_tint : source_color = vec3(1.0);   // planet tone for rock materials
uniform float voxel_world = 1.5;                // world units per voxel
uniform float bands = 6.0;                      // light quantisation (pixel-art banding)
uniform float outline_px = 1.0;
uniform int light_count = 0;
uniform vec4 light_pos[12];                     // xy world, z height above plane, w radius
uniform vec4 light_col[12];                     // rgb, a intensity

varying vec2 world_pos;
varying vec4 vcol;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vcol = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec4 cell(sampler2D tex, ivec2 c, ivec2 size) {
	if (c.x < 0 || c.y < 0 || c.x >= size.x || c.y >= size.y) return vec4(0.0);
	return texelFetch(tex, c, 0);
}

float hgt(sampler2D tex, ivec2 c, ivec2 size) {
	vec4 d = cell(tex, c, size);
	return d.a > 0.5 ? d.r * 255.0 : 0.0;
}

void fragment() {
	ivec2 size = textureSize(TEXTURE, 0);
	vec2 p = UV * vec2(size);
	ivec2 c = ivec2(floor(p));
	vec2 f = fract(p);
	// texel-space change per screen pixel (columns: d/dx, d/dy)
	vec2 dpx = dFdx(p);
	vec2 dpy = dFdy(p);
	float px = max(length(dpx), length(dpy));     // texels per screen pixel
	vec4 d = cell(TEXTURE, c, size);
	if (d.a < 0.5) {
		// thin dark outline just outside the silhouette
		float w = outline_px * px;
		bool o = (f.x < w && hgt(TEXTURE, c + ivec2(-1, 0), size) > 0.0) || (1.0 - f.x < w && hgt(TEXTURE, c + ivec2(1, 0), size) > 0.0)
			|| (f.y < w && hgt(TEXTURE, c + ivec2(0, -1), size) > 0.0) || (1.0 - f.y < w && hgt(TEXTURE, c + ivec2(0, 1), size) > 0.0);
		if (!o) discard;
		COLOR = vec4(0.02, 0.025, 0.04, 0.85 * vcol.a);
	} else {
		float h = d.r * 255.0;
		int mat = int(d.g * 255.0 + 0.5);
		float ao = d.b;
		// world (screen) direction -> texel direction: t = J * s
		mat2 J = mat2(dpx, dpy);
		mat2 Ji = inverse(J);
		vec2 sxy = normalize(sun_dir.xy);
		vec2 lt = normalize(J * sxy);                       // sun direction in texel space
		float slope = sun_dir.z / max(length(sun_dir.xy), 1e-3);   // voxels up per voxel across

		// per-voxel bevels: strong where the neighbour is lower, faint on flat runs
		float hl = hgt(TEXTURE, c + ivec2(-1, 0), size), hr = hgt(TEXTURE, c + ivec2(1, 0), size);
		float hu = hgt(TEXTURE, c + ivec2(0, -1), size), hd = hgt(TEXTURE, c + ivec2(0, 1), size);
		// Crisp per-voxel bevels when a voxel spans several screen pixels; when
		// voxels get small, fade them out in favour of a smooth height-gradient
		// normal so nothing shimmers.
		float bev = smoothstep(0.55, 0.3, px);
		float e = clamp(1.6 * px, 0.12, 0.3);               // bevel width in texels
		float grid = 0.18;                                  // faint grid between equal heights
		vec2 tilt = vec2(0.0);
		float kl = h > hl ? 1.0 : grid, kr = h > hr ? 1.0 : grid;
		float ku = h > hu ? 1.0 : grid, kd = h > hd ? 1.0 : grid;
		if (f.x < e) tilt.x -= kl;
		if (f.x > 1.0 - e) tilt.x += kr;
		if (f.y < e) tilt.y -= ku;
		if (f.y > 1.0 - e) tilt.y += kd;
		vec2 grad = vec2(hr - hl, hd - hu) * 0.5;           // height slope (voxels per voxel)
		grad = clamp(grad, vec2(-3.0), vec2(3.0));
		vec3 n = normalize(vec3(tilt * 1.1 * bev - grad * 0.55, 1.0));   // texel space, z up

		// albedo
		vec3 albedo;
		vec4 prow = texelFetch(palette, ivec2(mat, 1), 0);
		float emit = prow.r * 4.0;
		float metal = prow.g;
		if (mat >= 240) {
			int ti = int(((mat == 242) ? vcol.g : vcol.r) * 255.0 + 0.5);
			albedo = texelFetch(tints, ivec2(ti, 0), 0).rgb;
			// minerals are brilliant: push the resource colour's saturation
			float lum = dot(albedo, vec3(0.3, 0.55, 0.15));
			albedo = clamp(mix(vec3(lum), albedo, 1.8), 0.0, 1.0);
			// pale ores (stone, silicon...) still grow coloured gem crystals
			float sat = max(albedo.r, max(albedo.g, albedo.b)) - min(albedo.r, min(albedo.g, albedo.b));
			if (mat == 241 && sat < 0.2) {
				int gi = ti % 4;
				vec3 gem = gi == 0 ? vec3(0.2, 0.95, 0.85) : (gi == 1 ? vec3(0.7, 0.35, 1.0) : (gi == 2 ? vec3(1.0, 0.62, 0.15) : vec3(0.35, 0.75, 1.0)));
				albedo = gem;
			}
			emit = (mat == 241) ? 0.4 : ((mat == 243) ? 0.8 : 0.1);
			metal = 0.5;
		} else {
			albedo = texelFetch(palette, ivec2(mat, 0), 0).rgb;
			if (mat >= 33 && mat <= 38) albedo *= rock_tint;
		}
		albedo *= 0.94 + 0.12 * hash(vec2(c) + float(mat));   // per-voxel tone jitter

		// sun: banded lambert, cast shadow marched across the height field
		vec3 L = normalize(vec3(lt * length(sun_dir.xy), sun_dir.z));
		float diff = max(dot(n, L), 0.0);
		float shadow = 1.0;
		vec2 q = p;
		for (int i = 1; i <= 14; i++) {
			q += lt * 0.6;
			float rise = h + slope * 0.6 * float(i);
			if (hgt(TEXTURE, ivec2(floor(q)), size) > rise + 0.05) { shadow = 0.25; break; }
		}
		float lit = diff * shadow;
		lit = floor(lit * bands + 0.5) / bands;
		// height shading: taller voxels catch a little more light
		float hs = 0.82 + 0.18 * clamp(h / 12.0, 0.0, 1.0);
		vec3 col = albedo * (amb_col * (0.6 + 1.0 * ao) + sun_col * sun_power * lit) * hs;
		// warm rim on steep slopes and silhouette edges that face the sun
		float slope_k = clamp(length(grad) / 2.5, 0.0, 1.0);
		float rim = max(dot(normalize(-grad + 1e-5), lt), 0.0) * slope_k * shadow;
		col += rim_col * rim * rim * 0.35;
		// metal glint
		vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
		col += sun_col * metal * pow(max(dot(n, H), 0.0), 28.0) * 0.6 * shadow;

		// local lights (mining impacts, engines, furnaces), in world space
		// (texel space and world space are both +y down, so only rotation/scale differ)
		vec2 nw = normalize(Ji * n.xy + vec2(1e-5)) * length(n.xy);
		vec3 nW = normalize(vec3(nw, n.z));
		float hw = h * voxel_world;
		for (int i = 0; i < 12; i++) {
			if (i >= light_count) break;
			vec4 lp = light_pos[i];
			vec3 Lv = vec3(lp.xy - world_pos, lp.z - hw);
			float dist = length(Lv);
			float att = clamp(1.0 - dist / lp.w, 0.0, 1.0);
			att *= att;
			float ld = max(dot(nW, Lv / max(dist, 1e-3)), 0.0);
			col += albedo * light_col[i].rgb * light_col[i].a * ld * att * 2.0;
		}

		// emissive and heat
		col += albedo * emit;
		col = mix(col, vec3(1.0, 0.75, 0.45), vcol.b * 0.6);
		COLOR = vec4(col, vcol.a);
	}
}
