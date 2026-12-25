class_name BallPhysicsEngine
extends RefCounted

const BALL_MASS := 0.156 # kg (5.5 oz)
const BALL_RADIUS := 0.036 # m
const BALL_AREA := PI * BALL_RADIUS * BALL_RADIUS
const GRAVITY := -9.81
const AIR_DENSITY := 1.225

const STUMP_Z_STRIKER := 10.06
const STUMP_Z_BOWLER := -10.06
const STUMP_HALF_SPAN := 0.1143 # total width 22.86 cm -> half = 0.1143m
const STUMP_HEIGHT := 0.711
const STUMP_RADIUS := 0.019
const STUMP_X_POSITIONS := [-0.095, 0.0, 0.095]

const PITCH_HALF_WIDTH := 1.525
const PITCH_HALF_LENGTH := 11.28

class BallSimState extends RefCounted:
	var pos: Vector3 = Vector3.ZERO
	var prev_pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var spin_omega: Vector3 = Vector3.ZERO # rad/s
	var swing_force_x: float = 0.0 # N lateral aero force pre-bounce
	var seam_deviation: float = 0.0 # m/s lateral kick on first bounce
	var spin_turn_kick: float = 0.0 # m/s lateral turn on bounce
	var has_bounced: bool = false
	var bounce_count: int = 0
	var first_bounce_pos: Vector3 = Vector3.ZERO
	var hit_bat: bool = false
	var hit_pad: bool = false
	var hit_stumps: bool = false
	var hit_stump_index: int = -1
	var hit_bowler_stumps: bool = false
	var pad_impact_pos: Vector3 = Vector3.ZERO
	var pad_impact_vel: Vector3 = Vector3.ZERO
	var bat_impact_pos: Vector3 = Vector3.ZERO
	var is_edge: bool = false
	var is_aerial: bool = false
	var max_height: float = 0.0
	var flight_distance: float = 0.0
	var is_dead: bool = false
	var trajectory: PackedVector3Array = PackedVector3Array()

	func reset_for_delivery(start_pos: Vector3, start_vel: Vector3, p_spin: Vector3, p_swing_x: float, p_seam: float, p_spin_turn: float) -> void:
		pos = start_pos
		prev_pos = start_pos
		vel = start_vel
		spin_omega = p_spin
		swing_force_x = p_swing_x
		seam_deviation = p_seam
		spin_turn_kick = p_spin_turn
		has_bounced = false
		bounce_count = 0
		first_bounce_pos = Vector3.ZERO
		hit_bat = false
		hit_pad = false
		hit_stumps = false
		hit_stump_index = -1
		hit_bowler_stumps = false
		pad_impact_pos = Vector3.ZERO
		pad_impact_vel = Vector3.ZERO
		bat_impact_pos = Vector3.ZERO
		is_edge = false
		is_aerial = true
		max_height = start_pos.y
		flight_distance = 0.0
		is_dead = false
		trajectory = PackedVector3Array([start_pos])

static func step_ball(b: BallSimState, dt: float, pitch_params: Dictionary, wind: Vector2, record_trail: bool = true) -> void:
	if b.is_dead:
		return
	var substeps := 2
	var h := dt / float(substeps)
	var wind_3d := Vector3(wind.x, 0.0, wind.y)
	var cd := 0.48

	for _s in range(substeps):
		b.prev_pos = b.pos
		var v_rel := b.vel - wind_3d
		var speed := v_rel.length()

		# Aerodynamic Drag
		var accel := Vector3(0.0, GRAVITY, 0.0)
		if speed > 0.001:
			var drag_mag := 0.5 * AIR_DENSITY * cd * BALL_AREA * speed * speed / BALL_MASS
			accel -= (v_rel / speed) * drag_mag

		# Swing & Magnus Forces (primarily before bat hit or during aerial shot)
		if not b.has_bounced and not b.hit_bat:
			accel.x += b.swing_force_x / BALL_MASS
		if b.spin_omega.length_squared() > 0.01 and speed > 1.0:
			# Magnus coefficient calibrated for cricket spin drift & dip
			var magnus_k := 0.00042
			var magnus := b.spin_omega.cross(v_rel) * (magnus_k / BALL_MASS)
			accel += magnus

		# Semi-implicit Euler integration
		b.vel += accel * h
		b.pos += b.vel * h
		b.max_height = maxf(b.max_height, b.pos.y)

		# Ground / Pitch collision
		if b.pos.y <= BALL_RADIUS and b.vel.y < 0.0:
			_resolve_ground_bounce(b, pitch_params)

		# Outfield rolling friction when sliding on grass
		if b.pos.y <= BALL_RADIUS + 0.006 and absf(b.vel.y) < 0.45:
			var on_pitch := absf(b.pos.x) <= PITCH_HALF_WIDTH and absf(b.pos.z) <= PITCH_HALF_LENGTH
			var roll_decel := 1.4 if on_pitch else float(pitch_params.get("outfield_drag", 3.1))
			var horiz := Vector2(b.vel.x, b.vel.z)
			var h_spd := horiz.length()
			if h_spd > 0.05:
				var new_spd := maxf(0.0, h_spd - roll_decel * h)
				horiz = horiz.normalized() * new_spd
				b.vel.x = horiz.x
				b.vel.z = horiz.y
				b.is_aerial = false
			else:
				b.vel.x = 0.0
				b.vel.z = 0.0
				b.vel.y = 0.0
				b.is_dead = true

		# Continuous Stumps check (only if not dead)
		if not b.hit_stumps:
			var stump_hit := sweep_stumps(b.prev_pos, b.pos, STUMP_Z_STRIKER)
			if stump_hit["hit"]:
				b.hit_stumps = true
				b.hit_stump_index = int(stump_hit["stump_index"])
				b.vel = b.vel.bounce(stump_hit["normal"]) * 0.42
				b.pos = stump_hit["pos"] + stump_hit["normal"] * 0.02

	if record_trail and (b.trajectory.is_empty() or b.trajectory[b.trajectory.size() - 1].distance_squared_to(b.pos) > 0.025):
		b.trajectory.append(b.pos)

static func _resolve_ground_bounce(b: BallSimState, pitch_params: Dictionary) -> void:
	b.pos.y = BALL_RADIUS
	var on_pitch := absf(b.pos.x) <= PITCH_HALF_WIDTH and absf(b.pos.z) <= PITCH_HALF_LENGTH
	var restitution := float(pitch_params.get("restitution", 0.70)) if on_pitch else 0.50
	var friction := float(pitch_params.get("pitch_friction", 0.24)) if on_pitch else 0.45

	var impact_vy := -b.vel.y
	if impact_vy < 0.55:
		b.vel.y = 0.0
	else:
		b.vel.y = impact_vy * restitution

	# Pace slowdown on bounce
	b.vel.z *= (1.0 - friction * 0.26)
	b.vel.x *= (1.0 - friction * 0.18)

	if not b.has_bounced:
		b.has_bounced = true
		b.first_bounce_pos = b.pos
		if on_pitch:
			var seam_mult := float(pitch_params.get("seam_factor", 1.0))
			var spin_mult := float(pitch_params.get("spin_grip", 1.0))
			b.vel.x += b.seam_deviation * seam_mult + b.spin_turn_kick * spin_mult
			# Spin rotation imparts slight kick forward/back depending on topspin/backspin
			b.vel.z += clampf(b.spin_omega.x * 0.015 * spin_mult, -1.5, 1.5)
	b.bounce_count += 1
	b.is_aerial = false

static func sweep_stumps(p0: Vector3, p1: Vector3, stumps_z: float) -> Dictionary:
	var best_t := 2.0
	var best_idx := -1
	var best_pos := Vector3.ZERO
	var best_norm := Vector3.FORWARD
	var combined_r := STUMP_RADIUS + BALL_RADIUS

	for idx in range(STUMP_X_POSITIONS.size()):
		var cx := float(STUMP_X_POSITIONS[idx])
		var res := sweep_segment_vs_vertical_cylinder(p0, p1, Vector2(cx, stumps_z), 0.0, STUMP_HEIGHT + 0.02, combined_r)
		if res["hit"] and float(res["t"]) < best_t:
			best_t = float(res["t"])
			best_idx = idx
			best_pos = res["pos"]
			best_norm = res["normal"]

	return {
		"hit": best_idx >= 0,
		"t": best_t,
		"stump_index": best_idx,
		"pos": best_pos,
		"normal": best_norm
	}

static func sweep_segment_vs_vertical_cylinder(p0: Vector3, p1: Vector3, center_xz: Vector2, y_min: float, y_max: float, radius: float) -> Dictionary:
	var d := p1 - p0
	var f_x := p0.x - center_xz.x
	var f_z := p0.z - center_xz.y
	var a := d.x * d.x + d.z * d.z
	var b := 2.0 * (f_x * d.x + f_z * d.z)
	var c := f_x * f_x + f_z * f_z - radius * radius

	if c <= 0.0 and p0.y >= y_min and p0.y <= y_max:
		var n0 := Vector3(f_x, 0.0, f_z)
		if n0.length_squared() < 1e-6:
			n0 = Vector3.BACK
		return {"hit": true, "t": 0.0, "pos": p0, "normal": n0.normalized()}

	if a < 1e-9:
		return {"hit": false}

	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return {"hit": false}

	var sqrt_disc := sqrt(disc)
	var t := (-b - sqrt_disc) / (2.0 * a)
	if t < 0.0 or t > 1.0:
		t = (-b + sqrt_disc) / (2.0 * a)
		if t < 0.0 or t > 1.0:
			return {"hit": false}

	var hit_p := p0 + d * t
	if hit_p.y < y_min or hit_p.y > y_max:
		return {"hit": false}

	var norm := Vector3(hit_p.x - center_xz.x, 0.0, hit_p.z - center_xz.y).normalized()
	return {"hit": true, "t": t, "pos": hit_p, "normal": norm}

static func sweep_segment_vs_obb(p0: Vector3, p1: Vector3, box_center: Vector3, box_basis: Basis, half_extents: Vector3, inflate_radius: float = BALL_RADIUS) -> Dictionary:
	# Transform segment into OBB local frame
	var inv := box_basis.transposed()
	var lp0 := inv * (p0 - box_center)
	var lp1 := inv * (p1 - box_center)
	var ld := lp1 - lp0
	var ext := half_extents + Vector3(inflate_radius, inflate_radius, inflate_radius)

	var t_min := 0.0
	var t_max := 1.0
	var hit_axis := -1
	var hit_sign := 1.0

	for axis in range(3):
		var o := lp0[axis]
		var dir := ld[axis]
		var e := ext[axis]
		if absf(dir) < 1e-8:
			if o < -e or o > e:
				return {"hit": false}
		else:
			var t1 := (-e - o) / dir
			var t2 := (e - o) / dir
			var s := -1.0
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
				s = 1.0
			if t1 > t_min:
				t_min = t1
				hit_axis = axis
				hit_sign = s
			if t2 < t_max:
				t_max = t2
			if t_min > t_max:
				return {"hit": false}

	if t_min < 0.0 or t_min > 1.0:
		return {"hit": false}

	var local_hit := lp0 + ld * t_min
	var local_norm := Vector3.ZERO
	if hit_axis >= 0:
		local_norm[hit_axis] = hit_sign
	else:
		local_norm = Vector3(0.0, 0.0, -1.0)
	var world_pos := box_center + box_basis * local_hit
	var world_norm := (box_basis * local_norm).normalized()

	return {
		"hit": true,
		"t": t_min,
		"pos": world_pos,
		"normal": world_norm,
		"local_hit": local_hit
	}

static func compute_bat_impact(
	ball_vel: Vector3,
	local_hit: Vector3,
	shot_dir_world: Vector3,
	loft_deg: float,
	shot_power_norm: float,
	timing_quality: float, # 0.0 (terrible) .. 1.0 (perfect)
	batter: PlayerData,
	is_defensive: bool,
	foot_matched: bool = true
) -> Dictionary:
	# Bat half width ~0.058m; sweet spot |local_x| <= 0.040m
	var abs_x := absf(local_hit.x)
	var edge_threshold := 0.043 if foot_matched else 0.035
	var is_edge := abs_x > edge_threshold or timing_quality < 0.19

	if is_edge:
		# Edge deflection toward slips/gully/keeper (outside edge) or fine-leg/pads (inside edge)
		var side_sign := 1.0 if local_hit.x >= 0.0 else -1.0
		var edge_speed := clampf(ball_vel.length() * (0.45 + timing_quality * 0.22), 7.0, 23.5)
		var elev := randf_range(0.14, 0.36) if loft_deg > 16.0 else randf_range(0.06, 0.22)
		var edge_dir := Vector3(side_sign * 0.62, elev, 0.70).normalized()
		return {
			"out_vel": edge_dir * edge_speed,
			"is_edge": true,
			"quality": "EDGE"
		}

	var dir_xz := Vector3(shot_dir_world.x, 0.0, shot_dir_world.z)
	if dir_xz.length_squared() < 0.001:
		dir_xz = Vector3(0.0, 0.0, -1.0)
	dir_xz = dir_xz.normalized()

	var pwr_attr := float(batter.power) / 99.0 if batter != null else 0.68
	var tech_attr := float(batter.batting_technique) / 99.0 if batter != null else 0.68

	if is_defensive:
		var def_speed := lerpf(2.8, 6.4, timing_quality)
		var def_dir := (dir_xz + Vector3(0.0, -0.22, 0.0)).normalized()
		return {
			"out_vel": def_dir * def_speed,
			"is_edge": false,
			"quality": "DEFENSIVE"
		}

	# Sweet-spot degradation from toe/shoulder or mismatched footwork
	var y_penalty := clampf(1.0 - maxf(0.0, absf(local_hit.y) - 0.16) * 1.2, 0.62, 1.0)
	var foot_mult := 1.0 if foot_matched else 0.84
	var eff_timing := clampf(timing_quality * y_penalty * foot_mult, 0.18, 1.0)

	# Calibrated exit speed: crisp drives race 19-27 m/s, lofted sixes carry 68-94 m (26-34.5 m/s)
	var max_exit_speed := lerpf(24.5, 34.8, pwr_attr * 0.70 + tech_attr * 0.30)
	var exit_speed := max_exit_speed * lerpf(0.42, 1.0, eff_timing) * lerpf(0.58, 1.0, shot_power_norm)

	# Mistimed lofted shots pop up shorter in the air for catching opportunities
	var actual_loft_deg := loft_deg
	if loft_deg > 18.0 and eff_timing < 0.50:
		actual_loft_deg = lerpf(56.0, 36.0, eff_timing / 0.50)
		exit_speed *= 0.64

	var loft_rad := deg_to_rad(clampf(actual_loft_deg, -6.0, 66.0))
	var launch_dir := (dir_xz * cos(loft_rad) + Vector3.UP * sin(loft_rad)).normalized()
	var quality_label := "GOOD"
	if eff_timing >= 0.82:
		quality_label = "PERFECT"
	elif eff_timing < 0.45:
		quality_label = "EARLY / LATE"

	return {
		"out_vel": launch_dir * exit_speed,
		"is_edge": false,
		"quality": quality_label
	}

static func solve_delivery_velocity(
	release_pos: Vector3,
	target_pitch_pos: Vector3,
	speed_mps: float,
	swing_force_x: float,
	spin_omega: Vector3,
	pitch_params: Dictionary,
	wind: Vector2
) -> Vector3:
	# Analytical initial guess compensating for gravity drop over flight time
	var dx := target_pitch_pos.x - release_pos.x
	var dz := target_pitch_pos.z - release_pos.z
	var horiz_dist := maxf(1.0, sqrt(dx * dx + dz * dz))
	var t_est := horiz_dist / maxf(10.0, speed_mps * 0.94)
	var dy := (BALL_RADIUS - release_pos.y)
	var vy_guess := (dy - 0.5 * GRAVITY * t_est * t_est) / t_est
	var horiz_speed := sqrt(maxf(25.0, speed_mps * speed_mps - vy_guess * vy_guess))
	var horiz_dir := Vector2(dx, dz).normalized()
	var aim_vel := Vector3(horiz_dir.x * horiz_speed, vy_guess, horiz_dir.y * horiz_speed).normalized() * speed_mps

	for _iter in range(6):
		var test := BallSimState.new()
		test.reset_for_delivery(release_pos, aim_vel, spin_omega, swing_force_x, 0.0, 0.0)
		var steps := 0
		while not test.has_bounced and steps < 240:
			step_ball(test, 1.0 / 120.0, pitch_params, wind, false)
			steps += 1
		if not test.has_bounced:
			break
		var err_x := target_pitch_pos.x - test.first_bounce_pos.x
		var err_z := target_pitch_pos.z - test.first_bounce_pos.z
		if absf(err_x) < 0.02 and absf(err_z) < 0.05:
			break
		# Adjust horizontal lateral velocity and vertical launch angle
		var forward_sign := 1.0 if dz >= 0.0 else -1.0
		var range_err := err_z * forward_sign # >0 means ball bounced too short, raise vy!
		var pitch_adjust := clampf(range_err * 0.085, -0.35, 0.35)
		var lateral_adjust := clampf(err_x * 1.4, -3.0, 3.0)
		var new_dir := Vector3(
			aim_vel.x + lateral_adjust,
			aim_vel.y + pitch_adjust * speed_mps * 0.14,
			aim_vel.z
		).normalized()
		aim_vel = new_dir * speed_mps

	return aim_vel

static func evaluate_lbw_and_hawk_eye(
	first_bounce_pos: Vector3,
	impact_pos: Vector3,
	impact_vel: Vector3,
	spin_omega: Vector3,
	seam_dev: float,
	spin_turn: float,
	has_bounced_before_impact: bool,
	pitch_params: Dictionary,
	wind: Vector2,
	striker_hand: int,
	shot_offered: bool
) -> Dictionary:
	# Evaluate Pitching Zone (relative to stumps x in [-0.1143, 0.1143])
	var off_sign := 1.0 if striker_hand == PlayerData.Hand.RIGHT else -1.0 # +X is off-side for RHB when looking from bowler
	var pitch_zone := "IN_LINE"
	if first_bounce_pos.x * off_sign > STUMP_HALF_SPAN:
		pitch_zone = "OUTSIDE_OFF"
	elif first_bounce_pos.x * off_sign < -STUMP_HALF_SPAN:
		pitch_zone = "OUTSIDE_LEG"

	var impact_zone := "IN_LINE"
	if impact_pos.x * off_sign > STUMP_HALF_SPAN:
		impact_zone = "OUTSIDE_OFF"
	elif impact_pos.x * off_sign < -STUMP_HALF_SPAN:
		impact_zone = "OUTSIDE_LEG"

	# Project Hawk-Eye path forward from pad impact to striker stumps (z = +10.06)
	var sim := BallSimState.new()
	sim.reset_for_delivery(impact_pos, impact_vel, spin_omega, 0.0, seam_dev, spin_turn)
	sim.has_bounced = has_bounced_before_impact
	sim.first_bounce_pos = first_bounce_pos

	var predicted := PackedVector3Array([impact_pos])
	var hitting := false
	var umpires_call := false
	var stump_pred_pos := Vector3.ZERO

	for _i in range(120):
		step_ball(sim, 1.0 / 120.0, pitch_params, wind, false)
		predicted.append(sim.pos)
		if sim.hit_stumps:
			hitting = true
			stump_pred_pos = sim.pos
			break
		if sim.pos.z >= STUMP_Z_STRIKER + 0.35 or sim.is_dead:
			break

	# Check Umpire's call margin (half ball radius overlap on outer edge)
	if not hitting and absf(sim.pos.x) <= STUMP_HALF_SPAN + BALL_RADIUS * 0.5 and sim.pos.y <= STUMP_HEIGHT + BALL_RADIUS * 0.5 and sim.pos.y >= 0.0:
		umpires_call = true

	var is_out := false
	if pitch_zone != "OUTSIDE_LEG" and hitting:
		if impact_zone == "IN_LINE" or (impact_zone == "OUTSIDE_OFF" and not shot_offered):
			is_out = true

	return {
		"is_out": is_out,
		"pitch_zone": pitch_zone,
		"impact_zone": impact_zone,
		"hitting_stumps": hitting,
		"umpires_call": umpires_call,
		"stump_pred_pos": stump_pred_pos,
		"predicted_path": predicted
	}
