shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 grass_light : source_color = vec3(0.16, 0.42, 0.14);
uniform vec3 grass_dark : source_color = vec3(0.12, 0.34, 0.11);
uniform vec3 apron_col : source_color = vec3(0.09, 0.25, 0.09);
uniform float boundary_rx = 66.0;
uniform float boundary_rz = 68.0;
uniform float wetness = 0.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Authentic cross-cut stadium mowing stripes (longitudinal + subtle cross-mow)
	float band_z = smoothstep(0.42, 0.58, fract(world_pos.z * 0.14));
	float band_x = smoothstep(0.42, 0.58, fract(world_pos.x * 0.14));
	float stripe = mix(band_z, band_x, 0.25);
	vec3 col = mix(grass_dark, grass_light, stripe);

	// Natural organic grass mottling & fine blade grain
	float macro_var = value_noise(world_pos.xz * 0.14);
	float blade_grain = value_noise(world_pos.xz * 3.8);
	col *= mix(0.93, 1.06, macro_var * 0.65 + blade_grain * 0.35);

	// Subtle bowler run-up turf wear at both ends of the pitch
	float runup_n = exp(-pow(world_pos.x * 1.4, 2.0) - pow((abs(world_pos.z) - 14.5) * 0.28, 2.0));
	col = mix(col, vec3(0.30, 0.34, 0.18), runup_n * 0.38);

	// 30-yard (27.43 m) painted white inner circle oval
	float clamped_z = clamp(world_pos.z, -10.06, 10.06);
	float dist_circle = length(vec2(world_pos.x, world_pos.z - clamped_z));
	float circle_line = 1.0 - smoothstep(0.04, 0.11, abs(dist_circle - 27.43));
	col = mix(col, vec3(0.90, 0.92, 0.90), circle_line * 0.85);

	// Outer apron darkening outside boundary rope
	float norm_b = (world_pos.x * world_pos.x) / (boundary_rx * boundary_rx) + (world_pos.z * world_pos.z) / (boundary_rz * boundary_rz);
	float apron_mask = smoothstep(0.99, 1.04, norm_b);
	col = mix(col, apron_col, apron_mask);

	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.45, wetness);
	SPECULAR = mix(0.14, 0.48, wetness);
}
