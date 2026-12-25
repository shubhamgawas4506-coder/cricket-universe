class_name CricketAI
extends RefCounted

enum Difficulty { BEGINNER = 0, AMATEUR = 1, PROFESSIONAL = 2, EXPERT = 3, LEGENDARY = 4 }

enum DeliveryType {
	FAST_STRAIGHT,
	OUTSWING,
	INSWING,
	YORKER,
	BOUNCER,
	SLOWER_CUTTER,
	OFF_BREAK,
	ARM_BALL,
	DOOSRA,
	LEG_BREAK,
	GOOGLY,
	TOP_SPINNER
}

static func delivery_name(dtype: int) -> String:
	match dtype:
		DeliveryType.FAST_STRAIGHT: return "Fast Straight"
		DeliveryType.OUTSWING: return "Outswinger"
		DeliveryType.INSWING: return "Inswinger"
		DeliveryType.YORKER: return "Yorker"
		DeliveryType.BOUNCER: return "Bouncer"
		DeliveryType.SLOWER_CUTTER: return "Slower Ball"
		DeliveryType.OFF_BREAK: return "Off Break"
		DeliveryType.ARM_BALL: return "Arm Ball"
		DeliveryType.DOOSRA: return "Doosra"
		DeliveryType.LEG_BREAK: return "Leg Break"
		DeliveryType.GOOGLY: return "Googly"
		DeliveryType.TOP_SPINNER: return "Top Spinner"
	return "Standard"

static func get_available_deliveries(bowler: PlayerData) -> Array[int]:
	if bowler == null or bowler.is_pace_bowler():
		return [
			DeliveryType.FAST_STRAIGHT,
			DeliveryType.OUTSWING,
			DeliveryType.INSWING,
			DeliveryType.YORKER,
			DeliveryType.BOUNCER,
			DeliveryType.SLOWER_CUTTER
		]
	if bowler.bowling_style in [PlayerData.BowlingStyle.RIGHT_ARM_OFF_SPIN, PlayerData.BowlingStyle.LEFT_ARM_ORTHODOX]:
		return [
			DeliveryType.OFF_BREAK,
			DeliveryType.ARM_BALL,
			DeliveryType.TOP_SPINNER,
			DeliveryType.DOOSRA
		]
	return [
		DeliveryType.LEG_BREAK,
		DeliveryType.GOOGLY,
		DeliveryType.TOP_SPINNER,
		DeliveryType.ARM_BALL
	]

static func choose_ai_bowler(state: MatchState, rng: RandomNumberGenerator) -> String:
	var avail := CricketRulesEngine.get_available_bowlers(state)
	if avail.is_empty():
		return ""
	var inn := state.get_current_innings()
	var overs_done := float(inn.legal_balls) / float(state.format.balls_per_over)
	var max_ov := float(state.format.max_overs_per_innings)
	var is_death := max_ov > 0.0 and overs_done >= max_ov * 0.72
	var is_pp := state.format.get_active_powerplay_label(inn.legal_balls + 1) != ""
	var dusty := state.pitch_type == "DUSTY"

	var best_id := avail[0].id
	var best_score := -999.0
	for b in avail:
		var s := float(b.get_bowling_overall())
		s -= b.current_fatigue * 22.0
		if is_pp and b.is_pace_bowler():
			s += 12.0 + float(b.swing) * 0.12
		elif is_death and b.is_pace_bowler():
			s += 10.0 + float(b.variations) * 0.14
		elif not is_pp and b.is_spin_bowler():
			s += 8.0 + (14.0 if dusty else 0.0)
		s += rng.randf_range(-4.0, 4.0)
		if s > best_score:
			best_score = s
			best_id = b.id
	return best_id

static func choose_ai_field_preset(state: MatchState) -> String:
	var inn := state.get_current_innings()
	if inn == null:
		return "BALANCED"
	if state.format.format_type == MatchFormat.FormatType.TEST and inn.wickets < 5:
		return "TEST_SLIP_CORDON"
	var pp := state.format.get_active_powerplay_label(inn.legal_balls + 1)
	if pp == "P1":
		return "ATTACKING_PP"
	var max_balls := state.format.max_balls_per_innings
	if max_balls > 0 and inn.legal_balls >= int(max_balls * 0.75):
		return "DEATH_PROTECT"
	var bowl_team := state.get_bowling_team()
	if bowl_team != null:
		var bowler := bowl_team.get_player(inn.current_bowler_id)
		if bowler != null and bowler.is_spin_bowler():
			return "SPIN_TRAP"
	return "RING_CONTAIN"

static func choose_ai_delivery_plan(state: MatchState, bowler: PlayerData, striker: PlayerData, difficulty: int, rng: RandomNumberGenerator) -> Dictionary:
	var inn := state.get_current_innings()
	var options := get_available_deliveries(bowler)
	var dtype: int = options[rng.randi() % options.size()]
	var off_sign := 1.0 if (striker == null or striker.batting_hand == PlayerData.Hand.RIGHT) else -1.0

	var max_balls := state.format.max_balls_per_innings
	var is_death := max_balls > 0 and inn.legal_balls >= int(max_balls * 0.75)

	if bowler != null and bowler.is_pace_bowler():
		var r := rng.randf()
		if is_death:
			if r < 0.42: dtype = DeliveryType.YORKER
			elif r < 0.70: dtype = DeliveryType.SLOWER_CUTTER
			else: dtype = DeliveryType.BOUNCER
		elif state.pitch_type == "GREEN" or state.weather == "OVERCAST":
			if r < 0.36: dtype = DeliveryType.OUTSWING
			elif r < 0.66: dtype = DeliveryType.INSWING
			elif r < 0.85: dtype = DeliveryType.FAST_STRAIGHT
			else: dtype = DeliveryType.BOUNCER
		else:
			if r < 0.30: dtype = DeliveryType.FAST_STRAIGHT
			elif r < 0.52: dtype = DeliveryType.OUTSWING
			elif r < 0.72: dtype = DeliveryType.INSWING
			elif r < 0.86: dtype = DeliveryType.BOUNCER
			else: dtype = DeliveryType.YORKER
	elif bowler != null and bowler.is_spin_bowler():
		var r := rng.randf()
		if r < 0.52:
			dtype = options[0] # Stock off-break / leg-break
		elif r < 0.74:
			dtype = options[1]
		elif r < 0.90:
			dtype = options[2]
		else:
			dtype = options[mini(3, options.size() - 1)]

	# Target pitch coordinates (z in [-1.5 .. 9.0], x in [-0.55 .. 0.55])
	var target_z := rng.randf_range(3.8, 6.2) # Good length default
	var target_x := off_sign * rng.randf_range(0.08, 0.28) # Off-stump corridor

	match dtype:
		DeliveryType.YORKER:
			target_z = rng.randf_range(8.1, 8.75)
			target_x = off_sign * rng.randf_range(-0.08, 0.16)
		DeliveryType.BOUNCER:
			target_z = rng.randf_range(-0.4, 1.8)
			target_x = off_sign * rng.randf_range(-0.06, 0.18)
		DeliveryType.SLOWER_CUTTER:
			target_z = rng.randf_range(3.2, 5.4)
			target_x = off_sign * rng.randf_range(0.15, 0.35)
		DeliveryType.OUTSWING:
			target_z = rng.randf_range(5.4, 7.2)
			target_x = off_sign * rng.randf_range(-0.04, 0.14)
		DeliveryType.INSWING:
			target_z = rng.randf_range(5.6, 7.4)
			target_x = off_sign * rng.randf_range(0.18, 0.36)

	# Difficulty scatter (lower difficulty bowls more hittable bad balls!)
	var acc := 0.65 if bowler == null else float(bowler.bowling_accuracy) / 99.0
	var diff_table: Array[float] = [1.85, 1.40, 1.00, 0.72, 0.52]
	var diff_mult: float = diff_table[clampi(difficulty, 0, 4)]
	var fatigue_pen := 0.0 if bowler == null else bowler.current_fatigue * 0.28
	var scatter_x: float = lerpf(0.28, 0.06, acc) * diff_mult + fatigue_pen * 0.15
	var scatter_z: float = lerpf(1.4, 0.32, acc) * diff_mult + fatigue_pen * 0.5

	target_x += rng.randf_range(-scatter_x, scatter_x)
	target_z = clampf(target_z + rng.randf_range(-scatter_z, scatter_z), -1.5, 9.2)

	var speed_norm := 0.92 if dtype != DeliveryType.SLOWER_CUTTER else 0.74
	if difficulty <= 1:
		speed_norm *= 0.90

	return {
		"delivery_type": dtype,
		"target_pos": Vector3(target_x, BallPhysicsEngine.BALL_RADIUS, target_z),
		"speed_norm": speed_norm
	}

static func choose_ai_batting_shot(
	state: MatchState,
	striker: PlayerData,
	ball_bounce_pos: Vector3,
	ball_vel_at_crease: Vector3,
	fielders: Array[Dictionary],
	difficulty: int,
	rng: RandomNumberGenerator
) -> Dictionary:
	var inn := state.get_current_innings()
	var off_sign := 1.0 if (striker == null or striker.batting_hand == PlayerData.Hand.RIGHT) else -1.0
	var line_x := ball_bounce_pos.x * off_sign # >0 outside off, <0 leg side
	var length_z := ball_bounce_pos.z # >6.8 full/yorker, 3.5..6.8 good, <3.5 short

	# Context pressure
	var aggression := 0.60 if striker == null else float(striker.aggression) / 99.0
	var composure := 0.65 if striker == null else float(striker.composure) / 99.0
	var tech := 0.65 if striker == null else float(striker.batting_technique) / 99.0
	var timing_attr := 0.65 if striker == null else float(striker.shot_timing) / 99.0

	var urgency := 0.45
	if state.format.format_type == MatchFormat.FormatType.TEST:
		urgency = 0.22
	elif inn.target_runs > 0:
		var rrr := inn.get_required_run_rate(state.format)
		if rrr > 11.0: urgency = 0.92
		elif rrr > 8.5: urgency = 0.75
		elif rrr < 5.0: urgency = 0.40
	elif state.format.max_overs_per_innings > 0:
		var prog := float(inn.legal_balls) / float(maxi(1, state.format.max_balls_per_innings))
		urgency = lerpf(0.45, 0.85, prog)

	if inn.is_free_hit:
		urgency = 0.96
	if inn.wickets >= 7 and state.format.format_type != MatchFormat.FormatType.FIVE_OVER:
		urgency *= 0.72

	var attack_prob := clampf(urgency * 0.60 + aggression * 0.35 - (1.0 - composure) * 0.08, 0.20, 0.94)
	var loft_rate := 0.24 if state.format.format_type != MatchFormat.FormatType.TEST else 0.06
	if inn.is_free_hit:
		loft_rate = 0.68
	var is_loft := rng.randf() < (attack_prob * loft_rate)
	var is_defensive := (not is_loft) and (rng.randf() > attack_prob)

	# Footwork & Shot selection from ball pitch
	var foot := "FRONT" if length_z >= 4.2 else "BACK"
	var shot_name := "STRAIGHT_DRIVE"
	var shot_dir := Vector3(0.0, 0.0, -1.0)
	var loft_deg := 3.0

	if is_defensive and length_z > 3.6 and absf(line_x) < 0.22:
		shot_name = "DEFENSIVE"
		shot_dir = Vector3(0.15 * off_sign, 0.0, -1.0).normalized()
		loft_deg = 0.0
	elif length_z < 3.4:
		# Short ball -> Pull / Hook / Cut!
		foot = "BACK"
		if line_x > 0.12:
			shot_name = "CUT"
			shot_dir = Vector3(0.92 * off_sign, 0.0, rng.randf_range(0.05, 0.35)).normalized()
			loft_deg = 26.0 if is_loft else 3.5
		else:
			shot_name = "HOOK" if ball_vel_at_crease.y > 0.5 else "PULL"
			shot_dir = Vector3(-0.88 * off_sign, 0.0, rng.randf_range(-0.48, -0.18)).normalized()
			loft_deg = 31.0 if is_loft else 4.5
	elif line_x > 0.15:
		# Outside off -> Cover drive / Lofted extra cover / Square drive
		shot_name = "LOFTED_COVER" if is_loft else "COVER_DRIVE"
		shot_dir = Vector3(rng.randf_range(0.55, 0.85) * off_sign, 0.0, rng.randf_range(-0.78, -0.45)).normalized()
		loft_deg = 33.0 if is_loft else 3.0
	elif line_x < -0.10:
		# On pads / leg side -> Flick / Leg Glance / Sweep
		if absf(ball_vel_at_crease.z) < 28.0 and length_z > 5.0 and rng.randf() < 0.45:
			shot_name = "SWEEP"
			shot_dir = Vector3(-0.92 * off_sign, 0.0, rng.randf_range(-0.08, 0.26)).normalized()
			loft_deg = 29.0 if is_loft else 2.5
		else:
			shot_name = "FLICK"
			shot_dir = Vector3(rng.randf_range(-0.82, -0.52) * off_sign, 0.0, rng.randf_range(-0.82, -0.48)).normalized()
			loft_deg = 32.0 if is_loft else 3.0
	else:
		# Straight / middle stump -> Straight Drive / On Drive / Lofted Straight
		shot_name = "LOFTED_STRAIGHT" if is_loft else "STRAIGHT_DRIVE"
		shot_dir = Vector3(rng.randf_range(-0.34, 0.34), 0.0, -0.94).normalized()
		loft_deg = 34.0 if is_loft else 2.5

	# Timing quality depends on difficulty + player skill
	var diff_bases: Array[float] = [0.54, 0.64, 0.75, 0.84, 0.91]
	var diff_base: float = diff_bases[clampi(difficulty, 0, 4)]
	var skill_mean: float = clampf(diff_base * 0.68 + (timing_attr * 0.20 + tech * 0.12), 0.34, 0.97)
	var timing := clampf(rng.randfn(skill_mean, 0.14), 0.18, 0.99)
	var power_norm := clampf(0.50 + attack_prob * 0.50, 0.40, 1.0)

	return {
		"shot_name": shot_name,
		"foot": foot,
		"shot_dir": shot_dir,
		"loft_deg": loft_deg,
		"power_norm": power_norm,
		"timing": timing,
		"is_defensive": is_defensive
	}
