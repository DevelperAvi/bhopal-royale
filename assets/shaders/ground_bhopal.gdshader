shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Procedural Old Bhopal terrain shader: crisp dual-scale murram earth, dry
// grass patches, and compacted stone grit so close-up ground under the player's
// boots never looks like a blurry low-res tile.

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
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
	vec2 p = wpos.xz;
	// Macro variation (18m-30m), mid dirt variation (3.5m), fine pebble grit (0.35m)
	float macro = noise2(p * 0.045) * 0.65 + noise2(p * 0.11) * 0.35;
	float mid = noise2(p * 0.42);
	float grit = noise2(p * 4.5) * 0.6 + noise2(p * 13.0) * 0.4;

	vec3 murram = vec3(0.50, 0.44, 0.34);     // warm Bhopal sandstone dirt
	vec3 compacted = vec3(0.42, 0.38, 0.32);  // packed bazaar earth
	vec3 dry_grass = vec3(0.32, 0.39, 0.21);  // dry sun-baked grass

	vec3 col = mix(murram, compacted, smoothstep(0.30, 0.72, mid));
	col = mix(col, dry_grass, smoothstep(0.56, 0.80, macro) * 0.82);
	col += (grit - 0.5) * 0.075;

	ALBEDO = col;
	ROUGHNESS = 0.94;
	SPECULAR = 0.08;
}
