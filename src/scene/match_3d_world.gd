class_name Match3DWorld
extends Node3D

signal delivery_resolved(summary: Dictionary)
signal state_updated(match_state: MatchState)
signal match_completed(match_state: MatchState)
signal replay_finished()
signal drs_completed(drs_result: Dictionary)
signal bowler_selection_required(available_bowlers: Array[PlayerData])

enum LivePhase {
	IDLE,
	AIM_BOWLING,
	BOWLER_RUNUP,
	BALL_IN_FLIGHT,
	BALL_IN_OUTFIELD,
	POST_DELIVERY,
	SLOMO_REPLAY,
	DRS_REVIEW
}

var match_state: MatchState
var stadium_data: Dictionary = {}
var user_controls_team_id: String = ""
var is_practice_mode: bool = false
var practice_kind: String = "BATTING" # BATTING, BOWLING, FIELDING
var manual_fielding_enabled: bool = false
var graphics_preset: int = 2
var commentary_enabled: bool = true

var stadium: CricketStadium3D
var ball_3d: CricketBall3D
var cam_rig: CricketCameraRig
var striker_3d: CricketPlayer3D
var non_striker_3d: CricketPlayer3D
var bowler_3d: CricketPlayer3D
var keeper_3d: CricketPlayer3D
var umpire_3d: CricketPlayer3D
var fielder_3ds: Array[CricketPlayer3D] = []
var fielder_slots: Array[Dictionary] = [] # [{id, player, pos: Vector2, is_keeper}]

# Audio players
var sfx_bat: AudioStreamPlayer
var sfx_stump: AudioStreamPlayer
var sfx_crowd: AudioStreamPlayer
var sfx_catch: AudioStreamPlayer
var sfx_footsteps: AudioStreamPlayer
var sfx_umpire: AudioStreamPlayer
var sfx_crowd_bed: AudioStreamPlayer
var wav_bat_sweet: AudioStreamWAV
var wav_bat_loft: AudioStreamWAV
var wav_bat_edge: AudioStreamWAV
var wav_bat_defend: AudioStreamWAV

var live_phase: int = LivePhase.IDLE
var sim_ball: BallPhysicsEngine.BallSimState = BallPhysicsEngine.BallSimState.new()
var physics_accum: float = 0.0
var phase_timer: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Current delivery planning & input
var planned_delivery_type: int = CricketAI.DeliveryType.FAST_STRAIGHT
var planned_target_pos: Vector3 = Vector3(0.15, 0.036, 5.2)
var planned_speed_norm: float = 0.90
var user_swing_triggered: bool = false
var user_shot_foot: String = "FRONT"
var user_shot_loft: bool = false
var user_shot_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var user_shot_name: String = "STRAIGHT_DRIVE"
var user_shot_timing: float = 0.75
var bat_checked_this_ball: bool = false
var pad_checked_this_ball: bool = false

# Outfield & Running tracking
var outfield_bounce_count: int = 0
var outfield_stop_timer: float = 0.0
var active_runs_taken: int = 0
var user_running_requested: bool = false
var run_progress: float = 0.0 # 0..1 per run
var ball_caught_in_air: bool = false
var ball_boundary_type: int = DeliveryEvent.BoundaryType.NONE
var fielder_interceptor_idx: int = -1
var pending_event: DeliveryEvent = null

# Replay & DRS buffers
var replay_frames: Array[Vector3] = []
var replay_cursor: float = 0.0
var last_lbw_eval: Dictionary = {}
var last_can_drs: bool = false
var drs_timer: float = 0.0

var _built: bool = false

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _built:
		return
	_built = true
	rng.randomize()
	stadium = CricketStadium3D.new()
	add_child(stadium)
	ball_3d = CricketBall3D.new()
	add_child(ball_3d)
	cam_rig = CricketCameraRig.new()
	add_child(cam_rig)

	striker_3d = CricketPlayer3D.new()
	non_striker_3d = CricketPlayer3D.new()
	bowler_3d = CricketPlayer3D.new()
	keeper_3d = CricketPlayer3D.new()
	umpire_3d = CricketPlayer3D.new()
	for p in [striker_3d, non_striker_3d, bowler_3d, keeper_3d, umpire_3d]:
		add_child(p)

	for _i in range(9):
		var f3d := CricketPlayer3D.new()
		add_child(f3d)
		fielder_3ds.append(f3d)

	_setup_audio()

func _setup_audio() -> void:
	SoundAndCommentary.ensure_audio_buses()
	wav_bat_sweet = SoundAndCommentary.generate_bat_impact_wav("SWEET", 1.0)
	wav_bat_loft = SoundAndCommentary.generate_bat_impact_wav("LOFT", 1.0)
	wav_bat_edge = SoundAndCommentary.generate_bat_impact_wav("EDGE", 1.0)
	wav_bat_defend = SoundAndCommentary.generate_bat_impact_wav("DEFEND", 0.9)

	sfx_bat = AudioStreamPlayer.new()
	sfx_bat.stream = wav_bat_sweet
	sfx_bat.bus = "SFX"
	add_child(sfx_bat)

	sfx_stump = AudioStreamPlayer.new()
	sfx_stump.stream = SoundAndCommentary.generate_stump_rattle_wav()
	sfx_stump.bus = "SFX"
	add_child(sfx_stump)

	sfx_crowd = AudioStreamPlayer.new()
	sfx_crowd.stream = SoundAndCommentary.generate_crowd_cheer_wav(true)
	sfx_crowd.bus = "Crowd"
	add_child(sfx_crowd)

	sfx_catch = AudioStreamPlayer.new()
	sfx_catch.stream = SoundAndCommentary.generate_catch_glove_wav()
	sfx_catch.bus = "SFX"
	add_child(sfx_catch)

	sfx_footsteps = AudioStreamPlayer.new()
	sfx_footsteps.stream = SoundAndCommentary.generate_footsteps_turf_wav()
	sfx_footsteps.bus = "SFX"
	add_child(sfx_footsteps)

	sfx_umpire = AudioStreamPlayer.new()
	sfx_umpire.stream = SoundAndCommentary.generate_umpire_call_wav(false)
	sfx_umpire.bus = "Commentary"
	add_child(sfx_umpire)

	sfx_crowd_bed = AudioStreamPlayer.new()
	sfx_crowd_bed.stream = SoundAndCommentary.generate_crowd_bed_loop_wav()
	sfx_crowd_bed.bus = "Crowd"
	sfx_crowd_bed.volume_db = -8.0
	sfx_crowd_bed.autoplay = true
	add_child(sfx_crowd_bed)

var preferred_batting_cam: int = CricketCameraRig.CamMode.BAT_FRONT_FACING
var bowler_over_wicket: bool = true
var consecutive_wickets: int = 0
var partnership_runs: int = 0
var partnership_balls: int = 0

func start_match_view(
	p_state: MatchState,
	p_stadium: Dictionary,
	p_user_team_id: String,
	p_graphics: int = 2,
	p_practice: bool = false,
	p_practice_kind: String = "BATTING",
	p_play_intro: bool = false
) -> void:
	_ensure_initialized()
	match_state = p_state
	stadium_data = p_stadium
	user_controls_team_id = p_user_team_id
	graphics_preset = p_graphics
	is_practice_mode = p_practice
	practice_kind = p_practice_kind
	consecutive_wickets = 0
	partnership_runs = 0
	partnership_balls = 0

	stadium.configure_match(
		stadium_data,
		match_state.pitch_type,
		match_state.time_of_day,
		match_state.format.ball_color,
		match_state.weather,
		match_state.pitch_wear,
		graphics_preset
	)
	ball_3d.set_ball_color(match_state.format.ball_color)
	_sync_players_and_field()
	if p_play_intro:
		live_phase = LivePhase.IDLE
		cam_rig.snap_to_mode(CricketCameraRig.CamMode.CINEMATIC_FLYOVER)
	else:
		prepare_next_ball()

func set_graphics_preset(preset: int) -> void:
	graphics_preset = preset
	if stadium != null:
		stadium.apply_graphics_preset(preset)

func set_camera_mode(cam_mode: int) -> void:
	if cam_rig == null:
		return
	if cam_mode in CricketCameraRig.BATTING_CAMERA_MODES:
		preferred_batting_cam = cam_mode
		cam_rig.preferred_batting_mode = cam_mode
	cam_rig.set_mode(cam_mode)

func set_camera_preference(cam_name: String) -> void:
	if cam_rig == null:
		return
	match cam_name:
		"BAT_FRONT_FACING", "FRONT_BATTER":
			set_camera_mode(CricketCameraRig.CamMode.BAT_FRONT_FACING)
		"BAT_BEHIND", "BATSMAN", "BEHIND_BATTER":
			set_camera_mode(CricketCameraRig.CamMode.BAT_BEHIND)
		"SIDE_LEFT":
			set_camera_mode(CricketCameraRig.CamMode.SIDE_LEFT)
		"SIDE_RIGHT":
			set_camera_mode(CricketCameraRig.CamMode.SIDE_RIGHT)
		"BOWLER", "BOWLER_CAM":
			set_camera_mode(CricketCameraRig.CamMode.BOWLER_CAM)
		_:
			set_camera_mode(CricketCameraRig.CamMode.BROADCAST)

func set_camera_adjustments(h: float, d: float, z: float) -> void:
	if cam_rig != null:
		cam_rig.set_user_adjustments(h, d, z)

func is_user_batting() -> bool:
	if is_practice_mode:
		return practice_kind == "BATTING" or practice_kind == "FIELDING"
	var inn := match_state.get_current_innings()
	if inn == null:
		return true
	return inn.batting_team_id == user_controls_team_id

func is_user_bowling() -> bool:
	if is_practice_mode:
		return practice_kind == "BOWLING"
	var inn := match_state.get_current_innings()
	if inn == null:
		return false
	return inn.bowling_team_id == user_controls_team_id

func _sync_players_and_field() -> void:
	var inn := match_state.get_current_innings()
	if inn == null:
		return
	var bat_team := match_state.get_batting_team()
	var bowl_team := match_state.get_bowling_team()
	var is_whites := match_state.format.format_type == MatchFormat.FormatType.TEST

	var striker := bat_team.get_player(inn.get_striker_id())
	var non_striker := bat_team.get_player(inn.get_non_striker_id())
	var bowler := bowl_team.get_player(inn.current_bowler_id)
	var keeper := bowl_team.get_player(bowl_team.wicketkeeper_id)

	striker_3d.configure(striker, bat_team, CricketPlayer3D.EquipMode.BATTER, is_whites)
	var hand_sign := -1.0 if (striker != null and striker.batting_hand == PlayerData.Hand.LEFT) else 1.0
	striker_3d.position = Vector3(-0.34 * hand_sign, 0.0, 9.02)
	striker_3d.rotation_degrees = Vector3(0.0, 0.0, 0.0)

	non_striker_3d.configure(non_striker, bat_team, CricketPlayer3D.EquipMode.BATTER, is_whites)
	var ns_side := 1.18 if (bowler != null and bowler.is_left_arm_bowler()) else -1.18
	non_striker_3d.position = Vector3(ns_side, 0.0, -8.84)
	non_striker_3d.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	non_striker_3d.set_anim(CricketPlayer3D.AnimState.IDLE)
	if cam_rig != null:
		cam_rig.non_striker_x = ns_side
		cam_rig.batter_hand_sign = hand_sign

	bowler_3d.configure(bowler, bowl_team, CricketPlayer3D.EquipMode.BOWLER, is_whites)
	var arm_side := -0.45 if (bowler != null and bowler.is_left_arm_bowler()) else 0.45
	bowler_3d.position = Vector3(arm_side, 0.0, -17.5)
	bowler_3d.rotation_degrees = Vector3(0.0, 180.0, 0.0)

	keeper_3d.configure(keeper, bowl_team, CricketPlayer3D.EquipMode.KEEPER, is_whites)
	var wk_z := 11.4 if (bowler != null and bowler.is_spin_bowler()) else 12.7
	keeper_3d.position = Vector3(0.0, 0.0, wk_z)
	keeper_3d.rotation_degrees = Vector3(0.0, 0.0, 0.0)

	# Umpire in crisp whites behind bowler stumps
	var ump_team := TeamData.new()
	ump_team.primary_color = Color(0.10, 0.14, 0.24)
	ump_team.secondary_color = Color(0.95, 0.96, 0.98)
	umpire_3d.configure(null, ump_team, CricketPlayer3D.EquipMode.FIELDER, false)
	umpire_3d.position = Vector3(0.0, 0.0, -11.9)
	umpire_3d.rotation_degrees = Vector3(0.0, 180.0, 0.0)

	# Field positions
	var preset := CricketAI.choose_ai_field_preset(match_state)
	var raw_field := FieldEngine.get_preset_positions(
		preset,
		striker.batting_hand if striker else PlayerData.Hand.RIGHT,
		float(stadium_data.get("boundary_x", 65.0))
	)
	var max_out := match_state.format.get_max_outside_circle(inn.legal_balls + 1)
	var capped := FieldEngine.enforce_powerplay_cap(raw_field, max_out)

	fielder_slots.clear()
	fielder_slots.append({"id": keeper.id if keeper else "wk", "player": keeper, "pos": Vector2(0.0, wk_z), "is_keeper": true})

	var f_idx := 0
	for p in bowl_team.get_playing_xi():
		if p.id == bowl_team.wicketkeeper_id or p.id == inn.current_bowler_id:
			continue
		if f_idx >= 9 or f_idx >= capped.size():
			break
		var pos2: Vector2 = capped[f_idx]["pos"]
		fielder_slots.append({"id": p.id, "player": p, "pos": pos2, "is_keeper": false})
		var f3d := fielder_3ds[f_idx]
		f3d.configure(p, bowl_team, CricketPlayer3D.EquipMode.FIELDER, is_whites)
		f3d.look_at_from_position(Vector3(pos2.x, 0.0, pos2.y), Vector3(0.0, 0.0, 9.0), Vector3.UP)
		f_idx += 1

func prepare_next_ball() -> void:
	if match_state == null:
		return
	if match_state.phase == MatchState.Phase.COMPLETED:
		live_phase = LivePhase.IDLE
		match_completed.emit(match_state)
		return
	if match_state.phase == MatchState.Phase.INNINGS_BREAK:
		live_phase = LivePhase.IDLE
		state_updated.emit(match_state)
		return

	var inn := match_state.get_current_innings()
	if inn == null:
		return

	# Check if bowler needs changing at start of new over
	if inn.current_over_events.is_empty() and not CricketRulesEngine.can_bowler_bowl(match_state, inn.current_bowler_id):
		if is_user_bowling() and not is_practice_mode:
			var avail := CricketRulesEngine.get_available_bowlers(match_state)
			bowler_selection_required.emit(avail)
			live_phase = LivePhase.IDLE
			return
		else:
			var next_b := CricketAI.choose_ai_bowler(match_state, rng)
			if next_b != "":
				CricketRulesEngine.set_next_bowler(match_state, next_b)

	stadium.reset_stumps()
	ball_3d.clear_trail()
	ball_3d.hide_hawk_eye()
	_sync_players_and_field()

	user_swing_triggered = false
	bat_checked_this_ball = false
	pad_checked_this_ball = false
	ball_caught_in_air = false
	ball_boundary_type = DeliveryEvent.BoundaryType.NONE
	active_runs_taken = 0
	user_running_requested = false
	run_progress = 0.0
	last_can_drs = false
	replay_frames.clear()

	var inn_st := match_state.get_batting_team().get_player(inn.get_striker_id())
	cam_rig.batter_hand_sign = -1.0 if (inn_st != null and inn_st.batting_hand == PlayerData.Hand.LEFT) else 1.0

	if is_user_bowling():
		live_phase = LivePhase.AIM_BOWLING
		cam_rig.set_mode(CricketCameraRig.CamMode.BOWLER_CAM)
		ball_3d.show_pitch_marker(Vector2(planned_target_pos.x, planned_target_pos.z), Color(0.20, 0.90, 0.45, 0.85))
		var bowl_team := match_state.get_bowling_team()
		var bowler := bowl_team.get_player(inn.current_bowler_id)
		var opts := CricketAI.get_available_deliveries(bowler)
		if not opts.has(planned_delivery_type):
			planned_delivery_type = opts[0]
	else:
		# AI prepares delivery & starts short wait before runup
		var bowl_team := match_state.get_bowling_team()
		var bat_team := match_state.get_batting_team()
		var bowler := bowl_team.get_player(inn.current_bowler_id)
		var striker := bat_team.get_player(inn.get_striker_id())
		var plan := CricketAI.choose_ai_delivery_plan(match_state, bowler, striker, match_state.difficulty, rng)
		planned_delivery_type = int(plan["delivery_type"])
		planned_target_pos = plan["target_pos"]
		planned_speed_norm = float(plan["speed_norm"])
		ball_3d.hide_pitch_marker()
		cam_rig.set_mode(preferred_batting_cam)
		live_phase = LivePhase.BOWLER_RUNUP
		phase_timer = 0.0
		bowler_3d.set_anim(CricketPlayer3D.AnimState.BOWL_RUNUP)

	state_updated.emit(match_state)

# --- User Controls API ---
func set_bowler_over_wicket(is_over: bool) -> void:
	bowler_over_wicket = is_over
	var inn := match_state.get_current_innings()
	if inn == null:
		return
	var bowler := match_state.get_bowling_team().get_player(inn.current_bowler_id)
	var is_left := (bowler != null and bowler.is_left_arm_bowler())
	var side_sign := (-1.0 if is_left else 1.0) * (1.0 if bowler_over_wicket else -1.0)
	bowler_3d.position.x = 0.45 * side_sign

func set_user_bowling_target(x_norm: float, z_norm: float) -> void:
	# x_norm in [-1, 1] -> [-0.65, 0.65], z_norm in [0, 1] -> [-1.0 .. 8.8]
	planned_target_pos.x = clampf(x_norm * 0.65, -0.75, 0.75)
	planned_target_pos.z = lerpf(-1.0, 8.8, clampf(z_norm, 0.0, 1.0))
	if live_phase == LivePhase.AIM_BOWLING:
		ball_3d.show_pitch_marker(Vector2(planned_target_pos.x, planned_target_pos.z), Color(0.20, 0.90, 0.45, 0.85))

func set_user_delivery_type(dtype: int) -> void:
	planned_delivery_type = dtype

func launch_user_delivery(accuracy_quality: float, speed_power: float) -> void:
	if live_phase != LivePhase.AIM_BOWLING:
		return
	var scatter := lerpf(0.36, 0.03, clampf(accuracy_quality, 0.0, 1.0))
	planned_target_pos.x += rng.randf_range(-scatter * 0.5, scatter * 0.5)
	planned_target_pos.z = clampf(planned_target_pos.z + rng.randf_range(-scatter * 2.4, scatter * 2.4), -1.2, 9.2)
	planned_speed_norm = lerpf(0.75, 1.04, clampf(speed_power, 0.0, 1.0))
	ball_3d.hide_pitch_marker()
	cam_rig.set_mode(CricketCameraRig.CamMode.BOWLER_CAM)
	live_phase = LivePhase.BOWLER_RUNUP
	phase_timer = 0.0
	bowler_3d.set_anim(CricketPlayer3D.AnimState.BOWL_RUNUP)

func set_user_batting_foot(foot: String) -> void:
	user_shot_foot = foot
	if live_phase == LivePhase.BOWLER_RUNUP or live_phase == LivePhase.BALL_IN_FLIGHT:
		var z_off := 8.70 if foot == "FRONT" else 9.35
		striker_3d.position.z = z_off

func set_user_batting_loft(loft: bool) -> void:
	user_shot_loft = loft

func trigger_user_bat_swing(dir_xz: Vector2, shot_override: String = "") -> void:
	if not is_user_batting() or user_swing_triggered:
		return
	if live_phase != LivePhase.BALL_IN_FLIGHT and live_phase != LivePhase.BOWLER_RUNUP:
		return
	if live_phase == LivePhase.BOWLER_RUNUP and phase_timer < 0.72:
		return

	user_swing_triggered = true
	var d := dir_xz.normalized() if dir_xz.length_squared() > 0.01 else Vector2(0.0, -1.0)
	user_shot_dir = Vector3(d.x, 0.0, d.y).normalized()
	user_shot_name = shot_override if shot_override != "" else _classify_shot_name(d, user_shot_foot, user_shot_loft)
	# Timing quality peaks when ball arrives at front-of-crease hitting zone z in [8.0, 9.2]
	if live_phase == LivePhase.BALL_IN_FLIGHT:
		var dist_to_sweet := absf(sim_ball.pos.z - 8.65)
		user_shot_timing = clampf(1.0 - (dist_to_sweet / 6.5), 0.16, 0.99)
	else:
		user_shot_timing = 0.22

	var loft_deg := 33.0 if user_shot_loft else 4.0
	if user_shot_name == "DEFENSIVE":
		loft_deg = 1.0
	elif user_shot_name in ["SWEEP", "REVERSE_SWEEP", "SCOOP"]:
		loft_deg = 22.0 if user_shot_loft else 7.0
	striker_3d.trigger_bat_swing(user_shot_name, user_shot_foot, user_shot_dir, loft_deg)

func switch_manual_fielder() -> void:
	if fielder_3ds.is_empty():
		return
	fielder_interceptor_idx = (maxi(0, fielder_interceptor_idx) + 1) % fielder_3ds.size()

func request_run_between_wickets() -> void:
	if live_phase == LivePhase.BALL_IN_OUTFIELD and not ball_caught_in_air and ball_boundary_type == DeliveryEvent.BoundaryType.NONE:
		user_running_requested = true

func cancel_run_between_wickets() -> void:
	user_running_requested = false

func trigger_manual_dive() -> void:
	if live_phase == LivePhase.BALL_IN_OUTFIELD and fielder_interceptor_idx >= 0 and fielder_interceptor_idx < fielder_3ds.size():
		fielder_3ds[fielder_interceptor_idx].set_anim(CricketPlayer3D.AnimState.DIVE)

func move_manual_fielder(dir_xz: Vector2, delta: float) -> void:
	if live_phase == LivePhase.BALL_IN_OUTFIELD and fielder_interceptor_idx >= 0 and fielder_interceptor_idx < fielder_3ds.size():
		var f3d := fielder_3ds[fielder_interceptor_idx]
		if dir_xz.length_squared() > 0.04:
			var step := dir_xz.normalized() * 8.2 * delta
			f3d.position.x += step.x
			f3d.position.z += step.y
			var tgt := Vector3(f3d.position.x + step.x * 5.0, 0.0, f3d.position.z + step.y * 5.0)
			if Vector3(f3d.position.x, 0.0, f3d.position.z).distance_to(tgt) > 0.1:
				f3d.look_at_from_position(Vector3(f3d.position.x, 0.0, f3d.position.z), tgt, Vector3.UP)
			f3d.set_anim(CricketPlayer3D.AnimState.RUN)

func start_slomo_replay(angle_mode: int = CricketCameraRig.CamMode.REPLAY_FRONT) -> void:
	if replay_frames.size() < 4:
		replay_finished.emit()
		return
	live_phase = LivePhase.SLOMO_REPLAY
	replay_cursor = 0.0
	cam_rig.set_mode(angle_mode, replay_frames[0])

func set_replay_angle(angle_mode: int) -> void:
	if live_phase == LivePhase.SLOMO_REPLAY:
		cam_rig.set_mode(angle_mode, ball_3d.position)

func start_drs_review() -> Dictionary:
	if last_lbw_eval.is_empty():
		return {}
	live_phase = LivePhase.DRS_REVIEW
	drs_timer = 0.0
	ball_3d.show_hawk_eye_path(last_lbw_eval["predicted_path"], bool(last_lbw_eval["hitting_stumps"]))
	cam_rig.set_mode(CricketCameraRig.CamMode.DRS_ORBIT)
	return last_lbw_eval

func get_timing_indicator_progress() -> float:
	# 0.0 at bowler release (-9.1), 1.0 at stumps (+10.06), sweet spot ~0.82..0.94
	if live_phase != LivePhase.BALL_IN_FLIGHT:
		return 0.0
	return clampf((sim_ball.pos.z + 9.1) / 19.16, 0.0, 1.0)

func _classify_shot_name(d: Vector2, foot: String, loft: bool) -> String:
	if d.y > 0.35:
		return "CUT" if d.x > 0.0 else "GLANCE"
	if foot == "BACK" and absf(d.x) > 0.5:
		return "CUT" if d.x > 0.0 else "PULL"
	if absf(d.x) < 0.25:
		return "LOFTED_STRAIGHT" if loft else "STRAIGHT_DRIVE"
	if d.x > 0.0:
		return "LOFTED_COVER" if loft else "COVER_DRIVE"
	return "LOFTED_ON" if loft else "FLICK"

# --- Frame Loop ---
func _process(delta: float) -> void:
	if match_state == null:
		return
	match live_phase:
		LivePhase.BOWLER_RUNUP:
			_process_runup(delta)
		LivePhase.BALL_IN_FLIGHT:
			_process_ball_in_flight(delta)
		LivePhase.BALL_IN_OUTFIELD:
			_process_ball_in_outfield(delta)
		LivePhase.SLOMO_REPLAY:
			_process_slomo_replay(delta)
		LivePhase.DRS_REVIEW:
			_process_drs_review(delta)

func _process_runup(delta: float) -> void:
	phase_timer += delta
	var run_dur := 1.05
	var t := clampf(phase_timer / run_dur, 0.0, 1.0)
	bowler_3d.position.z = lerpf(-17.0, -9.1, t)
	if t >= 0.85 and bowler_3d.anim_state != CricketPlayer3D.AnimState.BOWL_RELEASE:
		bowler_3d.set_anim(CricketPlayer3D.AnimState.BOWL_RELEASE)
	if phase_timer >= run_dur:
		_release_delivery()

func _release_delivery() -> void:
	var inn := match_state.get_current_innings()
	var bowl_team := match_state.get_bowling_team()
	var bat_team := match_state.get_batting_team()
	var bowler := bowl_team.get_player(inn.current_bowler_id)
	var striker := bat_team.get_player(inn.get_striker_id())
	var pitch_params := PitchConditions.get_params(match_state.pitch_type, match_state.weather, match_state.pitch_wear, match_state.ball_age_overs, match_state.dew_factor)

	var base_spd := 36.0 if bowler == null else bowler.get_nominal_release_speed_mps()
	var speed_mps := base_spd * planned_speed_norm
	var is_left := (bowler != null and bowler.is_left_arm_bowler())
	var arm_side := (-0.42 if is_left else 0.42) * (1.0 if bowler_over_wicket else -1.0)
	var release_pos := Vector3(arm_side, 2.04, -9.1)

	var swing_x := 0.0
	var spin_turn := 0.0
	var spin_omega := Vector3.ZERO
	var swing_attr := 0.55 if bowler == null else float(bowler.swing) / 99.0
	var spin_attr := 0.55 if bowler == null else float(bowler.spin) / 99.0
	var conv := float(pitch_params["conventional_swing"]) * float(pitch_params["air_swing_mult"])
	var off_sign := 1.0 if (striker == null or striker.batting_hand == PlayerData.Hand.RIGHT) else -1.0

	match planned_delivery_type:
		CricketAI.DeliveryType.OUTSWING:
			swing_x = 0.60 * swing_attr * conv * off_sign
		CricketAI.DeliveryType.INSWING:
			swing_x = -0.60 * swing_attr * conv * off_sign
		CricketAI.DeliveryType.OFF_BREAK:
			spin_turn = -2.1 * spin_attr * off_sign
			spin_omega = Vector3(0.0, 32.0 * off_sign, 0.0)
		CricketAI.DeliveryType.LEG_BREAK:
			spin_turn = 2.3 * spin_attr * off_sign
			spin_omega = Vector3(0.0, -34.0 * off_sign, 0.0)
		CricketAI.DeliveryType.GOOGLY:
			spin_turn = -1.7 * spin_attr * off_sign
			spin_omega = Vector3(0.0, 24.0 * off_sign, 0.0)
		CricketAI.DeliveryType.DOOSRA:
			spin_turn = 1.5 * spin_attr * off_sign
			spin_omega = Vector3(0.0, -22.0 * off_sign, 0.0)

	var launch_vel := BallPhysicsEngine.solve_delivery_velocity(release_pos, planned_target_pos, speed_mps, swing_x, spin_omega, pitch_params, match_state.wind_vector)
	sim_ball.reset_for_delivery(release_pos, launch_vel, spin_omega, swing_x, rng.randf_range(-0.3, 0.3), spin_turn)

	pending_event = DeliveryEvent.new()
	pending_event.ball_speed_kmh = speed_mps * 3.6
	pending_event.pitch_x = planned_target_pos.x
	pending_event.pitch_z = planned_target_pos.z
	pending_event.shot_name = "Leave"

	# Check No-ball / Wide conditions
	var acc := 0.65 if bowler == null else float(bowler.bowling_accuracy) / 99.0
	if rng.randf() < clampf(0.018 - acc * 0.010, 0.004, 0.022):
		pending_event.extra_type = DeliveryEvent.ExtraType.NO_BALL

	physics_accum = 0.0
	live_phase = LivePhase.BALL_IN_FLIGHT
	bowler_3d.set_anim(CricketPlayer3D.AnimState.IDLE)

func _process_ball_in_flight(delta: float) -> void:
	var pitch_params := PitchConditions.get_params(match_state.pitch_type, match_state.weather, match_state.pitch_wear, match_state.ball_age_overs, match_state.dew_factor)
	var inn := match_state.get_current_innings()
	var bat_team := match_state.get_batting_team()
	var striker := bat_team.get_player(inn.get_striker_id())

	# AI Batting Trigger when ball enters hitting window
	if not is_user_batting() and not user_swing_triggered and sim_ball.pos.z >= 5.5:
		user_swing_triggered = true
		var ai_shot := CricketAI.choose_ai_batting_shot(
			match_state, striker, sim_ball.first_bounce_pos if sim_ball.has_bounced else planned_target_pos,
			sim_ball.vel, fielder_slots, match_state.difficulty, rng
		)
		user_shot_name = ai_shot["shot_name"]
		user_shot_foot = ai_shot["foot"]
		user_shot_dir = ai_shot["shot_dir"]
		user_shot_loft = float(ai_shot["loft_deg"]) > 18.0
		user_shot_timing = float(ai_shot["timing"])
		striker_3d.trigger_bat_swing(user_shot_name, user_shot_foot, user_shot_dir, float(ai_shot["loft_deg"]))

	physics_accum += delta
	var step_dt := 1.0 / 120.0
	while physics_accum >= step_dt and live_phase == LivePhase.BALL_IN_FLIGHT:
		physics_accum -= step_dt
		BallPhysicsEngine.step_ball(sim_ball, step_dt, pitch_params, match_state.wind_vector, true)
		replay_frames.append(sim_ball.pos)

		if sim_ball.has_bounced and not ball_3d.pitch_marker.visible:
			ball_3d.show_pitch_marker(Vector2(sim_ball.first_bounce_pos.x, sim_ball.first_bounce_pos.z))

		# Check Bat Collision across ENTIRE hitting corridor [8.10, 9.65] without locking out on early substeps!
		if user_swing_triggered and not bat_checked_this_ball and sim_ball.pos.z >= 8.10 and sim_ball.pos.z <= 9.65:
			var bat_obb := striker_3d.get_bat_obb()
			var reach_dist := sim_ball.pos.distance_to(bat_obb["center"])
			var diff_reach_bonus := 0.25 if match_state.difficulty <= 1 else 0.10
			var hit_plane_z := 8.92 if user_shot_foot == "FRONT" else 9.25
			var in_reach := (reach_dist <= 0.86 + diff_reach_bonus) or (absf(sim_ball.pos.z - hit_plane_z) <= 0.28 and absf(sim_ball.pos.x - striker_3d.position.x) <= 0.92 + diff_reach_bonus)
			if in_reach and sim_ball.pos.y <= 1.65:
				bat_checked_this_ball = true
				var loft_deg := 34.0 if user_shot_loft else 3.5
				var is_def := user_shot_name == "DEFENSIVE"
				var foot_matched := true
				if sim_ball.has_bounced:
					if sim_ball.first_bounce_pos.z < 3.0 and user_shot_foot == "FRONT":
						foot_matched = false
					elif sim_ball.first_bounce_pos.z > 6.5 and user_shot_foot == "BACK":
						foot_matched = false
				var lateral_off := absf(sim_ball.pos.x - striker_3d.position.x * 0.4)
				var local_x := clampf((sim_ball.pos.x - striker_3d.position.x * 0.3) * 0.06, -0.052, 0.052)
				if user_shot_timing < 0.26 or lateral_off > 0.72:
					local_x = 0.046 * (1.0 if sim_ball.pos.x >= 0.0 else -1.0)
				var impact := BallPhysicsEngine.compute_bat_impact(
					sim_ball.vel, Vector3(local_x, 0.0, 0.0), user_shot_dir, loft_deg,
					1.0 if user_shot_loft else 0.86, user_shot_timing, striker, is_def, foot_matched
				)
				sim_ball.pos.y = clampf(sim_ball.pos.y, 0.36, 1.05)
				sim_ball.vel = impact["out_vel"]
				sim_ball.is_edge = bool(impact["is_edge"])
				sim_ball.hit_bat = true
				sim_ball.has_bounced = false
				sim_ball.bounce_count = 0
				pending_event.shot_name = user_shot_name
				if sfx_bat != null:
					if sim_ball.is_edge:
						sfx_bat.stream = wav_bat_edge
					elif is_def:
						sfx_bat.stream = wav_bat_defend
					elif user_shot_loft:
						sfx_bat.stream = wav_bat_loft
					else:
						sfx_bat.stream = wav_bat_sweet
					sfx_bat.play()
				_transition_to_outfield()
				break

		# Check Stumps (Bowled!)
		if sim_ball.hit_stumps:
			pending_event.dismissal_type = DeliveryEvent.DismissalType.BOWLED
			stadium.break_stumps(sim_ball.hit_stump_index)
			if sfx_stump != null:
				sfx_stump.play()
			if sfx_crowd != null:
				sfx_crowd.play()
			stadium.trigger_crowd_cheer(2.8)
			bowler_3d.set_anim(CricketPlayer3D.AnimState.CELEBRATE_WICKET)
			_finalize_delivery()
			break

		# Check Pad / LBW when passing striker crease
		if not pad_checked_this_ball and not sim_ball.hit_bat and sim_ball.pos.z >= 8.98 and sim_ball.pos.z <= 9.35:
			pad_checked_this_ball = true
			if absf(sim_ball.pos.x - striker_3d.position.x * 0.15) <= 0.135 and sim_ball.pos.y <= 0.74 and sim_ball.pos.y >= 0.05:
				var hand := striker.batting_hand if striker else PlayerData.Hand.RIGHT
				var lbw := BallPhysicsEngine.evaluate_lbw_and_hawk_eye(
					sim_ball.first_bounce_pos if sim_ball.has_bounced else planned_target_pos,
					sim_ball.pos, sim_ball.vel, sim_ball.spin_omega,
					sim_ball.seam_deviation, sim_ball.spin_turn_kick,
					sim_ball.has_bounced, pitch_params, match_state.wind_vector, hand, user_swing_triggered
				)
				last_lbw_eval = lbw
				if lbw["is_out"] and (not user_swing_triggered or user_shot_timing < 0.35):
					pending_event.dismissal_type = DeliveryEvent.DismissalType.LBW
					last_can_drs = true
					if sfx_crowd != null:
						sfx_crowd.play()
					bowler_3d.set_anim(CricketPlayer3D.AnimState.CELEBRATE_WICKET)
					_finalize_delivery()
					break

		# Passed keeper -> Wide or Keeper Take
		if sim_ball.pos.z >= keeper_3d.position.z:
			if absf(sim_ball.pos.x) > 0.89 and not user_swing_triggered:
				pending_event.extra_type = DeliveryEvent.ExtraType.WIDE
			elif sim_ball.pos.y > 1.85 and not user_swing_triggered:
				pending_event.extra_type = DeliveryEvent.ExtraType.WIDE
			_finalize_delivery()
			break

	ball_3d.update_from_sim(sim_ball, delta)

func _transition_to_outfield() -> void:
	live_phase = LivePhase.BALL_IN_OUTFIELD
	outfield_bounce_count = 0
	outfield_stop_timer = 0.0
	fielder_interceptor_idx = -1
	cam_rig.set_mode(CricketCameraRig.CamMode.DYNAMIC_BALL, sim_ball.pos)
	user_running_requested = true # Both user and AI start running naturally on outfield contact

func _process_ball_in_outfield(delta: float) -> void:
	var pitch_params := PitchConditions.get_params(match_state.pitch_type, match_state.weather, match_state.pitch_wear, match_state.ball_age_overs, match_state.dew_factor)
	var b_rx := float(stadium_data.get("boundary_x", 66.0))
	var b_rz := float(stadium_data.get("boundary_z", 68.0))

	physics_accum += delta
	var step_dt := 1.0 / 120.0
	while physics_accum >= step_dt and live_phase == LivePhase.BALL_IN_OUTFIELD:
		physics_accum -= step_dt
		var prev_b := sim_ball.bounce_count
		BallPhysicsEngine.step_ball(sim_ball, step_dt, pitch_params, match_state.wind_vector, true)
		if sim_ball.bounce_count > prev_b:
			outfield_bounce_count += 1
		replay_frames.append(sim_ball.pos)

		# Boundary Check
		var norm_r := (sim_ball.pos.x * sim_ball.pos.x) / (b_rx * b_rx) + (sim_ball.pos.z * sim_ball.pos.z) / (b_rz * b_rz)
		if norm_r >= 1.0:
			ball_boundary_type = DeliveryEvent.BoundaryType.SIX if outfield_bounce_count == 0 else DeliveryEvent.BoundaryType.FOUR
			pending_event.boundary_type = ball_boundary_type
			pending_event.runs_off_bat = 6 if ball_boundary_type == DeliveryEvent.BoundaryType.SIX else 4
			if sfx_crowd != null:
				sfx_crowd.play()
			stadium.trigger_crowd_cheer(3.2)
			_finalize_delivery()
			return

	ball_3d.update_from_sim(sim_ball, delta)
	cam_rig.follow_target_pos = sim_ball.pos

	# Animate batters running between wickets
	if user_running_requested:
		run_progress += delta * 0.44
		striker_3d.set_anim(CricketPlayer3D.AnimState.RUN)
		non_striker_3d.set_anim(CricketPlayer3D.AnimState.RUN)
		var dir_even := 1.0 if (active_runs_taken % 2 == 0) else -1.0
		striker_3d.position.z = lerpf(8.84 * dir_even, -8.84 * dir_even, minf(1.0, run_progress))
		non_striker_3d.position.z = lerpf(-8.84 * dir_even, 8.84 * dir_even, minf(1.0, run_progress))
		if run_progress >= 1.0:
			active_runs_taken += 1
			run_progress = 0.0
			var dist_ball := sim_ball.pos.distance_to(Vector3(0, 0, 10.06))
			if not is_user_batting():
				if active_runs_taken >= 2 or dist_ball < 26.0:
					user_running_requested = false
			elif active_runs_taken >= 3:
				user_running_requested = false

	# Advance fielders visually & check catch/collection
	var b_xz := Vector2(sim_ball.pos.x, sim_ball.pos.z)
	var nearest_idx := -1
	var nearest_d := 999.0
	for i in range(fielder_3ds.size()):
		if i + 1 >= fielder_slots.size():
			break
		var f3d := fielder_3ds[i]
		var f_xz := Vector2(f3d.position.x, f3d.position.z)
		var d := f_xz.distance_to(b_xz)
		if d < nearest_d:
			nearest_d = d
			nearest_idx = i

	fielder_interceptor_idx = nearest_idx
	if nearest_idx >= 0:
		var f3d := fielder_3ds[nearest_idx]
		var f_data: PlayerData = fielder_slots[nearest_idx + 1].get("player", null)
		var f_spd := 6.8 if f_data == null else lerpf(5.8, 8.1, float(f_data.fielding) / 99.0)
		var target := b_xz + Vector2(sim_ball.vel.x, sim_ball.vel.z) * 0.22
		var to_t := target - Vector2(f3d.position.x, f3d.position.z)
		if to_t.length() > 0.25:
			var step_v := to_t.normalized() * minf(to_t.length(), f_spd * delta)
			f3d.position.x += step_v.x
			f3d.position.z += step_v.y
			var look_tgt := Vector3(target.x, 0.0, target.y)
			if Vector3(f3d.position.x, 0.0, f3d.position.z).distance_to(look_tgt) > 0.15:
				f3d.look_at_from_position(Vector3(f3d.position.x, 0.0, f3d.position.z), look_tgt, Vector3.UP)
			f3d.set_anim(CricketPlayer3D.AnimState.RUN)

		var dist_now := Vector2(f3d.position.x, f3d.position.z).distance_to(b_xz)
		var reach := 1.25 if f_data == null else lerpf(1.05, 1.55, float(f_data.fielding) / 99.0)
		if outfield_bounce_count == 0 and outfield_stop_timer >= 0.32 and sim_ball.pos.y <= 2.3 and dist_now <= reach:
			# Catch!
			f3d.set_anim(CricketPlayer3D.AnimState.DIVE if dist_now > 1.1 else CricketPlayer3D.AnimState.CELEBRATE_WICKET)
			ball_caught_in_air = true
			pending_event.dismissal_type = DeliveryEvent.DismissalType.CAUGHT
			pending_event.fielder_id = str(fielder_slots[nearest_idx + 1]["id"])
			if sfx_catch != null:
				sfx_catch.play()
			if sfx_crowd != null:
				sfx_crowd.play()
			stadium.trigger_crowd_cheer(2.8)
			cam_rig.set_mode(CricketCameraRig.CamMode.CINEMATIC_CELEBRATION, f3d.position)
			_finalize_delivery()
			return
		elif outfield_bounce_count >= 1 and outfield_stop_timer >= 0.34 and sim_ball.pos.y <= 1.2 and dist_now <= reach:
			# Fielded!
			f3d.set_anim(CricketPlayer3D.AnimState.THROW)
			pending_event.runs_off_bat = active_runs_taken
			# Check run-out if batter mid-pitch!
			if user_running_requested and run_progress > 0.18 and run_progress < 0.82:
				var throw_acc := 0.65 if f_data == null else float(f_data.throwing) / 99.0
				if rng.randf() < lerpf(0.20, 0.52, throw_acc):
					pending_event.dismissal_type = DeliveryEvent.DismissalType.RUN_OUT
					pending_event.fielder_id = str(fielder_slots[nearest_idx + 1]["id"])
					stadium.break_stumps(1)
					if sfx_stump != null:
						sfx_stump.play()
			_finalize_delivery()
			return

	outfield_stop_timer += delta
	if sim_ball.is_dead or outfield_stop_timer >= 6.5:
		pending_event.runs_off_bat = active_runs_taken
		_finalize_delivery()

func _finalize_delivery() -> void:
	live_phase = LivePhase.POST_DELIVERY
	var inn := match_state.get_current_innings()
	var bat_team := match_state.get_batting_team()
	var bowl_team := match_state.get_bowling_team()
	var striker := bat_team.get_player(inn.get_striker_id())
	var bowler := bowl_team.get_player(inn.current_bowler_id)

	var prev_batter_runs := 0
	if striker != null and inn.batting_card.has(striker.id):
		prev_batter_runs = int(inn.batting_card[striker.id]["runs"])

	if bowler != null:
		bowler.current_fatigue = minf(1.0, bowler.current_fatigue + 0.009)

	var apply_res: Dictionary = {}
	if is_practice_mode:
		apply_res = {"total_runs": pending_event.total_runs(), "wicket_fell": pending_event.dismissal_type != DeliveryEvent.DismissalType.NONE, "over_completed": false, "innings_ended": false, "match_ended": false, "short_code": pending_event.short_code()}
	else:
		apply_res = CricketRulesEngine.apply_delivery(match_state, pending_event)

	var runs_scored := int(apply_res.get("total_runs", 0))
	var wkt_fell := bool(apply_res.get("wicket_fell", false))
	if wkt_fell:
		partnership_runs = 0
		partnership_balls = 0
		consecutive_wickets += 1
		if pending_event.dismissal_type == DeliveryEvent.DismissalType.BOWLED:
			cam_rig.trigger_impact_shake(0.09)
			cam_rig.set_mode(CricketCameraRig.CamMode.CINEMATIC_CELEBRATION, bowler_3d.position)
	else:
		partnership_runs += runs_scored
		if pending_event.is_legal_delivery():
			partnership_balls += 1
		if pending_event.is_legal_delivery():
			consecutive_wickets = 0

	var batter_runs := prev_batter_runs
	if striker != null and inn.batting_card.has(striker.id):
		batter_runs = int(inn.batting_card[striker.id]["runs"])

	var milestone := ""
	if consecutive_wickets == 3:
		milestone = "HAT-TRICK"
	elif prev_batter_runs < 100 and batter_runs >= 100:
		milestone = "CENTURY"
		striker_3d.set_anim(CricketPlayer3D.AnimState.CELEBRATE_MILESTONE)
		cam_rig.set_mode(CricketCameraRig.CamMode.CINEMATIC_MILESTONE, striker_3d.position)
	elif prev_batter_runs < 50 and batter_runs >= 50:
		milestone = "HALF_CENTURY"
		striker_3d.set_anim(CricketPlayer3D.AnimState.CELEBRATE_MILESTONE)
		cam_rig.set_mode(CricketCameraRig.CamMode.CINEMATIC_MILESTONE, striker_3d.position)

	if pending_event.boundary_type == DeliveryEvent.BoundaryType.SIX:
		cam_rig.trigger_impact_shake(0.06)

	var timing_label := ""
	if sim_ball.hit_bat:
		if sim_ball.is_edge:
			timing_label = "EDGED"
		elif user_shot_timing >= 0.80:
			timing_label = "PERFECT"
		elif user_shot_timing >= 0.52:
			timing_label = "GOOD"
		else:
			timing_label = "EARLY / LATE"

	var comm_line := SoundAndCommentary.generate_commentary_line(
		bowler.short_name if bowler else "Bowler",
		striker.short_name if striker else "Batter",
		CricketAI.delivery_name(planned_delivery_type),
		pending_event.ball_speed_kmh,
		pending_event,
		batter_runs,
		rng
	)

	var summary := {
		"event": pending_event,
		"result": apply_res,
		"commentary": comm_line,
		"timing_label": timing_label,
		"milestone": milestone,
		"partnership_runs": partnership_runs,
		"partnership_balls": partnership_balls,
		"can_replay": replay_frames.size() >= 6,
		"can_drs": last_can_drs and pending_event.dismissal_type == DeliveryEvent.DismissalType.LBW
	}
	delivery_resolved.emit(summary)
	state_updated.emit(match_state)

func _process_slomo_replay(delta: float) -> void:
	replay_cursor += delta * 42.0 # ~0.35x slow-mo playback of 120Hz frames!
	var idx := int(replay_cursor)
	if idx >= replay_frames.size():
		live_phase = LivePhase.POST_DELIVERY
		replay_finished.emit()
		return
	var pos := replay_frames[idx]
	ball_3d.position = pos
	cam_rig.follow_target_pos = pos

func _process_drs_review(delta: float) -> void:
	drs_timer += delta
	if drs_timer >= 4.2:
		live_phase = LivePhase.POST_DELIVERY
		ball_3d.hide_hawk_eye()
		drs_completed.emit(last_lbw_eval)
