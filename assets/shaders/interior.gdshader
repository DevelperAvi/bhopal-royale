shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Old Bhopal interior room shader: plaster texture, painted dado wainscoting,
// timber baseboard/cornice trim, and subtle corner/floor ambient occlusion.

varying vec3 wpos;
varying vec3 lpos;
varying vec3 wnorm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	lpos = VERTEX;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float fl_y = mod(max(lpos.y, 0.0), 3.4);
	float grain = noise2(wpos.xz * 4.0 + wpos.y * 2.5) * 0.05;
	vec3 upper_plaster = vec3(0.87, 0.83, 0.75) + vec3(grain);
	vec3 wainscot = vec3(0.45, 0.54, 0.48) + vec3(grain * 0.7);
	vec3 trim = vec3(0.32, 0.21, 0.13);

	vec3 col = upper_plaster;
	if (abs(wnorm.y) > 0.7) {
		// Ceiling soffit: soft white-cream limewash
		col = vec3(0.88, 0.87, 0.83) + vec3(grain * 0.5);
	} else {
		if (fl_y < 0.14) {
			col = trim; // dark timber skirting board
		} else if (fl_y < 0.96) {
			col = wainscot;
		} else if (fl_y < 1.02) {
			col = trim * 1.15; // dado rail molding
		}
		// Subtle floor/ceiling AO gradient
		float ao = smoothstep(0.0, 0.35, fl_y) * smoothstep(3.25, 2.85, fl_y);
		col *= mix(0.82, 1.0, ao);
	}
	ALBEDO = col;
	ROUGHNESS = 0.88;
}
