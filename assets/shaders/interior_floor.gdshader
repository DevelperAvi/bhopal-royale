shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Old Bhopal indoor Kota-stone / patterned floor tile shader (60cm x 60cm tiles).

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 tile = wpos.xz / 0.60;
	vec2 id = floor(tile);
	vec2 f = fract(tile);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float grout = 1.0 - smoothstep(0.02, 0.055, edge);
	float tone = hash21(id);
	vec3 stone_a = vec3(0.56, 0.51, 0.44);
	vec3 stone_b = vec3(0.49, 0.45, 0.39);
	vec3 col = mix(stone_a, stone_b, tone);
	col = mix(col, vec3(0.28, 0.25, 0.21), grout * 0.72);
	ALBEDO = col;
	ROUGHNESS = mix(0.68, 0.92, grout);
}
