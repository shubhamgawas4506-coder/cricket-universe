class_name SoundAndCommentary
extends RefCounted

# Procedural offline PCM AudioStreamWAV synthesis, audio bus routing & dynamic event commentary

static func ensure_audio_buses() -> void:
	var required := ["Music", "SFX", "Crowd", "Commentary"]
	for bus_name in required:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)

static func apply_audio_volumes(settings: Dictionary) -> void:
	ensure_audio_buses()
	var master_v := clampf(float(settings.get("master_volume", 0.85)), 0.0, 1.0)
	var music_v := clampf(float(settings.get("music_volume", 0.55)), 0.0, 1.0)
	var sfx_v := clampf(float(settings.get("sfx_volume", 0.90)), 0.0, 1.0)
	var crowd_v := clampf(float(settings.get("crowd_volume", settings.get("ambience_volume", 0.72))), 0.0, 1.0)
	var comm_v := clampf(float(settings.get("commentary_volume", 0.85)), 0.0, 1.0)
	if not bool(settings.get("commentary_enabled", true)):
		comm_v = 0.0

	_set_bus_vol("Master", master_v)
	_set_bus_vol("Music", music_v)
	_set_bus_vol("SFX", sfx_v)
	_set_bus_vol("Crowd", crowd_v)
	_set_bus_vol("Commentary", comm_v)

static func _set_bus_vol(bus_name: String, lin: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, lin <= 0.005)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, lin)))

static func _make_wav(samples: PackedFloat32Array, sr: int = 22050, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s16 := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav

static func generate_bat_crack_wav(intensity: float = 1.0) -> AudioStreamWAV:
	return generate_bat_impact_wav("SWEET", intensity)

static func generate_bat_impact_wav(kind: String = "SWEET", intensity: float = 1.0) -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.16
	var n := int(sr * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401 + kind.length() * 97
	var freq_a := 620.0
	var freq_b := 1180.0
	var decay_rate := 48.0
	if kind == "LOFT":
		freq_a = 480.0; freq_b = 980.0; decay_rate = 34.0
	elif kind == "EDGE":
		freq_a = 1520.0; freq_b = 2460.0; decay_rate = 82.0
	elif kind == "DEFEND":
		freq_a = 380.0; freq_b = 710.0; decay_rate = 68.0
	for i in range(n):
		var t := float(i) / float(sr)
		var env := exp(-t * decay_rate) * intensity
		var wood := sin(TAU * freq_a * t) * 0.52 + sin(TAU * freq_b * t) * 0.34
		var snap := rng.randf_range(-1.0, 1.0) * exp(-t * 145.0) * 0.72
		buf[i] = (wood + snap) * env * 0.85
	return _make_wav(buf, sr)

static func generate_stump_rattle_wav() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.28
	var n := int(sr * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8821
	for i in range(n):
		var t := float(i) / float(sr)
		var burst1 := exp(-t * 32.0)
		var burst2 := exp(-maxf(0.0, t - 0.065) * 28.0) if t > 0.065 else 0.0
		var clack := sin(TAU * 860.0 * t) * burst1 + sin(TAU * 1340.0 * t) * burst2
		var noise := rng.randf_range(-0.6, 0.6) * (burst1 + burst2) * 0.45
		buf[i] = (clack * 0.5 + noise) * 0.85
	return _make_wav(buf, sr)

static func generate_catch_glove_wav() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.11)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6712
	for i in range(n):
		var t := float(i) / float(sr)
		var thump := sin(TAU * 210.0 * t) * exp(-t * 58.0) * 0.68
		var leather := rng.randf_range(-0.5, 0.5) * exp(-t * 85.0) * 0.42
		buf[i] = thump + leather
	return _make_wav(buf, sr)

static func generate_footsteps_turf_wav() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.26)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2309
	for i in range(n):
		var t := float(i) / float(sr)
		var step1 := exp(-t * 45.0)
		var step2 := exp(-maxf(0.0, t - 0.13) * 45.0) if t > 0.13 else 0.0
		buf[i] = rng.randf_range(-0.4, 0.4) * (step1 + step2) * 0.55
	return _make_wav(buf, sr)

static func generate_umpire_call_wav(is_out: bool = false) -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.24)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var f0 := 520.0 if is_out else 440.0
	var f1 := 780.0 if is_out else 554.0
	for i in range(n):
		var t := float(i) / float(sr)
		var tone := sin(TAU * (f0 if t < 0.10 else f1) * t)
		var env := sin(minf(1.0, t / 0.24) * PI) * 0.45
		buf[i] = tone * env
	return _make_wav(buf, sr)

static func generate_crowd_cheer_wav(is_big: bool = true) -> AudioStreamWAV:
	var sr := 22050
	var dur := 1.4 if is_big else 0.8
	var n := int(sr * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9912 if is_big else 5512
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(sr)
		var attack := clampf(t / 0.18, 0.0, 1.0)
		var decay := exp(-maxf(0.0, t - 0.25) * (1.8 if is_big else 3.2))
		lp = lp * 0.78 + rng.randf_range(-1.0, 1.0) * 0.22
		buf[i] = lp * attack * decay * (1.6 if is_big else 1.1)
	return _make_wav(buf, sr)

static func generate_crowd_bed_loop_wav() -> AudioStreamWAV:
	var sr := 16000
	var n := sr * 2
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31415
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(sr)
		var swell := 0.85 + 0.15 * sin(TAU * 0.5 * t)
		lp = lp * 0.90 + rng.randf_range(-1.0, 1.0) * 0.10
		buf[i] = lp * swell * 0.35
	return _make_wav(buf, sr, true)

static func generate_menu_music_loop_wav() -> AudioStreamWAV:
	var sr := 16000
	var dur := 4.0
	var n := int(sr * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var freqs := [110.0, 138.59, 164.81, 220.0]
	for i in range(n):
		var t := float(i) / float(sr)
		var bar := int(t) % 4
		var base_f: float = freqs[bar]
		var pad := sin(TAU * base_f * t) * 0.22 + sin(TAU * base_f * 1.5 * t) * 0.14
		var pulse := (0.5 + 0.5 * sin(TAU * 2.0 * t)) * sin(TAU * base_f * 2.0 * t) * 0.12
		var sub_env := sin(fposmod(t, 1.0) * PI)
		buf[i] = (pad + pulse * sub_env) * 0.55
	return _make_wav(buf, sr, true)

static func generate_ui_click_wav() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.045)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		buf[i] = sin(TAU * 920.0 * t) * exp(-t * 95.0) * 0.55
	return _make_wav(buf, sr)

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
