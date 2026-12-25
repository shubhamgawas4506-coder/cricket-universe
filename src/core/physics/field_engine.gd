class_name FieldEngine
extends RefCounted

const INNER_CIRCLE_RADIUS := 27.43 # 30 yards

# Coordinates in RHB canonical space:
# Striker stumps at (0, 10.06), Bowler stumps at (0, -10.06)
# +X is Off-side for Right-Hand Batter (Point, Cover, Mid-Off, Slips)
# -X is Leg-side for Right-Hand Batter (Square Leg, Mid-Wicket, Mid-On, Fine Leg)
# +Z is behind striker; -Z is straight down the ground toward bowler
static func get_preset_positions(preset: String, striker_hand: int, boundary_r: float = 65.0) -> Array[Dictionary]:
	var deep := boundary_r - 3.5
	var ring := 23.0
	var inner := 14.0
	var raw: Array[Dictionary] = []

	match preset:
		"ATTACKING_PP":
			raw = [
				{"name": "1st Slip", "pos": Vector2(1.4, 12.2), "deep": false},
				{"name": "Gully", "pos": Vector2(4.8, 11.4), "deep": false},
				{"name": "Point", "pos": Vector2(21.0, 9.8), "deep": false},
				{"name": "Cover", "pos": Vector2(19.5, 0.5), "deep": false},
				{"name": "Mid-Off", "pos": Vector2(9.5, -14.5), "deep": false},
				{"name": "Mid-On", "pos": Vector2(-9.5, -14.5), "deep": false},
				{"name": "Mid-Wicket", "pos": Vector2(-21.0, 1.5), "deep": false},
				{"name": "Fine Leg", "pos": Vector2(-22.0, 44.0), "deep": true},
				{"name": "Third Man", "pos": Vector2(24.0, 44.0), "deep": true}
			]
		"RING_CONTAIN":
			raw = [
				{"name": "Backward Point", "pos": Vector2(22.0, 13.0), "deep": false},
				{"name": "Extra Cover", "pos": Vector2(22.0, -3.5), "deep": false},
				{"name": "Mid-Off", "pos": Vector2(11.0, -16.5), "deep": false},
				{"name": "Mid-On", "pos": Vector2(-11.0, -16.5), "deep": false},
				{"name": "Square Leg", "pos": Vector2(-23.0, 9.5), "deep": false},
				{"name": "Deep Cover", "pos": Vector2(deep * 0.85, -deep * 0.25), "deep": true},
				{"name": "Long-Off", "pos": Vector2(18.0, -deep * 0.86), "deep": true},
				{"name": "Long-On", "pos": Vector2(-18.0, -deep * 0.86), "deep": true},
				{"name": "Deep Mid-Wicket", "pos": Vector2(-deep * 0.84, -deep * 0.20), "deep": true}
			]
		"DEATH_PROTECT":
			raw = [
				{"name": "Short Third", "pos": Vector2(15.0, 21.0), "deep": false},
				{"name": "Point", "pos": Vector2(22.0, 9.0), "deep": false},
				{"name": "Mid-Off", "pos": Vector2(12.0, -14.0), "deep": false},
				{"name": "Mid-On", "pos": Vector2(-12.0, -14.0), "deep": false},
				{"name": "Long-Off", "pos": Vector2(20.0, -deep * 0.85), "deep": true},
				{"name": "Long-On", "pos": Vector2(-20.0, -deep * 0.85), "deep": true},
				{"name": "Deep Cover", "pos": Vector2(deep * 0.88, -deep * 0.15), "deep": true},
				{"name": "Deep Mid-Wicket", "pos": Vector2(-deep * 0.88, -deep * 0.15), "deep": true},
				{"name": "Deep Fine Leg", "pos": Vector2(-deep * 0.55, deep * 0.65), "deep": true}
			]
		"SPIN_TRAP":
			raw = [
				{"name": "Slip", "pos": Vector2(1.2, 11.8), "deep": false},
				{"name": "Short Leg", "pos": Vector2(-2.3, 9.1), "deep": false},
				{"name": "Point", "pos": Vector2(21.0, 9.5), "deep": false},
				{"name": "Cover", "pos": Vector2(21.0, -1.0), "deep": false},
				{"name": "Mid-Off", "pos": Vector2(10.0, -15.0), "deep": false},
				{"name": "Long-On", "pos": Vector2(-18.0, -deep * 0.85), "deep": true},
				{"name": "Deep Mid-Wicket", "pos": Vector2(-deep * 0.86, 0.0), "deep": true},
				{"name": "Deep Square", "pos": Vector2(-deep * 0.85, 16.0), "deep": true},
				{"name": "Deep Cover", "pos": Vector2(deep * 0.86, -12.0), "deep": true}
			]
		"TEST_SLIP_CORDON":
			raw = [
				{"name": "1st Slip", "pos": Vector2(1.1, 12.1), "deep": false},
				{"name": "2nd Slip", "pos": Vector2(2.0, 12.0), "deep": false},
				{"name": "Gully", "pos": Vector2(4.6, 11.2), "deep": false},
				{"name": "Point", "pos": Vector2(inner + 4.0, 9.5), "deep": false},
				{"name": "Cover", "pos": Vector2(ring * 0.85, -1.0), "deep": false},
				{"name": "Mid-Off", "pos": Vector2(8.0, -18.0), "deep": false},
				{"name": "Mid-On", "pos": Vector2(-8.0, -18.0), "deep": false},
				{"name": "Square Leg", "pos": Vector2(-ring * 0.82, 9.5), "deep": false},
				{"name": "Fine Leg", "pos": Vector2(-20.0, 42.0), "deep": true}
			]
		_: # "BALANCED"
			raw = [
				{"name": "1st Slip", "pos": Vector2(1.4, 12.1), "deep": false},
				{"name": "Point", "pos": Vector2(22.0, 9.5), "deep": false},
				{"name": "Cover", "pos": Vector2(21.0, -1.5), "deep": false},
				{"name": "Mid-Off", "pos": Vector2(10.5, -16.0), "deep": false},
				{"name": "Mid-On", "pos": Vector2(-10.5, -16.0), "deep": false},
				{"name": "Square Leg", "pos": Vector2(-22.0, 9.5), "deep": false},
				{"name": "Third Man", "pos": Vector2(28.0, 48.0), "deep": true},
				{"name": "Long-On", "pos": Vector2(-20.0, -deep * 0.84), "deep": true},
				{"name": "Deep Mid-Wicket", "pos": Vector2(-deep * 0.85, -6.0), "deep": true}
			]

	var x_flip := 1.0 if striker_hand == PlayerData.Hand.RIGHT else -1.0
	for item in raw:
		var p: Vector2 = item["pos"]
		item["pos"] = Vector2(p.x * x_flip, p.y)
	return raw

static func count_outside_circle(positions: Array[Dictionary]) -> int:
	var cnt := 0
	for item in positions:
		var p: Vector2 = item["pos"]
		# Distance to nearest stump-line axis along 30-yard oval
		var clamped_z := clampf(p.y, -10.06, 10.06)
		var d := p.distance_to(Vector2(0.0, clamped_z))
		if d > INNER_CIRCLE_RADIUS:
			cnt += 1
	return cnt

static func enforce_powerplay_cap(positions: Array[Dictionary], max_outside: int) -> Array[Dictionary]:
	var out_list := positions.duplicate(true)
	var outside_indices: Array[int] = []
	for i in range(out_list.size()):
		var p: Vector2 = out_list[i]["pos"]
		var clamped_z := clampf(p.y, -10.06, 10.06)
		if p.distance_to(Vector2(0.0, clamped_z)) > INNER_CIRCLE_RADIUS:
			outside_indices.append(i)
	while outside_indices.size() > max_outside:
		var idx: int = outside_indices.pop_back()
		var p: Vector2 = out_list[idx]["pos"]
		var clamped_z := clampf(p.y, -10.06, 10.06)
		var dir := (p - Vector2(0.0, clamped_z)).normalized()
		out_list[idx]["pos"] = Vector2(0.0, clamped_z) + dir * 23.5
		out_list[idx]["deep"] = false
	return out_list

static func simulate_fielding_outcome(
	ball_state: BallPhysicsEngine.BallSimState,
	fielders: Array[Dictionary], # [{id, player, pos: Vector2, is_keeper}]
	pitch_params: Dictionary,
	wind: Vector2,
	boundary_rx: float,
	boundary_rz: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	# Simulates post-bat trajectory up to 7 seconds to resolve catches, boundary 4/6, stops, saves, & run potential!
	var sim := BallPhysicsEngine.BallSimState.new()
	sim.reset_for_delivery(ball_state.pos, ball_state.vel, ball_state.spin_omega, 0.0, 0.0, 0.0)
	sim.has_bounced = false
	sim.hit_bat = true
	sim.is_edge = ball_state.is_edge

	var dt := 1.0 / 60.0
	var elapsed := 0.0
	var bounce_count_after_hit := 0
	var caught := false
	var catcher_id := ""
	var catcher_pos := Vector2.ZERO
	var boundary_type := DeliveryEvent.BoundaryType.NONE
	var stopped_by_id := ""
	var stop_pos := Vector2.ZERO
	var ball_travel_points: PackedVector3Array = PackedVector3Array([sim.pos])

	# Fielder dynamic state
	var f_positions: Array[Vector2] = []
	var f_speeds: Array[float] = []
	for f in fielders:
		f_positions.append(f["pos"])
		var fp: PlayerData = f.get("player", null)
		var spd := 6.3 if fp == null else lerpf(5.4, 7.9, float(fp.fielding) / 99.0)
		f_speeds.append(spd)

	while elapsed < 6.8 and not sim.is_dead:
		var prev_bounces := sim.bounce_count
		BallPhysicsEngine.step_ball(sim, dt, pitch_params, wind, false)
		BallPhysicsEngine.step_ball(sim, dt, pitch_params, wind, false) # 2 steps = 1/60s at 120Hz physics
		elapsed += 1.0 / 60.0
		if sim.bounce_count > prev_bounces:
			bounce_count_after_hit += 1
		ball_travel_points.append(sim.pos)

		var b_xz := Vector2(sim.pos.x, sim.pos.z)
		# Check Boundary Crossing (ellipse (x/rx)^2 + (z/rz)^2 >= 1.0)
		var norm_r := (b_xz.x * b_xz.x) / (boundary_rx * boundary_rx) + (b_xz.y * b_xz.y) / (boundary_rz * boundary_rz)
		if norm_r >= 1.0:
			boundary_type = DeliveryEvent.BoundaryType.SIX if bounce_count_after_hit == 0 else DeliveryEvent.BoundaryType.FOUR
			stop_pos = b_xz
			break

		# Advance fielders toward predicted intercept
		for i in range(fielders.size()):
			var f: Dictionary = fielders[i]
			var is_wk := bool(f.get("is_keeper", false))
			if is_wk and sim.pos.z < 9.5:
				continue
			var fp_pos := f_positions[i]
			var target := b_xz + Vector2(sim.vel.x, sim.vel.z) * 0.25
			var to_t := target - fp_pos
			var dist := to_t.length()
			if dist > 0.05:
				var move := minf(dist, f_speeds[i] * (1.0 / 60.0))
				fp_pos += to_t.normalized() * move
				f_positions[i] = fp_pos

			# Check ball interception
			var dist_ball := fp_pos.distance_to(b_xz)
			var fp_data: PlayerData = f.get("player", null)
			var catch_attr := 0.65 if fp_data == null else float(fp_data.catching) / 99.0
			var field_attr := 0.65 if fp_data == null else float(fp_data.fielding) / 99.0
			var reach := 1.15 if is_wk else lerpf(0.95, 1.45, field_attr)
			var dive_reach := 1.35 if is_wk else lerpf(1.25, 1.85, field_attr)

			# Catch check (aerial before any ground bounce after bat hit)
			if bounce_count_after_hit == 0 and sim.pos.y >= 0.14 and sim.pos.y <= 2.35 and dist_ball <= dive_reach:
				var speed_penalty := clampf((sim.vel.length() - 16.0) / 24.0, 0.0, 0.42)
				var reaction_mult := 0.28 if (elapsed < 0.34 and not is_wk) else 1.0
				var dive_penalty := 0.28 if dist_ball > reach else 0.0
				var edge_boost := 0.18 if (ball_state.is_edge and is_wk) else 0.0
				var catch_prob := clampf((0.46 + catch_attr * 0.42 + edge_boost - speed_penalty - dive_penalty) * reaction_mult, 0.10, 0.94)
				if rng.randf() <= catch_prob:
					caught = true
					catcher_id = str(f.get("id", ""))
					catcher_pos = fp_pos
					stop_pos = b_xz
					break
				else:
					# Dropped / parried!
					sim.vel *= 0.42
					sim.vel.y = 1.2
			# Ground fielding stop check (human reaction delay >= 0.36s on bullet drives)
			elif bounce_count_after_hit >= 1 and elapsed >= 0.36 and sim.pos.y <= 1.20 and dist_ball <= dive_reach * 0.90:
				var stop_prob := clampf(0.66 + field_attr * 0.28 - clampf(sim.vel.length() / 38.0, 0.0, 0.28), 0.30, 0.94)
				if rng.randf() <= stop_prob:
					stopped_by_id = str(f.get("id", ""))
					stop_pos = b_xz
					break
				else:
					# Misfield slows ball slightly
					sim.vel *= 0.72
		if caught or stopped_by_id != "":
			break

	if not caught and boundary_type == DeliveryEvent.BoundaryType.NONE and stopped_by_id == "":
		stop_pos = Vector2(sim.pos.x, sim.pos.z)

	# Estimate realistic runs run between wickets based on stop distance & return throw time
	var runs_available := 0
	var run_out_risk := 0.0
	if not caught and boundary_type == DeliveryEvent.BoundaryType.NONE:
		var throw_dist := stop_pos.distance_to(Vector2(0.0, 10.06))
		var return_time := elapsed + (throw_dist / 24.0) + 0.55
		if throw_dist >= 13.5 or return_time >= 1.95:
			runs_available = 1
		if throw_dist >= 34.0 and return_time >= 3.25:
			runs_available = 2
		if throw_dist >= 52.0 and return_time >= 4.90:
			runs_available = 3
		if stopped_by_id == "" and sim.is_dead and throw_dist >= 14.0:
			runs_available = maxi(runs_available, 1)
		run_out_risk = clampf(0.18 - (return_time - (2.15 if runs_available == 1 else 3.65)) * 0.12, 0.02, 0.25)

	return {
		"caught": caught,
		"catcher_id": catcher_id,
		"catcher_pos": catcher_pos,
		"boundary_type": boundary_type,
		"stopped_by_id": stopped_by_id,
		"stop_pos": stop_pos,
		"elapsed": elapsed,
		"runs_available": runs_available,
		"run_out_risk": run_out_risk,
		"trajectory": ball_travel_points
	}
