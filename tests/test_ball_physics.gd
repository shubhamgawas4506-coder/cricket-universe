class_name TestBallPhysics
extends RefCounted

static func run(t: TestAssert) -> void:
	_test_pitch_bounce_differences(t)
	_test_anti_tunneling_high_speed_swept_collisions(t)
	_test_delivery_aim_solver_and_spin_swing(t)
	_test_bat_impact_outcomes_and_edges(t)
	_test_lbw_hawk_eye_rules(t)

static func _test_pitch_bounce_differences(t: TestAssert) -> void:
	var hard := PitchConditions.get_params("HARD", "CLEAR", 0.0, 0.0, 0.0)
	var damp := PitchConditions.get_params("DAMP", "CLEAR", 0.0, 0.0, 0.0)
	t.ok(float(hard["restitution"]) > float(damp["restitution"]), "Hard pitch restitution > damp pitch")

	var b_hard := BallPhysicsEngine.BallSimState.new()
	b_hard.reset_for_delivery(Vector3(0, 2.0, 0), Vector3(0, -10.0, 25.0), Vector3.ZERO, 0.0, 0.0, 0.0)
	var b_damp := BallPhysicsEngine.BallSimState.new()
	b_damp.reset_for_delivery(Vector3(0, 2.0, 0), Vector3(0, -10.0, 25.0), Vector3.ZERO, 0.0, 0.0, 0.0)

	var max_y_hard := 0.0
	var max_y_damp := 0.0
	for _i in range(60):
		BallPhysicsEngine.step_ball(b_hard, 1.0 / 120.0, hard, Vector2.ZERO, false)
		BallPhysicsEngine.step_ball(b_damp, 1.0 / 120.0, damp, Vector2.ZERO, false)
		if b_hard.has_bounced:
			max_y_hard = maxf(max_y_hard, b_hard.pos.y)
		if b_damp.has_bounced:
			max_y_damp = maxf(max_y_damp, b_damp.pos.y)
	t.ok(max_y_hard > max_y_damp + 0.15, "Hard pitch bounces significantly higher than damp pitch")

static func _test_anti_tunneling_high_speed_swept_collisions(t: TestAssert) -> void:
	# 155 km/h = 43.05 m/s -> moves 0.36m in 1/120s, thicker than a bat (0.068m) or stump (0.038m)!
	var p0 := Vector3(0.0, 0.45, 9.85)
	var p1 := Vector3(0.0, 0.45, 10.25)
	var stump_res := BallPhysicsEngine.sweep_stumps(p0, p1, BallPhysicsEngine.STUMP_Z_STRIKER)
	t.ok(stump_res["hit"], "155 km/h swept collision catches middle stump without tunneling")
	t.eq(int(stump_res["stump_index"]), 1, "Middle stump index is 1")

	var bat_center := Vector3(0.0, 0.50, 9.10)
	var bat_basis := Basis.IDENTITY
	var bat_ext := Vector3(0.054, 0.28, 0.034)
	var bat_res := BallPhysicsEngine.sweep_segment_vs_obb(
		Vector3(0.01, 0.50, 8.85),
		Vector3(0.01, 0.50, 9.35),
		bat_center,
		bat_basis,
		bat_ext
	)
	t.ok(bat_res["hit"], "155 km/h swept collision catches bat blade without tunneling")

static func _test_delivery_aim_solver_and_spin_swing(t: TestAssert) -> void:
	var params := PitchConditions.get_params("DUSTY", "OVERCAST", 0.2, 4.0, 0.0)
	var release := Vector3(0.35, 2.05, -9.1)

	# Yorker aim at z = 8.45
	var yorker_target := Vector3(0.0, 0.036, 8.45)
	var v_yorker := BallPhysicsEngine.solve_delivery_velocity(release, yorker_target, 39.0, 0.0, Vector3.ZERO, params, Vector2.ZERO)
	var b := BallPhysicsEngine.BallSimState.new()
	b.reset_for_delivery(release, v_yorker, Vector3.ZERO, 0.0, 0.0, 0.0)
	for _i in range(120):
		BallPhysicsEngine.step_ball(b, 1.0 / 120.0, params, Vector2.ZERO, false)
		if b.has_bounced:
			break
	t.ok(b.has_bounced, "Yorker pitches before crease")
	t.near(b.first_bounce_pos.z, 8.45, 0.35, "Yorker lands accurately near target z=8.45")

	# Spin turn test on dusty pitch
	var b_spin := BallPhysicsEngine.BallSimState.new()
	b_spin.reset_for_delivery(Vector3(0.0, 1.85, -9.0), Vector3(0.0, -3.5, 22.0), Vector3(0, 35.0, 0), 0.0, 0.0, -2.4)
	for _i in range(100):
		BallPhysicsEngine.step_ball(b_spin, 1.0 / 120.0, params, Vector2.ZERO, false)
	t.ok(b_spin.has_bounced and b_spin.vel.x < -1.5, "Off-spin turns ball laterally off dusty pitch")

static func _test_bat_impact_outcomes_and_edges(t: TestAssert) -> void:
	var batter := PlayerData.new()
	batter.power = 88
	batter.batting_technique = 85

	# Perfect lofted straight drive -> clears 65m+
	var clean := BallPhysicsEngine.compute_bat_impact(
		Vector3(0, -1, 36),
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.0, -1.0),
		34.0,
		1.0,
		0.95,
		batter,
		false
	)
	t.ok(not clean["is_edge"], "Sweet spot perfect hit is not an edge")
	var params := PitchConditions.get_params("FLAT", "CLEAR", 0.0, 5.0, 0.0)
	var b := BallPhysicsEngine.BallSimState.new()
	b.reset_for_delivery(Vector3(0.0, 0.65, 9.0), clean["out_vel"], Vector3.ZERO, 0.0, 0.0, 0.0)
	for _i in range(600):
		BallPhysicsEngine.step_ball(b, 1.0 / 120.0, params, Vector2.ZERO, false)
		if b.has_bounced:
			break
	var carry := Vector2(b.first_bounce_pos.x, b.first_bounce_pos.z).distance_to(Vector2(0.0, 9.0))
	t.ok(carry >= 65.0, "Perfect lofted six carries >= 65m (got %.1fm)" % carry)

	# Mistimed loft pops high & short (< 45m)
	var mistimed := BallPhysicsEngine.compute_bat_impact(
		Vector3(0, -1, 36),
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.0, -1.0),
		34.0,
		1.0,
		0.28,
		batter,
		false
	)
	var b_mis := BallPhysicsEngine.BallSimState.new()
	b_mis.reset_for_delivery(Vector3(0.0, 0.65, 9.0), mistimed["out_vel"], Vector3.ZERO, 0.0, 0.0, 0.0)
	for _i in range(600):
		BallPhysicsEngine.step_ball(b_mis, 1.0 / 120.0, params, Vector2.ZERO, false)
		if b_mis.has_bounced:
			break
	var mis_carry := Vector2(b_mis.first_bounce_pos.x, b_mis.first_bounce_pos.z).distance_to(Vector2(0.0, 9.0))
	t.ok(mis_carry < 45.0, "Mistimed loft drops short for catch (got %.1fm)" % mis_carry)

	# Edge hit
	var edge := BallPhysicsEngine.compute_bat_impact(
		Vector3(0, -1, 36),
		Vector3(0.047, 0.05, 0.0),
		Vector3(0.0, 0.0, -1.0),
		12.0,
		0.8,
		0.7,
		batter,
		false
	)
	t.ok(edge["is_edge"], "Outer blade contact triggers edge deflection")

static func _test_lbw_hawk_eye_rules(t: TestAssert) -> void:
	var params := PitchConditions.get_params("BALANCED", "CLEAR", 0.0, 2.0, 0.0)
	# Pitching outside leg (-0.25 for right-hander) -> NOT OUT even if hitting middle stump!
	var res_leg := BallPhysicsEngine.evaluate_lbw_and_hawk_eye(
		Vector3(-0.25, 0.036, 4.5),
		Vector3(0.0, 0.45, 8.9),
		Vector3(0.0, 0.3, 32.0),
		Vector3.ZERO,
		0.0,
		0.0,
		true,
		params,
		Vector2.ZERO,
		PlayerData.Hand.RIGHT,
		true
	)
	t.eq(res_leg["pitch_zone"], "OUTSIDE_LEG", "Detected pitching outside leg")
	t.ok(not res_leg["is_out"], "LBW cannot be out when pitching outside leg")

	# Pitching in line, hitting pad in line, projecting onto middle stump -> OUT!
	var res_out := BallPhysicsEngine.evaluate_lbw_and_hawk_eye(
		Vector3(0.01, 0.036, 5.2),
		Vector3(0.01, 0.42, 8.9),
		Vector3(0.0, 0.1, 32.0),
		Vector3.ZERO,
		0.0,
		0.0,
		true,
		params,
		Vector2.ZERO,
		PlayerData.Hand.RIGHT,
		true
	)
	t.eq(res_out["pitch_zone"], "IN_LINE", "Pitching in line")
	t.eq(res_out["impact_zone"], "IN_LINE", "Impact in line")
	t.ok(res_out["hitting_stumps"], "Hawk-Eye predicts hitting stumps")
	t.ok(res_out["is_out"], "Valid LBW returns OUT")
