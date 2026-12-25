class_name MatchSimulator
extends RefCounted

static func simulate_single_ball(state: MatchState, rng: RandomNumberGenerator, difficulty: int = 2) -> Dictionary:
	var inn := state.get_current_innings()
	if inn == null or inn.is_completed or state.phase == MatchState.Phase.COMPLETED:
		return {"done": true}

	# Ensure valid bowler at start of over
	if inn.current_over_events.is_empty():
		if not CricketRulesEngine.can_bowler_bowl(state, inn.current_bowler_id):
			var next_b := CricketAI.choose_ai_bowler(state, rng)
			if next_b != "":
				CricketRulesEngine.set_next_bowler(state, next_b)

	var bat_team := state.get_batting_team()
	var bowl_team := state.get_bowling_team()
	var striker := bat_team.get_player(inn.get_striker_id())
	var bowler := bowl_team.get_player(inn.current_bowler_id)

	var plan := CricketAI.choose_ai_delivery_plan(state, bowler, striker, difficulty, rng)
	var dtype: int = int(plan["delivery_type"])
	var target_pos: Vector3 = plan["target_pos"]
	var speed_mps := (35.0 if bowler == null else bowler.get_nominal_release_speed_mps()) * float(plan["speed_norm"])
	var pitch_params := PitchConditions.get_params(state.pitch_type, state.weather, state.pitch_wear, state.ball_age_overs, state.dew_factor)

	# Build spin/swing from delivery type & bowler attributes
	var swing_x := 0.0
	var spin_turn := 0.0
	var spin_omega := Vector3.ZERO
	var swing_attr := 0.5 if bowler == null else float(bowler.swing) / 99.0
	var spin_attr := 0.5 if bowler == null else float(bowler.spin) / 99.0
	var conv := float(pitch_params["conventional_swing"]) * float(pitch_params["air_swing_mult"])
	var off_sign := 1.0 if (striker == null or striker.batting_hand == PlayerData.Hand.RIGHT) else -1.0

	match dtype:
		CricketAI.DeliveryType.OUTSWING:
			swing_x = 0.55 * swing_attr * conv * off_sign
		CricketAI.DeliveryType.INSWING:
			swing_x = -0.55 * swing_attr * conv * off_sign
		CricketAI.DeliveryType.OFF_BREAK:
			spin_turn = -1.9 * spin_attr * off_sign
			spin_omega = Vector3(0.0, 28.0 * off_sign, 0.0)
		CricketAI.DeliveryType.LEG_BREAK:
			spin_turn = 2.1 * spin_attr * off_sign
			spin_omega = Vector3(0.0, -30.0 * off_sign, 0.0)
		CricketAI.DeliveryType.GOOGLY:
			spin_turn = -1.6 * spin_attr * off_sign
			spin_omega = Vector3(0.0, 22.0 * off_sign, 0.0)
		CricketAI.DeliveryType.DOOSRA:
			spin_turn = 1.4 * spin_attr * off_sign
			spin_omega = Vector3(0.0, -20.0 * off_sign, 0.0)

	var ev := DeliveryEvent.new()
	ev.ball_speed_kmh = speed_mps * 3.6
	ev.pitch_x = target_pos.x
	ev.pitch_z = target_pos.z

	# Wide / No-Ball check
	var acc := 0.65 if bowler == null else float(bowler.bowling_accuracy) / 99.0
	var wide_prob := clampf(0.045 - acc * 0.025, 0.01, 0.06)
	var nb_prob := clampf(0.020 - acc * 0.012, 0.004, 0.025)
	if absf(target_pos.x) > 0.78 or rng.randf() < wide_prob:
		ev.extra_type = DeliveryEvent.ExtraType.WIDE
		ev.shot_name = "Leave"
		var res := CricketRulesEngine.apply_delivery(state, ev)
		return {"event": ev, "result": res}
	if rng.randf() < nb_prob:
		ev.extra_type = DeliveryEvent.ExtraType.NO_BALL

	var release_pos := Vector3(0.32 * (-1.0 if (bowler != null and bowler.is_left_arm_bowler()) else 1.0), 2.04, -9.1)
	var launch_vel := BallPhysicsEngine.solve_delivery_velocity(release_pos, target_pos, speed_mps, swing_x, spin_omega, pitch_params, state.wind_vector)
	var sim := BallPhysicsEngine.BallSimState.new()
	sim.reset_for_delivery(release_pos, launch_vel, spin_omega, swing_x, rng.randf_range(-0.35, 0.35), spin_turn)

	# Step delivery to striker popping crease (z = 9.0)
	for _s in range(180):
		BallPhysicsEngine.step_ball(sim, 1.0 / 120.0, pitch_params, state.wind_vector, false)
		if sim.hit_stumps:
			ev.dismissal_type = DeliveryEvent.DismissalType.BOWLED
			ev.shot_name = "Beaten"
			break
		if sim.pos.z >= 8.95:
			break

	if ev.dismissal_type == DeliveryEvent.DismissalType.NONE:
		# Build fielders & AI shot
		var preset := CricketAI.choose_ai_field_preset(state)
		var raw_field := FieldEngine.get_preset_positions(preset, striker.batting_hand if striker else PlayerData.Hand.RIGHT, 66.0)
		var max_out := state.format.get_max_outside_circle(inn.legal_balls + 1)
		var capped_field := FieldEngine.enforce_powerplay_cap(raw_field, max_out)

		var fielders: Array[Dictionary] = []
		var bowl_xi := bowl_team.get_playing_xi()
		var f_idx := 0
		for p in bowl_xi:
			if p.id == bowl_team.wicketkeeper_id:
				fielders.append({"id": p.id, "player": p, "pos": Vector2(0.0, 12.6), "is_keeper": true})
			elif p.id == inn.current_bowler_id:
				fielders.append({"id": p.id, "player": p, "pos": Vector2(0.0, -8.5), "is_keeper": false})
			elif f_idx < capped_field.size():
				fielders.append({"id": p.id, "player": p, "pos": capped_field[f_idx]["pos"], "is_keeper": false})
				f_idx += 1

		var shot := CricketAI.choose_ai_batting_shot(state, striker, sim.first_bounce_pos, sim.vel, fielders, difficulty, rng)
		ev.shot_name = shot["shot_name"]
		var timing := float(shot["timing"])
		var tech := 0.65 if striker == null else float(striker.batting_technique) / 99.0

		# Contact vs Miss probability based on timing, ball movement & batter technique
		var miss_chance := clampf(0.11 - tech * 0.06 - timing * 0.04 + absf(spin_turn + swing_x) * 0.015, 0.015, 0.14)
		if rng.randf() < miss_chance:
			# Ball misses bat -> check Bowled or LBW or Stumped or Dot!
			if absf(sim.pos.x) <= 0.105 and sim.pos.y <= 0.71 and sim.pos.y >= 0.0:
				ev.dismissal_type = DeliveryEvent.DismissalType.BOWLED
			elif absf(sim.pos.x) <= 0.135 and sim.pos.y <= 0.74:
				var lbw := BallPhysicsEngine.evaluate_lbw_and_hawk_eye(
					sim.first_bounce_pos, sim.pos, sim.vel, sim.spin_omega, sim.seam_deviation, sim.spin_turn_kick,
					sim.has_bounced, pitch_params, state.wind_vector,
					striker.batting_hand if striker else PlayerData.Hand.RIGHT,
					shot["shot_name"] != "LEAVE"
				)
				if lbw["is_out"] and rng.randf() < 0.75:
					ev.dismissal_type = DeliveryEvent.DismissalType.LBW
				elif rng.randf() < 0.28:
					ev.extra_type = DeliveryEvent.ExtraType.LEG_BYE
					ev.extra_runs_completed = 1
			elif shot["foot"] == "FRONT" and bowler != null and bowler.is_spin_bowler() and timing < 0.26 and rng.randf() < 0.20:
				ev.dismissal_type = DeliveryEvent.DismissalType.STUMPED
				ev.fielder_id = bowl_team.wicketkeeper_id
		else:
			var local_hit_x := 0.0 if timing >= 0.34 else rng.randf_range(0.044, 0.053) * (1.0 if rng.randf() > 0.5 else -1.0)
			var impact := BallPhysicsEngine.compute_bat_impact(
				sim.vel, Vector3(local_hit_x, 0.0, 0.0), shot["shot_dir"], float(shot["loft_deg"]),
				float(shot["power_norm"]), timing, striker, bool(shot["is_defensive"])
			)
			sim.pos.y = clampf(sim.pos.y, 0.35, 0.95)
			sim.vel = impact["out_vel"]
			sim.is_edge = bool(impact["is_edge"])
			sim.hit_bat = true
			var fout := FieldEngine.simulate_fielding_outcome(sim, fielders, pitch_params, state.wind_vector, 65.0, 67.0, rng)
			if fout["caught"]:
				ev.dismissal_type = DeliveryEvent.DismissalType.CAUGHT
				ev.fielder_id = fout["catcher_id"]
			elif int(fout["boundary_type"]) == DeliveryEvent.BoundaryType.SIX:
				ev.runs_off_bat = 6
				ev.boundary_type = DeliveryEvent.BoundaryType.SIX
			elif int(fout["boundary_type"]) == DeliveryEvent.BoundaryType.FOUR:
				ev.runs_off_bat = 4
				ev.boundary_type = DeliveryEvent.BoundaryType.FOUR
			else:
				var runs := int(fout["runs_available"])
				if runs > 0 and rng.randf() < float(fout["run_out_risk"]) * 0.14:
					ev.runs_off_bat = runs - 1
					ev.dismissal_type = DeliveryEvent.DismissalType.RUN_OUT
					ev.fielder_id = str(fout["stopped_by_id"])
				else:
					ev.runs_off_bat = runs

	if bowler != null:
		bowler.current_fatigue = minf(1.0, bowler.current_fatigue + 0.008)

	var apply_res := CricketRulesEngine.apply_delivery(state, ev)
	return {"event": ev, "result": apply_res}

static func simulate_over(state: MatchState, rng: RandomNumberGenerator, difficulty: int = 2) -> Array[Dictionary]:
	var logs: Array[Dictionary] = []
	var inn := state.get_current_innings()
	if inn == null or inn.is_completed:
		return logs
	var start_ov := inn.over_history.size()
	var guard := 0
	while state.phase != MatchState.Phase.COMPLETED and not inn.is_completed and inn.over_history.size() == start_ov and guard < 24:
		logs.append(simulate_single_ball(state, rng, difficulty))
		guard += 1
	return logs

static func simulate_innings(state: MatchState, rng: RandomNumberGenerator, difficulty: int = 2) -> void:
	var inn := state.get_current_innings()
	if inn == null:
		return
	var guard := 0
	while not inn.is_completed and state.phase != MatchState.Phase.COMPLETED and guard < 4000:
		simulate_single_ball(state, rng, difficulty)
		guard += 1

static func simulate_full_match(state: MatchState, rng: RandomNumberGenerator, difficulty: int = 2) -> MatchState:
	if state.phase == MatchState.Phase.PRE_TOSS:
		var winner := state.team_a.id if rng.randf() < 0.5 else state.team_b.id
		CricketRulesEngine.start_match(state, winner, rng.randf() < 0.55)

	var guard := 0
	while state.phase != MatchState.Phase.COMPLETED and guard < 8000:
		if state.phase == MatchState.Phase.INNINGS_BREAK:
			var follow_on := CricketRulesEngine.can_enforce_follow_on(state) and rng.randf() < 0.75
			CricketRulesEngine.start_next_innings(state, follow_on)
		else:
			simulate_single_ball(state, rng, difficulty)
			# Test match declaration heuristic if lead > 380 in 3rd innings or score > 520 in 1st
			var inn := state.get_current_innings()
			if state.format.allow_declaration and inn != null and not inn.is_completed:
				if inn.innings_number == 1 and inn.total_runs >= 480:
					CricketRulesEngine.declare_innings(state)
				elif inn.innings_number == 3 and (state.get_team_total_runs(inn.batting_team_id) - state.get_team_total_runs(inn.bowling_team_id)) >= 360:
					CricketRulesEngine.declare_innings(state)
		guard += 1

	if state.phase != MatchState.Phase.COMPLETED and state.format.format_type == MatchFormat.FormatType.TEST:
		CricketRulesEngine.end_test_match_as_draw(state)
	return state
