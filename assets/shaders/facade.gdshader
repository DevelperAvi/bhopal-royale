shader_type spatial;
// Old Bhopal building facade: world-space projection of the baked facade
// tile (tools/make_facades.gd) on walls, aligned so each storey starts at
// ground level; flat concrete on roofs. Vertex colour tints each building
// (merged chunks bake a per-building grey tint into COLOR).

uniform sampler2D facade : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 roof_color : source_color = vec3(0.56, 0.54, 0.50);
uniform float scale = 0.08; // 256 px tile = 12.5 m = 4 storeys x 4 bays

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec3 c;
	if (n.y > 0.7) {
		// Roof slab: concrete with a faint large-scale variation.
		float v = sin(wpos.x * 0.31) * cos(wpos.z * 0.27) * 0.03;
		c = roof_color + vec3(v);
	} else {
		vec2 uv = (n.x > n.z) ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y);
		c = texture(facade, uv * scale).rgb;
	}
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = 0.86;
}
