shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 pitch_base : source_color = vec3(0.50, 0.43, 0.31);
uniform vec3 pitch_wear_col : source_color = vec3(0.36, 0.30, 0.21);
uniform vec3 crack_col : source_color = vec3(0.26, 0.21, 0.15);
uniform float pitch_wear = 0.20;

varying vec3 local_pos;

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
	local_pos = VERTEX;
}

void fragment() {
	vec3 col = pitch_base;
	// Smooth rolled clay loam & subtle roller streaks
	float grain = value_noise(local_pos.xz * 18.0);
	float patch_n = value_noise(local_pos.xz * 3.2);
	float roller_band = smoothstep(0.45, 0.55, sin(local_pos.x * 16.0) * 0.5 + 0.5);
	col *= mix(0.93, 1.06, grain * 0.55 + patch_n * 0.45);
	col *= mix(0.97, 1.03, roller_band);

	// Bowler footmarks (rough patches outside off & leg on popping crease) & good-length scuffs
	float footmark_s = exp(-pow((local_pos.z - 8.6) * 0.85, 2.0) - pow((abs(local_pos.x) - 0.72) * 2.5, 2.0));
	float footmark_b = exp(-pow((local_pos.z + 8.6) * 0.85, 2.0) - pow((abs(local_pos.x) - 0.72) * 2.5, 2.0));
	float good_len_a = exp(-pow((local_pos.z - 4.8) * 0.55, 2.0) - pow((local_pos.x - 0.18) * 2.0, 2.0));
	float good_len_b = exp(-pow((local_pos.z + 4.8) * 0.55, 2.0) - pow((local_pos.x + 0.18) * 2.0, 2.0));
	float wear_mask = clamp((good_len_a + good_len_b + (footmark_s + footmark_b) * 0.85) * (0.26 + pitch_wear * 0.90), 0.0, 0.78);
	col = mix(col, pitch_wear_col, wear_mask);

	// Organic hairline pitch cracks (smoothly blended, never blocky!)
	float crack_n = value_noise(vec2(local_pos.x * 14.0, local_pos.z * 2.8));
	float crack_line = smoothstep(0.84 - pitch_wear * 0.08, 0.92 - pitch_wear * 0.08, crack_n);
	col = mix(col, crack_col, crack_line * (0.18 + pitch_wear * 0.48));

	// Crisp Crease Markings:
	float pop_s = 1.0 - smoothstep(0.018, 0.042, abs(local_pos.z - 8.84));
	float pop_b = 1.0 - smoothstep(0.018, 0.042, abs(local_pos.z + 8.84));
	float bowl_s = (1.0 - smoothstep(0.018, 0.042, abs(local_pos.z - 10.06))) * step(abs(local_pos.x), 1.32);
	float bowl_b = (1.0 - smoothstep(0.018, 0.042, abs(local_pos.z + 10.06))) * step(abs(local_pos.x), 1.32);
	float ret_l = (1.0 - smoothstep(0.018, 0.042, abs(abs(local_pos.x) - 1.32))) * step(8.84, abs(local_pos.z));
	float wide_l = (1.0 - smoothstep(0.014, 0.032, abs(abs(local_pos.x) - 0.89))) * step(8.84, abs(local_pos.z)) * step(abs(local_pos.z), 10.06);

	float line_mask = clamp(pop_s + pop_b + bowl_s + bowl_b + ret_l + wide_l, 0.0, 1.0);
	col = mix(col, vec3(0.92, 0.93, 0.92), line_mask);

	ALBEDO = col;
	ROUGHNESS = 0.90;
	SPECULAR = 0.10;
}
