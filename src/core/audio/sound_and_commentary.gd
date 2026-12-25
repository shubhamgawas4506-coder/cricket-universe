class_name SoundAndCommentary
extends RefCounted

# Procedural offline PCM AudioStreamWAV synthesis + dynamic event commentary

static func generate_bat_crack_wav(intensity: float = 1.0) -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.14
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401

	for i in range(n):
		var t := float(i) / float(sr)
		var env := exp(-t * 48.0) * intensity
		var wood_res := sin(TAU * 620.0 * t) * 0.55 + sin(TAU * 1180.0 * t) * 0.35
		var snap := rng.randf_range(-1.0, 1.0) * exp(-t * 140.0) * 0.7
		var sample := clampf((wood_res + snap) * env * 0.85, -1.0, 1.0)
		var s16 := int(sample * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	return wav

static func generate_stump_rattle_wav() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.28
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8821

	for i in range(n):
		var t := float(i) / float(sr)
		var burst1 := exp(-t * 32.0)
		var burst2 := exp(-maxf(0.0, t - 0.065) * 28.0) if t > 0.065 else 0.0
		var clack := sin(TAU * 860.0 * t) * burst1 + sin(TAU * 1340.0 * t) * burst2
		var noise := rng.randf_range(-0.6, 0.6) * (burst1 + burst2) * 0.45
		var sample := clampf((clack * 0.5 + noise) * 0.85, -1.0, 1.0)
		var s16 := int(sample * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	return wav

static func generate_crowd_cheer_wav(is_big: bool = true) -> AudioStreamWAV:
	var sr := 22050
	var dur := 1.4 if is_big else 0.8
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9912 if is_big else 5512
	var lp := 0.0

	for i in range(n):
		var t := float(i) / float(sr)
		var attack := clampf(t / 0.18, 0.0, 1.0)
		var decay := exp(-maxf(0.0, t - 0.25) * (1.8 if is_big else 3.2))
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.78 + raw * 0.22
		var sample := clampf(lp * attack * decay * (1.6 if is_big else 1.1), -1.0, 1.0)
		var s16 := int(sample * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	return wav

static func generate_ui_click_wav() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.045
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var sample := clampf(sin(TAU * 920.0 * t) * exp(-t * 95.0) * 0.55, -1.0, 1.0)
		var s16 := int(sample * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	return wav

static func generate_commentary_line(
	bowler_name: String,
	striker_name: String,
	delivery_name: String,
	speed_kmh: float,
	event: DeliveryEvent,
	batter_runs_after: int,
	rng: RandomNumberGenerator
) -> String:
	if event.dismissal_type != DeliveryEvent.DismissalType.NONE:
		match event.dismissal_type:
			DeliveryEvent.DismissalType.BOWLED:
				return "CLEAN BOWLED! %s sends the timber flying at %.0f km/h — %s is beaten all ends up!" % [bowler_name, speed_kmh, striker_name]
			DeliveryEvent.DismissalType.CAUGHT:
				return "IN THE AIR AND TAKEN! %s mistimes the %s against %s and has to walk back!" % [striker_name, event.shot_name.to_lower().replace("_", " "), bowler_name]
			DeliveryEvent.DismissalType.LBW:
				return "UP GOES THE FINGER! Plumb in front to that %s from %s — %s is given out LBW!" % [delivery_name.to_lower(), bowler_name, striker_name]
			DeliveryEvent.DismissalType.RUN_OUT:
				return "DIRECT PRESSURE AND RUN OUT! Brilliant fielding catches the batter short of the crease!"
			DeliveryEvent.DismissalType.STUMPED:
				return "LIGHTNING GLOVEWORK! %s steps out to %s and is stumped by a mile!" % [striker_name, bowler_name]
			DeliveryEvent.DismissalType.HIT_WICKET:
				return "OH NO, HIT WICKET! %s loses balance deep in the crease and disturbs the stumps!" % striker_name

	if event.extra_type == DeliveryEvent.ExtraType.WIDE:
		return "Too wide outside off from %s — umpire signals Wide." % bowler_name
	if event.extra_type == DeliveryEvent.ExtraType.NO_BALL:
		return "OVERSTEPPED! No-ball called against %s — FREE HIT coming up next!" % bowler_name

	var shot_pretty := event.shot_name.to_lower().replace("_", " ")
	if event.boundary_type == DeliveryEvent.BoundaryType.SIX:
		var lines := [
			"MASSIVE SIX! %s launches that %s from %s deep into the stands!" % [striker_name, delivery_name.to_lower(), bowler_name],
			"CLEAN STRIKE! %s nails the %s and it sails way over the boundary rope for SIX!" % [striker_name, shot_pretty]
		]
		var line: String = lines[rng.randi() % lines.size()]
		if batter_runs_after >= 50 and batter_runs_after - event.runs_off_bat < 50:
			line += " Raises the bat for a brilliant FIFTY!"
		elif batter_runs_after >= 100 and batter_runs_after - event.runs_off_bat < 100:
			line += " CENTURY! What a phenomenal hundred!"
		return line

	if event.boundary_type == DeliveryEvent.BoundaryType.FOUR:
		var lines := [
			"CRACKING FOUR! %s pierces the gap with a textbook %s!" % [striker_name, shot_pretty],
			"RACING AWAY TO THE ROPE! %s punishes %s's %.0f km/h %s for four!" % [striker_name, bowler_name, speed_kmh, delivery_name.to_lower()]
		]
		var line: String = lines[rng.randi() % lines.size()]
		if batter_runs_after >= 50 and batter_runs_after - event.runs_off_bat < 50:
			line += " Brings up a fluent HALF-CENTURY!"
		return line

	if event.total_runs() == 0:
		return "Dot ball — %s fires a sharp %.0f km/h %s and %s defends solidly." % [bowler_name, speed_kmh, delivery_name.to_lower(), striker_name]

	return "%s pushes into the gap for %d run%s — smart cricket rotating the strike." % [striker_name, event.total_runs(), "" if event.total_runs() == 1 else "s"]
