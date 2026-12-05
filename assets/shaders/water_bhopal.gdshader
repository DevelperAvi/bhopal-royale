shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Bhopal Upper Lake (Bhojtal) & Talab water shader: opaque depth-sorted for zero
// sorting glitches near shoreline roads, with animated Fresnel sky reflection & ripples.

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * 0.45;
	float r1 = noise2(wpos.xz * 0.22 + vec2(t, t * 0.6));
	float r2 = noise2(wpos.xz * 0.55 - vec2(t * 0.8, -t * 0.5));
	float ripple = (r1 * 0.6 + r2 * 0.4) - 0.5;

	vec3 n_pert = normalize(vec3(ripple * 0.16, 1.0, (r2 - 0.5) * 0.16));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_pert, 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 deep_water = vec3(0.055, 0.22, 0.34);
	vec3 mid_water = vec3(0.09, 0.32, 0.45);
	vec3 sky_refl = vec3(0.48, 0.68, 0.84);

	vec3 col = mix(deep_water, mid_water, clamp(r1 * 0.9, 0.0, 1.0));
	col = mix(col, sky_refl, clamp(fresnel * 0.68, 0.0, 0.65));
	col += vec3(0.06, 0.10, 0.12) * max(ripple, 0.0);

	ALBEDO = col;
	ROUGHNESS = 0.08 + clamp(abs(ripple) * 0.12, 0.0, 0.15);
	SPECULAR = 0.85;
}
