shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 pitch_base : source_color = vec3(0.64, 0.55, 0.40);
uniform vec3 pitch_wear_col : source_color = vec3(0.45, 0.37, 0.27);
uniform float pitch_wear = 0.15;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 col = pitch_base;
	// Subtle rolled clay mottling
	float n = fract(sin(dot(floor(local_pos.xz * 12.0), vec2(41.1, 289.7))) * 19384.2);
	col = mix(col, col * 0.90, n * 0.35);

	// Bowler footmarks & good-length wear patches
	float good_len_a = exp(-pow((local_pos.z - 5.2) * 0.65, 2.0) - pow((local_pos.x - 0.22) * 2.2, 2.0));
	float good_len_b = exp(-pow((local_pos.z + 5.2) * 0.65, 2.0) - pow((local_pos.x + 0.22) * 2.2, 2.0));
	float wear_mask = clamp((good_len_a + good_len_b) * (0.35 + pitch_wear * 0.95), 0.0, 0.85);
	col = mix(col, pitch_wear_col, wear_mask);

	// White Crease Lines:
	// Popping crease z = +/-8.84 (extends across full pitch)
	float pop_s = 1.0 - smoothstep(0.02, 0.05, abs(local_pos.z - 8.84));
	float pop_b = 1.0 - smoothstep(0.02, 0.05, abs(local_pos.z + 8.84));
	// Bowling crease z = +/-10.06 (within return creases |x| <= 1.32)
	float bowl_s = (1.0 - smoothstep(0.02, 0.05, abs(local_pos.z - 10.06))) * step(abs(local_pos.x), 1.32);
	float bowl_b = (1.0 - smoothstep(0.02, 0.05, abs(local_pos.z + 10.06))) * step(abs(local_pos.x), 1.32);
	// Return creases |x| = 1.32 (for |z| >= 8.84)
	float ret_l = (1.0 - smoothstep(0.02, 0.05, abs(abs(local_pos.x) - 1.32))) * step(8.84, abs(local_pos.z));
	// Wide guidelines |x| = 0.89 between popping and bowling creases
	float wide_l = (1.0 - smoothstep(0.015, 0.035, abs(abs(local_pos.x) - 0.89))) * step(8.84, abs(local_pos.z)) * step(abs(local_pos.z), 10.06);

	float line_mask = clamp(pop_s + pop_b + bowl_s + bowl_b + ret_l + wide_l, 0.0, 1.0);
	col = mix(col, vec3(0.96, 0.96, 0.96), line_mask);

	ALBEDO = col;
	ROUGHNESS = 0.88;
}
