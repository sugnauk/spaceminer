shader_type canvas_item;
// A model as a hologram (stations/holo_ship.gd). TEXTURE is the voxel model
// as the camera sees it, drawn live and turning: its light and shade become
// the glow, its edges and plating seams bright lines, over fine scan lines.
uniform vec4 ink : source_color = vec4(0.36, 0.9, 1.0, 1.0);
uniform float edge = 1.5;          // outline width in texels
uniform float body = 0.55;         // how solid it is between the lines
uniform float deep = 0.0;          // dark glass behind the glow, so it reads in a bright room
uniform float rule = 4.0;          // scan line spacing, in texels
uniform float gone = 0.0;          // 0..1: breaks up into blocks that drift off upwards
uniform float slip = 0.0;          // 0..1: a flicker that knocks bands of it sideways

varying vec4 shade;

void vertex() {
	shade = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float lum(vec4 c) {
	return dot(c.rgb, vec3(0.3, 0.55, 0.15)) * c.a;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = UV;
	float band = floor(uv.y / px.y / 9.0);
	uv.x += (hash(vec2(band, floor(TIME * 24.0))) - 0.5) * slip * 0.035;
	float keep = 1.0;
	if (gone > 0.0) {
		vec2 cell = floor(uv / px / 7.0);
		float h = hash(cell);
		uv.y += gone * gone * h * 0.3;
		keep = step(gone * 1.15, hash(floor(uv / px / 7.0) + 3.7) + 0.08);
	}
	vec4 c = texture(TEXTURE, uv);
	float out_a = 0.0;
	float in_a = 1.0;
	for (int i = 0; i < 8; i++) {
		float a = texture(TEXTURE, uv + vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854)) * px * edge).a;
		out_a = max(out_a, a);
		in_a = min(in_a, a);
	}
	float line = clamp(out_a - in_a, 0.0, 1.0);
	float l = lum(c);
	float seam = abs(lum(texture(TEXTURE, uv + vec2(px.x, 0.0))) - lum(texture(TEXTURE, uv - vec2(px.x, 0.0))))
		+ abs(lum(texture(TEXTURE, uv + vec2(0.0, px.y))) - lum(texture(TEXTURE, uv - vec2(0.0, px.y))));
	seam = clamp(seam * 1.3, 0.0, 1.0);
	float lines = 0.8 + 0.2 * step(0.5, fract(uv.y / px.y / rule - TIME * 1.5));
	float roll = smoothstep(0.07, 0.0, abs(uv.y - 1.2 + fract(TIME * 0.16) * 1.4));      // a brighter band climbing it
	float glow = c.a * (0.22 + sqrt(l) * 0.75 + seam * 0.6 + roll * 0.3);
	float al = clamp(max(glow * lines * body * 1.5, line * 0.85), 0.0, 1.0);
	vec3 col = mix(ink.rgb * (0.4 + 0.75 * sqrt(l)), ink.rgb, line);
	col = mix(col, vec3(1.0), clamp(line * 0.3 + seam * 0.35 + smoothstep(0.55, 1.0, l) * 0.5 + roll * 0.15, 0.0, 0.85));
	float back = c.a * deep;
	float all = al + back * (1.0 - al);
	col = mix(ink.rgb * vec3(0.05, 0.13, 0.2), col, al / max(all, 0.001));
	COLOR = vec4(col, all * keep * ink.a) * shade;
}
