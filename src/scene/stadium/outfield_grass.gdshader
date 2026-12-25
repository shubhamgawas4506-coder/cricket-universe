shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 grass_light : source_color = vec3(0.14, 0.45, 0.17);
uniform vec3 grass_dark : source_color = vec3(0.10, 0.36, 0.13);
uniform float boundary_rx = 66.0;
uniform float boundary_rz = 68.0;
uniform float wetness = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Classic radial + mowing strip pattern
	float stripe = step(0.5, fract(world_pos.z * 0.22));
	float radial_stripe = step(0.5, fract(length(world_pos.xz) * 0.11));
	float blend_pat = mix(stripe, radial_stripe, 0.45);
	vec3 col = mix(grass_dark, grass_light, blend_pat);

	// Subtle procedural grass grain
	float grain = fract(sin(dot(floor(world_pos.xz * 7.0), vec2(12.9898, 78.233))) * 43758.5453);
	col *= mix(0.94, 1.06, grain);

	// 30-yard (27.43 m) painted white inner circle oval
	float clamped_z = clamp(world_pos.z, -10.06, 10.06);
	float dist_circle = length(vec2(world_pos.x, world_pos.z - clamped_z));
	float circle_line = 1.0 - smoothstep(0.06, 0.14, abs(dist_circle - 27.43));
	col = mix(col, vec3(0.95, 0.97, 0.95), circle_line * 0.85);

	// Boundary skirt darkening outside rope
	float norm_b = (world_pos.x * world_pos.x) / (boundary_rx * boundary_rx) + (world_pos.z * world_pos.z) / (boundary_rz * boundary_rz);
	if (norm_b > 1.0) {
		col *= 0.72;
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.84, 0.48, wetness);
	SPECULAR = mix(0.18, 0.55, wetness);
}
