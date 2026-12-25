class_name PitchConditions
extends RefCounted

static func get_params(pitch_type: String, weather: String, pitch_wear: float, ball_age_overs: float, dew_factor: float) -> Dictionary:
	var restitution := 0.70
	var pitch_friction := 0.24
	var seam_factor := 1.00
	var spin_grip := 1.00
	var outfield_drag := 3.10
	var air_swing_mult := 1.00

	match pitch_type:
		"FLAT":
			restitution = 0.73
			pitch_friction = 0.20
			seam_factor = 0.55
			spin_grip = 0.70
			outfield_drag = 2.65
		"GREEN":
			restitution = 0.74
			pitch_friction = 0.19
			seam_factor = 1.45
			spin_grip = 0.75
			outfield_drag = 3.30
		"DUSTY":
			restitution = 0.62
			pitch_friction = 0.36
			seam_factor = 0.85
			spin_grip = 1.55
			outfield_drag = 2.95
		"HARD":
			restitution = 0.79
			pitch_friction = 0.22
			seam_factor = 0.95
			spin_grip = 0.95
			outfield_drag = 2.55
		"DAMP":
			restitution = 0.56
			pitch_friction = 0.38
			seam_factor = 1.20
			spin_grip = 0.85
			outfield_drag = 4.20

	match weather:
		"OVERCAST":
			air_swing_mult = 1.38
		"HUMID":
			air_swing_mult = 1.25
		"WINDY":
			air_swing_mult = 1.18
		"LIGHT_RAIN":
			air_swing_mult = 1.30
			outfield_drag += 0.90
			pitch_friction += 0.06

	# Wear increases spin turn and bounce variance
	spin_grip *= (1.0 + pitch_wear * 0.45)
	seam_factor *= (1.0 + pitch_wear * 0.25)
	restitution -= pitch_wear * 0.05

	# Dew makes ball skid & reduces spin grip slightly
	if dew_factor > 0.0:
		pitch_friction -= dew_factor * 0.07
		spin_grip *= (1.0 - dew_factor * 0.25)
		outfield_drag += dew_factor * 0.45

	# Ball age: new ball swings conventionally (0..18 ov), old ball (>28 ov) can reverse swing
	var conventional_swing := clampf(1.15 - (ball_age_overs / 28.0), 0.15, 1.15)
	var reverse_swing := clampf((ball_age_overs - 26.0) / 18.0, 0.0, 1.1)

	return {
		"restitution": clampf(restitution, 0.45, 0.86),
		"pitch_friction": clampf(pitch_friction, 0.10, 0.50),
		"seam_factor": seam_factor,
		"spin_grip": spin_grip,
		"outfield_drag": outfield_drag,
		"air_swing_mult": air_swing_mult,
		"conventional_swing": conventional_swing,
		"reverse_swing": reverse_swing
	}
