shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Procedural Old Bhopal road surface shader (applied to Roads & MainRoads).
// UV.x = across road [0..1] (curb skirts sit outside [0..1]);
// UV.y = distance along road in metres;
// COLOR.r = 1.0 for major arterials (VIP / Sultania / Berasia / Hamidia Rd), 0.0 for minor streets;
// COLOR.g = 1.0 on asphalt deck, 0.0 at bottom of sloped stone curb skirt.

varying vec3 wpos;
varying float v_dist;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 mv = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_dist = -mv.z;
}

void fragment() {
	float is_major = COLOR.r;
	float on_deck = COLOR.g;
	float u = UV.x;
	float v = UV.y;

	// World-space multi-scale asphalt aggregate grain + macro patch wear
	float grain = noise2(wpos.xz * 6.5) * 0.65 + noise2(wpos.xz * 22.0) * 0.35;
	float wear = noise2(wpos.xz * 0.18);

	// Base asphalt tones (arterials darker tarmac, neighborhood streets slightly dustier stone-tar)
	vec3 minor_col = vec3(0.23, 0.225, 0.22);
	vec3 major_col = vec3(0.165, 0.17, 0.185);
	vec3 asphalt = mix(minor_col, major_col, is_major);
	asphalt += (grain - 0.5) * 0.055;
	asphalt = mix(asphalt, asphalt * 0.86, smoothstep(0.45, 0.78, wear));

	// Subtle tire-wear tracks in dual lanes (u ~ 0.28 and 0.72)
	float lane_l = exp(-pow((u - 0.30) * 9.0, 2.0));
	float lane_r = exp(-pow((u - 0.70) * 9.0, 2.0));
	float tire_wear = (lane_l + lane_r) * is_major;
	asphalt *= (1.0 - tire_wear * 0.14);

	// Concrete / sandstone raised curb & dusty shoulder on outer 6% and curb skirts
	float edge_dist = min(u, 1.0 - u);
	float is_curb = max(1.0 - smoothstep(0.0, 0.065, edge_dist), 1.0 - smoothstep(0.35, 0.85, on_deck));
	vec3 curb_stone = vec3(0.50, 0.46, 0.40) + (grain - 0.5) * 0.07;
	// Subtle curb block joints every 1.5 m along road
	float joint = smoothstep(0.92, 0.98, abs(sin(v * 3.14159 / 1.5)));
	curb_stone *= (1.0 - joint * 0.18);

	vec3 col = mix(asphalt, curb_stone, clamp(is_curb, 0.0, 1.0));
	float rough = mix(0.84, 0.94, clamp(is_curb, 0.0, 1.0));

	// Crisp distance-filtered road lane markings on major Bhopal roads
	float fade = 1.0 - smoothstep(55.0, 130.0, v_dist);
	if (is_major > 0.5 && on_deck > 0.75 && fade > 0.01) {
		float aa = max(fwidth(u), 0.0025);
		// Broken amber-white center divider (3.2m dash, 4.8m cycle)
		float dash_phase = fract(v / 4.8);
		float dash_on = smoothstep(0.02, 0.06, dash_phase) * (1.0 - smoothstep(0.60, 0.65, dash_phase));
		float center_line = (1.0 - smoothstep(0.016 - aa, 0.016 + aa, abs(u - 0.5))) * dash_on;

		// Solid crisp shoulder lines
		float edge_l = 1.0 - smoothstep(0.012 - aa, 0.012 + aa, abs(u - 0.105));
		float edge_r = 1.0 - smoothstep(0.012 - aa, 0.012 + aa, abs(u - 0.895));

		vec3 yellow_mark = vec3(0.90, 0.72, 0.22);
		vec3 white_mark = vec3(0.86, 0.86, 0.84);
		col = mix(col, yellow_mark, center_line * fade * 0.88);
		col = mix(col, white_mark, clamp(edge_l + edge_r, 0.0, 1.0) * fade * 0.78);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.15, clamp(is_curb, 0.0, 1.0));
}
