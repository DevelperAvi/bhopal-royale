shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Painted Old Bhopal shop signboard atlas shader (4x4 tiles).
// COLOR.r carries tile index / 15.0 from MultiMesh instance colors.

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	if (UV.x < 0.0) {
		ALBEDO = vec3(0.14, 0.14, 0.16);
		ROUGHNESS = 0.65;
		METALLIC = 0.25;
	} else {
		float idx = floor(clamp(COLOR.r, 0.0, 1.0) * 15.0 + 0.5);
		float cx = mod(idx, 4.0);
		float cy = floor(idx / 4.0);
		vec2 cell_uv = (vec2(cx, cy) + clamp(UV, vec2(0.005), vec2(0.995))) * 0.25;
		vec3 tex = texture(atlas, cell_uv).rgb;
		ALBEDO = tex;
		ROUGHNESS = 0.45;
		EMISSION = tex * 0.12;
	}
}
