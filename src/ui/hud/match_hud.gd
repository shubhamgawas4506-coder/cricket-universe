class_name MatchHUD
extends Control

signal quit_to_menu_requested()
signal match_saved_exit_requested()
signal settings_changed_in_match(preset: int, fps: int, cam_name: String)

var world: Match3DWorld
var ui_click_sfx: AudioStreamPlayer

# Top Broadcast Scorebug
var team_badge_rect: ColorRect
var score_lbl: Label
var overs_lbl: Label
var target_lbl: Label
var batters_lbl: Label
var partnership_lbl: Label
var bowler_lbl: Label
var over_balls_lbl: Label
var delivery_meta_lbl: Label
var free_hit_pill: Label
var comm_lbl: Label

# Animated Broadcast Event Banner
var banner_card: PanelContainer
var banner_lbl: Label
var banner_sub_lbl: Label
var banner_timer: float = 0.0

# Batting Controls (Cricket 24 style)
var bat_controls_root: Control
var joy_holder: Control
var shot_holder: Control
var shot_joystick: CricketJoystick
var shot_aim_lbl: Label
var swipe_zone: Control
var swipe_start: Vector2 = Vector2.ZERO
var is_swiping: bool = false
var foot_btn: Button
var loft_btn: Button
var special_btn: Button
var timing_bar: ProgressBar
var timing_feedback_lbl: Label
var timing_feedback_timer: float = 0.0
var run_row: HBoxContainer
var run_btn: Button
var cancel_run_btn: Button

# Bowling Controls
var bowl_controls_root: Control
var pitch_pad: Control
var pitch_dot: ColorRect
var wicket_side_btn: Button
var bowler_over_wicket: bool = true
var delivery_bar: HBoxContainer
var speed_meter: ProgressBar
var meter_phase: float = 0.0
var bowl_launch_btn: Button

# Fielding Controls (Manual / Auto assist)
var field_controls_root: Control
var field_joystick: CricketJoystick
var field_mode_btn: Button
var manual_fielding_enabled: bool = false

# Skippable Intro Overlay & Slow-Mo Multi-Angle Replay Bar
var intro_overlay: PanelContainer
var intro_title_lbl: Label
var intro_desc_lbl: Label
var replay_bar: PanelContainer
var post_bar: HBoxContainer
var next_ball_btn: Button
var replay_btn: Button
var drs_btn: Button
var drs_panel: PanelContainer
var drs_text: Label

# Modals
var pause_modal: PanelContainer
var cam_modal: PanelContainer
var cam_h_slider: HSlider
var cam_d_slider: HSlider
var cam_z_slider: HSlider
var scorecard_modal: PanelContainer
var scorecard_text: RichTextLabel
var bowler_modal: PanelContainer
var bowler_list_box: VBoxContainer
var result_modal: PanelContainer
var result_title_lbl: Label
var result_desc_lbl: Label
var innings_break_btn: Button

var current_foot: String = "FRONT"
var current_loft: bool = false
var control_mode: String = "HYBRID"
var control_preset: String = "ADVANCED"
var left_handed_controls: bool = false
var control_sensitivity: float = 1.0
var last_aim_dir: Vector2 = Vector2(0.0, -1.0)
var _built: bool = false

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	ui_click_sfx = AudioStreamPlayer.new()
	ui_click_sfx.stream = SoundAndCommentary.generate_ui_click_wav()
	add_child(ui_click_sfx)

	_build_top_broadcast_bar()
	_build_batting_controls()
	_build_bowling_controls()
	_build_fielding_controls()
	_build_intro_and_replay_bars()
	_build_post_bar_and_drs()
	_build_modals()

func bind_world(p_world: Match3DWorld, p_control_mode: String = "HYBRID", p_settings: Dictionary = {}) -> void:
	_ensure_initialized()
	world = p_world
	control_mode = p_control_mode
	control_preset = str(p_settings.get("control_preset", "ADVANCED"))
	left_handed_controls = bool(p_settings.get("left_handed_controls", false))
	control_sensitivity = clampf(float(p_settings.get("control_sensitivity", 1.0)), 0.6, 1.8)
	manual_fielding_enabled = bool(p_settings.get("manual_fielding", false))
	_apply_control_layout()

	if not p_settings.is_empty():
		var h := float(p_settings.get("cam_height", 0.0))
		var d := float(p_settings.get("cam_dist", 0.0))
		var z := float(p_settings.get("cam_zoom", 0.0))
		cam_h_slider.value = h
		cam_d_slider.value = d
		cam_z_slider.value = z
		world.set_camera_adjustments(h, d, z)
		world.set_camera_preference(str(p_settings.get("camera_preset", "BAT_FRONT_FACING")))

	world.state_updated.connect(_on_state_updated)
	world.delivery_resolved.connect(_on_delivery_resolved)
	world.match_completed.connect(_on_match_completed)
	world.replay_finished.connect(_on_replay_finished)
	world.drs_completed.connect(_on_drs_completed)
	world.bowler_selection_required.connect(_on_bowler_selection_required)
	_sync_intro_overlay()
	_on_state_updated(world.match_state)

func set_control_layout(p_preset: String, p_left_handed: bool, p_sens: float) -> void:
	control_preset = p_preset
	left_handed_controls = p_left_handed
	control_sensitivity = clampf(p_sens, 0.6, 1.8)
	_apply_control_layout()

func _apply_control_layout() -> void:
	if joy_holder == null or shot_holder == null:
		return
	shot_joystick.sensitivity = control_sensitivity
	special_btn.visible = (control_preset != "CLASSIC")
	swipe_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE if control_mode == "BUTTONS" else Control.MOUSE_FILTER_PASS

	if left_handed_controls:
		joy_holder.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		joy_holder.offset_left = -196; joy_holder.offset_right = -18
		joy_holder.offset_top = -222; joy_holder.offset_bottom = -16
		shot_holder.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
		shot_holder.offset_left = 18; shot_holder.offset_right = 380
		shot_holder.offset_top = -225; shot_holder.offset_bottom = -14
	else:
		joy_holder.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
		joy_holder.offset_left = 18; joy_holder.offset_right = 196
		joy_holder.offset_top = -222; joy_holder.offset_bottom = -16
		shot_holder.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		shot_holder.offset_left = -380; shot_holder.offset_right = -18
		shot_holder.offset_top = -225; shot_holder.offset_bottom = -14

func _build_top_broadcast_bar() -> void:
	var top_wrap := VBoxContainer.new()
	top_wrap.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	top_wrap.offset_left = 12
	top_wrap.offset_right = -12
	top_wrap.offset_top = 8
	top_wrap.add_theme_constant_override("separation", 4)
	top_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_wrap)

	var bug := PanelContainer.new()
	bug.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.03, 0.06, 0.13, 0.90), UITheme.ACCENT_GOLD, 10, 1))
	top_wrap.add_child(bug)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bug.add_child(row)

	team_badge_rect = ColorRect.new()
	team_badge_rect.custom_minimum_size = Vector2(10, 38)
	team_badge_rect.color = UITheme.ACCENT_GOLD
	row.add_child(team_badge_rect)

	score_lbl = Label.new()
	score_lbl.add_theme_font_size_override("font_size", 22)
	score_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	row.add_child(score_lbl)

	overs_lbl = Label.new()
	overs_lbl.add_theme_font_size_override("font_size", 15)
	row.add_child(overs_lbl)

	target_lbl = Label.new()
	target_lbl.add_theme_font_size_override("font_size", 14)
	target_lbl.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	row.add_child(target_lbl)

	var mid_col := VBoxContainer.new()
	mid_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid_col)
	batters_lbl = Label.new()
	batters_lbl.add_theme_font_size_override("font_size", 13)
	mid_col.add_child(batters_lbl)
	partnership_lbl = Label.new()
	partnership_lbl.add_theme_font_size_override("font_size", 11)
	partnership_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	mid_col.add_child(partnership_lbl)

	var bowl_col := VBoxContainer.new()
	row.add_child(bowl_col)
	bowler_lbl = Label.new()
	bowler_lbl.add_theme_font_size_override("font_size", 13)
	bowler_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	bowl_col.add_child(bowler_lbl)
	over_balls_lbl = Label.new()
	over_balls_lbl.add_theme_font_size_override("font_size", 13)
	over_balls_lbl.add_theme_color_override("font_color", UITheme.ACCENT_EMERALD)
	bowl_col.add_child(over_balls_lbl)

	delivery_meta_lbl = Label.new()
	delivery_meta_lbl.add_theme_font_size_override("font_size", 12)
	delivery_meta_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	row.add_child(delivery_meta_lbl)

	free_hit_pill = Label.new()
	free_hit_pill.text = " FREE HIT "
	free_hit_pill.visible = false
	free_hit_pill.add_theme_color_override("font_color", Color("#fef08a"))
	row.add_child(free_hit_pill)

	var cam_btn := Button.new()
	cam_btn.text = "Cam"
	cam_btn.custom_minimum_size = Vector2(62, 34)
	cam_btn.pressed.connect(open_camera_modal)
	row.add_child(cam_btn)

	var sc_btn := Button.new()
	sc_btn.text = "Scorecard"
	sc_btn.custom_minimum_size = Vector2(90, 34)
	sc_btn.pressed.connect(_open_scorecard)
	row.add_child(sc_btn)

	var pause_btn := Button.new()
	pause_btn.text = "Menu"
	pause_btn.custom_minimum_size = Vector2(68, 34)
	pause_btn.pressed.connect(open_pause_modal)
	row.add_child(pause_btn)

	var comm_panel := PanelContainer.new()
	comm_panel.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.04, 0.08, 0.16, 0.72), Color(1, 1, 1, 0.12), 6, 1))
	top_wrap.add_child(comm_panel)
	comm_lbl = Label.new()
	comm_lbl.text = "Welcome to Cricket Universe — Live Broadcast!"
	comm_lbl.add_theme_font_size_override("font_size", 13)
	comm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	comm_panel.add_child(comm_lbl)

	# Animated TV Broadcast Event Banner Card
	banner_card = PanelContainer.new()
	banner_card.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	banner_card.offset_top = 112
	banner_card.offset_left = -250
	banner_card.offset_right = 250
	banner_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.04, 0.07, 0.15, 0.94), UITheme.ACCENT_GOLD, 12, 2))
	banner_card.visible = false
	add_child(banner_card)
	var b_box := VBoxContainer.new()
	b_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_card.add_child(b_box)
	banner_lbl = Label.new()
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lbl.add_theme_font_size_override("font_size", 34)
	b_box.add_child(banner_lbl)
	banner_sub_lbl = Label.new()
	banner_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub_lbl.add_theme_font_size_override("font_size", 14)
	banner_sub_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	b_box.add_child(banner_sub_lbl)

func _build_batting_controls() -> void:
	bat_controls_root = Control.new()
	bat_controls_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bat_controls_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(bat_controls_root)

	swipe_zone = Control.new()
	swipe_zone.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	swipe_zone.offset_top = 105
	swipe_zone.offset_bottom = -200
	swipe_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	swipe_zone.gui_input.connect(_on_swipe_input)
	bat_controls_root.add_child(swipe_zone)

	# Directional Joystick Side
	joy_holder = VBoxContainer.new()
	joy_holder.add_theme_constant_override("separation", 4)
	bat_controls_root.add_child(joy_holder)

	shot_aim_lbl = Label.new()
	shot_aim_lbl.text = "AIM: STRAIGHT DRIVE"
	shot_aim_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shot_aim_lbl.add_theme_font_size_override("font_size", 12)
	shot_aim_lbl.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	joy_holder.add_child(shot_aim_lbl)

	shot_joystick = CricketJoystick.new()
	shot_joystick.direction_changed.connect(func(d: Vector2) -> void:
		if d.length_squared() > 0.04:
			last_aim_dir = d.normalized()
		shot_aim_lbl.text = "AIM: " + CricketJoystick.dir_shot_label(last_aim_dir)
	)
	joy_holder.add_child(shot_joystick)

	# Action Cluster Side
	shot_holder = VBoxContainer.new()
	shot_holder.add_theme_constant_override("separation", 8)
	bat_controls_root.add_child(shot_holder)

	var t_row := HBoxContainer.new()
	shot_holder.add_child(t_row)
	var t_lbl := Label.new()
	t_lbl.text = "TIMING"
	t_lbl.add_theme_font_size_override("font_size", 11)
	t_row.add_child(t_lbl)
	timing_feedback_lbl = Label.new()
	timing_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timing_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timing_feedback_lbl.add_theme_font_size_override("font_size", 12)
	timing_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	t_row.add_child(timing_feedback_lbl)

	timing_bar = ProgressBar.new()
	timing_bar.max_value = 100.0
	timing_bar.custom_minimum_size = Vector2(280, 14)
	timing_bar.show_percentage = false
	shot_holder.add_child(timing_bar)

	# Footwork + Contextual Running row
	run_row = HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 6)
	shot_holder.add_child(run_row)

	foot_btn = Button.new()
	foot_btn.text = "FRONT FOOT"
	foot_btn.custom_minimum_size = Vector2(105, 38)
	foot_btn.add_theme_font_size_override("font_size", 12)
	foot_btn.pressed.connect(_toggle_foot)
	run_row.add_child(foot_btn)

	run_btn = Button.new()
	run_btn.text = "RUN"
	run_btn.custom_minimum_size = Vector2(88, 38)
	UITheme.style_primary_btn(run_btn, UITheme.ACCENT_EMERALD)
	run_btn.pressed.connect(func() -> void: world.request_run_between_wickets())
	run_row.add_child(run_btn)

	cancel_run_btn = Button.new()
	cancel_run_btn.text = "CANCEL"
	cancel_run_btn.custom_minimum_size = Vector2(92, 38)
	UITheme.style_primary_btn(cancel_run_btn, UITheme.ACCENT_RED)
	cancel_run_btn.pressed.connect(func() -> void: world.cancel_run_between_wickets())
	run_row.add_child(cancel_run_btn)

	# Cricket 24 Curved Shot Buttons: Defend, Primary Shot, Loft, Special
	var shot_row := HBoxContainer.new()
	shot_row.add_theme_constant_override("separation", 8)
	shot_holder.add_child(shot_row)

	var def_btn := Button.new()
	def_btn.text = "DEFEND"
	def_btn.custom_minimum_size = Vector2(76, 68)
	def_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_primary_btn(def_btn, Color("#0284c7"))
	def_btn.pressed.connect(func() -> void:
		current_loft = false
		world.set_user_batting_loft(false)
		world.trigger_user_bat_swing(Vector2(0.0, -1.0), "DEFENSIVE")
	)
	shot_row.add_child(def_btn)

	var primary_btn := Button.new()
	primary_btn.text = "PLAY\nSHOT"
	primary_btn.custom_minimum_size = Vector2(92, 76)
	primary_btn.add_theme_font_size_override("font_size", 14)
	UITheme.style_primary_btn(primary_btn, UITheme.ACCENT_EMERALD)
	primary_btn.pressed.connect(func() -> void:
		world.set_user_batting_loft(current_loft)
		world.trigger_user_bat_swing(last_aim_dir)
	)
	shot_row.add_child(primary_btn)

	loft_btn = Button.new()
	loft_btn.text = "LOFT\nSIX"
	loft_btn.custom_minimum_size = Vector2(78, 72)
	loft_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_primary_btn(loft_btn, UITheme.ACCENT_GOLD)
	loft_btn.pressed.connect(func() -> void:
		world.set_user_batting_loft(true)
		world.trigger_user_bat_swing(last_aim_dir)
	)
	shot_row.add_child(loft_btn)

	special_btn = Button.new()
	special_btn.text = "SWEEP/\nSCOOP"
	special_btn.custom_minimum_size = Vector2(76, 68)
	special_btn.add_theme_font_size_override("font_size", 11)
	UITheme.style_primary_btn(special_btn, Color("#7c3aed"))
	special_btn.pressed.connect(func() -> void:
		var sp_name := "SCOOP" if absf(last_aim_dir.x) < 0.25 else ("REVERSE_SWEEP" if last_aim_dir.x > 0.25 else "SWEEP")
		world.set_user_batting_loft(current_loft)
		world.trigger_user_bat_swing(last_aim_dir, sp_name)
	)
	shot_row.add_child(special_btn)

	_apply_control_layout()

func _build_bowling_controls() -> void:
	bowl_controls_root = Control.new()
	bowl_controls_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bowl_controls_root.mouse_filter = Control.MOUSE_FILTER_PASS
	bowl_controls_root.visible = false
	add_child(bowl_controls_root)

	var pad_card := UITheme.make_card(Color(0.05, 0.09, 0.16, 0.88))
	pad_card.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	pad_card.offset_left = 18; pad_card.offset_right = 235
	pad_card.offset_top = -255; pad_card.offset_bottom = -16
	bowl_controls_root.add_child(pad_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	pad_card.add_child(pv)

	var top_p := HBoxContainer.new()
	pv.add_child(top_p)
	var plbl := Label.new()
	plbl.text = "PITCH SPOT"
	plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plbl.add_theme_font_size_override("font_size", 12)
	top_p.add_child(plbl)

	wicket_side_btn = Button.new()
	wicket_side_btn.text = "Over Wkt"
	wicket_side_btn.custom_minimum_size = Vector2(90, 28)
	wicket_side_btn.add_theme_font_size_override("font_size", 11)
	wicket_side_btn.pressed.connect(func() -> void:
		bowler_over_wicket = not bowler_over_wicket
		wicket_side_btn.text = "Over Wkt" if bowler_over_wicket else "Around Wkt"
		world.set_bowler_over_wicket(bowler_over_wicket)
	)
	top_p.add_child(wicket_side_btn)

	pitch_pad = Panel.new()
	pitch_pad.custom_minimum_size = Vector2(185, 138)
	pitch_pad.add_theme_stylebox_override("panel", UITheme.make_box(Color("#6b593d"), Color("#cbd5e1"), 6, 2))
	pitch_pad.gui_input.connect(_on_pitch_pad_input)
	pv.add_child(pitch_pad)

	pitch_dot = ColorRect.new()
	pitch_dot.color = Color("#22c55e")
	pitch_dot.size = Vector2(14, 14)
	pitch_dot.position = Vector2(85, 84)
	pitch_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pitch_pad.add_child(pitch_dot)

	var len_row := HBoxContainer.new()
	len_row.add_theme_constant_override("separation", 4)
	pv.add_child(len_row)
	var presets := [["Yrk", 0.94], ["Full", 0.72], ["Good", 0.45], ["Shrt", 0.16]]
	for lp in presets:
		var lb := Button.new()
		lb.text = lp[0]
		lb.custom_minimum_size = Vector2(44, 30)
		lb.add_theme_font_size_override("font_size", 11)
		var zv: float = float(lp[1])
		lb.pressed.connect(func() -> void:
			pitch_dot.position.y = zv * 124.0
			world.set_user_bowling_target((pitch_dot.position.x / 185.0) * 2.0 - 1.0, zv)
		)
		len_row.add_child(lb)

	var r_card := UITheme.make_card(Color(0.05, 0.09, 0.16, 0.88))
	r_card.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	r_card.offset_right = -18; r_card.offset_bottom = -16
	r_card.offset_left = -450; r_card.offset_top = -175
	bowl_controls_root.add_child(r_card)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	r_card.add_child(rv)

	delivery_bar = HBoxContainer.new()
	delivery_bar.add_theme_constant_override("separation", 6)
	rv.add_child(delivery_bar)

	var mlbl := Label.new()
	mlbl.text = "DELIVERY PACE & RELEASE ACCURACY"
	mlbl.add_theme_font_size_override("font_size", 12)
	rv.add_child(mlbl)

	speed_meter = ProgressBar.new()
	speed_meter.max_value = 100.0
	speed_meter.custom_minimum_size = Vector2(390, 20)
	speed_meter.show_percentage = false
	rv.add_child(speed_meter)

	bowl_launch_btn = Button.new()
	bowl_launch_btn.text = "BOWL DELIVERY"
	bowl_launch_btn.custom_minimum_size = Vector2(220, 46)
	UITheme.style_primary_btn(bowl_launch_btn, UITheme.ACCENT_GOLD)
	bowl_launch_btn.pressed.connect(_on_bowl_launch_pressed)
	rv.add_child(bowl_launch_btn)

func _build_fielding_controls() -> void:
	field_controls_root = Control.new()
	field_controls_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	field_controls_root.mouse_filter = Control.MOUSE_FILTER_PASS
	field_controls_root.visible = false
	add_child(field_controls_root)

	field_joystick = CricketJoystick.new()
	field_joystick.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	field_joystick.offset_left = 18; field_joystick.offset_right = 176
	field_joystick.offset_top = -176; field_joystick.offset_bottom = -18
	field_joystick.accent_color = UITheme.ACCENT_EMERALD
	field_controls_root.add_child(field_joystick)

	var f_right := HBoxContainer.new()
	f_right.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	f_right.offset_right = -18; f_right.offset_bottom = -18
	f_right.offset_left = -360; f_right.offset_top = -76
	f_right.add_theme_constant_override("separation", 8)
	field_controls_root.add_child(f_right)

	field_mode_btn = Button.new()
	field_mode_btn.text = "Field: Auto"
	field_mode_btn.custom_minimum_size = Vector2(110, 52)
	field_mode_btn.pressed.connect(func() -> void:
		manual_fielding_enabled = not manual_fielding_enabled
		field_mode_btn.text = "Field: Manual" if manual_fielding_enabled else "Field: Auto"
		field_joystick.visible = manual_fielding_enabled
	)
	f_right.add_child(field_mode_btn)

	var sw_btn := Button.new()
	sw_btn.text = "Switch"
	sw_btn.custom_minimum_size = Vector2(96, 52)
	sw_btn.pressed.connect(func() -> void: world.switch_manual_fielder())
	f_right.add_child(sw_btn)

	var dive_btn := Button.new()
	dive_btn.text = "DIVE"
	dive_btn.custom_minimum_size = Vector2(105, 52)
	UITheme.style_primary_btn(dive_btn, UITheme.ACCENT_GOLD)
	dive_btn.pressed.connect(func() -> void: world.trigger_manual_dive())
	f_right.add_child(dive_btn)

func _build_intro_and_replay_bars() -> void:
	# Skippable Match Intro Flyover Banner
	intro_overlay = UITheme.make_card(Color(0.04, 0.08, 0.16, 0.86), UITheme.ACCENT_GOLD)
	intro_overlay.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	intro_overlay.offset_left = -290; intro_overlay.offset_right = 290
	intro_overlay.offset_top = -170; intro_overlay.offset_bottom = -22
	intro_overlay.visible = false
	add_child(intro_overlay)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	intro_overlay.add_child(iv)
	intro_title_lbl = Label.new()
	intro_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_title_lbl.add_theme_font_size_override("font_size", 20)
	intro_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	iv.add_child(intro_title_lbl)
	intro_desc_lbl = Label.new()
	intro_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_desc_lbl.add_theme_font_size_override("font_size", 14)
	iv.add_child(intro_desc_lbl)
	var skip_intro := Button.new()
	skip_intro.text = "PLAY BALL — SKIP INTRO ▶▶"
	skip_intro.custom_minimum_size = Vector2(260, 44)
	UITheme.style_primary_btn(skip_intro, UITheme.ACCENT_EMERALD)
	skip_intro.pressed.connect(func() -> void:
		intro_overlay.visible = false
		world.prepare_next_ball()
	)
	iv.add_child(skip_intro)

	# Multi-Angle Slow-Mo Replay Switcher Bar
	replay_bar = UITheme.make_card(Color(0.04, 0.08, 0.16, 0.90), UITheme.ACCENT_SKY)
	replay_bar.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	replay_bar.offset_left = -330; replay_bar.offset_right = 330
	replay_bar.offset_top = -78; replay_bar.offset_bottom = -18
	replay_bar.visible = false
	add_child(replay_bar)
	var rr := HBoxContainer.new()
	rr.alignment = BoxContainer.ALIGNMENT_CENTER
	rr.add_theme_constant_override("separation", 6)
	replay_bar.add_child(rr)
	var angles := [
		["Front", CricketCameraRig.CamMode.REPLAY_FRONT],
		["Back", CricketCameraRig.CamMode.REPLAY_BACK],
		["Left", CricketCameraRig.CamMode.REPLAY_LEFT],
		["Right", CricketCameraRig.CamMode.REPLAY_RIGHT],
		["Contact", CricketCameraRig.CamMode.REPLAY_CONTACT]
	]
	for item in angles:
		var ab := Button.new()
		ab.text = item[0]
		ab.custom_minimum_size = Vector2(78, 38)
		var m_id: int = int(item[1])
		ab.pressed.connect(func() -> void: world.set_replay_angle(m_id))
		rr.add_child(ab)
	var done_rp := Button.new()
	done_rp.text = "End Replay"
	done_rp.custom_minimum_size = Vector2(105, 38)
	UITheme.style_primary_btn(done_rp, UITheme.ACCENT_RED)
	done_rp.pressed.connect(func() -> void:
		replay_bar.visible = false
		world.live_phase = Match3DWorld.LivePhase.POST_DELIVERY
		post_bar.visible = true
	)
	rr.add_child(done_rp)

func _build_post_bar_and_drs() -> void:
	post_bar = HBoxContainer.new()
	post_bar.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	post_bar.offset_bottom = -18
	post_bar.offset_top = -68
	post_bar.offset_left = -220
	post_bar.offset_right = 220
	post_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	post_bar.add_theme_constant_override("separation", 10)
	post_bar.visible = false
	add_child(post_bar)

	replay_btn = Button.new()
	replay_btn.text = "Slow-Mo Replay"
	replay_btn.custom_minimum_size = Vector2(138, 46)
	replay_btn.pressed.connect(func() -> void:
		post_bar.visible = false
		replay_bar.visible = true
		world.start_slomo_replay(CricketCameraRig.CamMode.REPLAY_FRONT)
	)
	post_bar.add_child(replay_btn)

	drs_btn = Button.new()
	drs_btn.text = "DRS Review"
	drs_btn.custom_minimum_size = Vector2(120, 46)
	UITheme.style_primary_btn(drs_btn, UITheme.ACCENT_SKY)
	drs_btn.pressed.connect(_on_drs_pressed)
	post_bar.add_child(drs_btn)

	next_ball_btn = Button.new()
	next_ball_btn.text = "Next Ball ▶"
	next_ball_btn.custom_minimum_size = Vector2(142, 46)
	UITheme.style_primary_btn(next_ball_btn, UITheme.ACCENT_EMERALD)
	next_ball_btn.pressed.connect(func() -> void:
		post_bar.visible = false
		drs_panel.visible = false
		world.prepare_next_ball()
	)
	post_bar.add_child(next_ball_btn)

	drs_panel = UITheme.make_card(Color(0.05, 0.09, 0.18, 0.94), UITheme.ACCENT_SKY)
	drs_panel.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	drs_panel.offset_right = -18
	drs_panel.offset_top = 120
	drs_panel.offset_left = -310
	drs_panel.offset_bottom = 300
	drs_panel.visible = false
	add_child(drs_panel)
	drs_text = Label.new()
	drs_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	drs_panel.add_child(drs_text)

func _build_modals() -> void:
	# Pause Modal
	pause_modal = UITheme.make_card()
	pause_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	pause_modal.offset_left = -220; pause_modal.offset_right = 220
	pause_modal.offset_top = -225; pause_modal.offset_bottom = 225
	pause_modal.visible = false
	add_child(pause_modal)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	pause_modal.add_child(pv)
	var ptitle := Label.new()
	ptitle.text = "MATCH OPTIONS"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 20)
	pv.add_child(ptitle)
	var p_btns := [
		["Resume Match", func() -> void: pause_modal.visible = false],
		["Camera Angles & Framing", open_camera_modal],
		["Simulate Current Over", func() -> void: _sim_step("OVER")],
		["Simulate Current Innings", func() -> void: _sim_step("INNINGS")],
		["Simulate Full Match", func() -> void: _sim_step("MATCH")],
		["Save & Exit to Main Menu", _on_save_exit_pressed]
	]
	for item in p_btns:
		var b := Button.new()
		b.text = item[0]
		b.custom_minimum_size = Vector2(360, 44)
		b.pressed.connect(item[1])
		pv.add_child(b)

	# Live Camera Selector & Height/Distance/Zoom Modal
	cam_modal = UITheme.make_card()
	cam_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	cam_modal.offset_left = -260; cam_modal.offset_right = 260
	cam_modal.offset_top = -230; cam_modal.offset_bottom = 230
	cam_modal.visible = false
	add_child(cam_modal)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	cam_modal.add_child(cv)
	var ct := Label.new()
	ct.text = "CAMERA ANGLES & FRAMING"
	ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ct.add_theme_font_size_override("font_size", 19)
	cv.add_child(ct)

	var c_grid := GridContainer.new()
	c_grid.columns = 2
	c_grid.add_theme_constant_override("h_separation", 8)
	c_grid.add_theme_constant_override("v_separation", 8)
	cv.add_child(c_grid)
	var cam_choices := [
		["Front-Facing Batter", CricketCameraRig.CamMode.BAT_FRONT_FACING, "BAT_FRONT_FACING"],
		["Behind Batter", CricketCameraRig.CamMode.BAT_BEHIND, "BAT_BEHIND"],
		["Left-Side", CricketCameraRig.CamMode.SIDE_LEFT, "SIDE_LEFT"],
		["Right-Side", CricketCameraRig.CamMode.SIDE_RIGHT, "SIDE_RIGHT"],
		["TV Broadcast", CricketCameraRig.CamMode.BROADCAST, "BROADCAST"],
		["Bowler View", CricketCameraRig.CamMode.BOWLER_CAM, "BOWLER_CAM"]
	]
	for item in cam_choices:
		var cb := Button.new()
		cb.text = item[0]
		cb.custom_minimum_size = Vector2(220, 38)
		var cid: int = int(item[1])
		var cname: String = str(item[2])
		cb.pressed.connect(func() -> void:
			world.set_camera_mode(cid)
			settings_changed_in_match.emit(-1, -1, cname)
		)
		c_grid.add_child(cb)

	cam_h_slider = _add_slider_row(cv, "Height Offset", -0.8, 2.0, 0.05)
	cam_d_slider = _add_slider_row(cv, "Distance Offset", -2.5, 4.0, 0.1)
	cam_z_slider = _add_slider_row(cv, "Telephoto Zoom", -8.0, 14.0, 0.5)
	var apply_cam := Button.new()
	apply_cam.text = "Done"
	apply_cam.custom_minimum_size = Vector2(180, 40)
	UITheme.style_primary_btn(apply_cam, UITheme.ACCENT_EMERALD)
	apply_cam.pressed.connect(func() -> void: cam_modal.visible = false)
	cv.add_child(apply_cam)

	# Scorecard Modal
	scorecard_modal = UITheme.make_card()
	scorecard_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	scorecard_modal.offset_left = -430; scorecard_modal.offset_right = 430
	scorecard_modal.offset_top = -265; scorecard_modal.offset_bottom = 265
	scorecard_modal.visible = false
	add_child(scorecard_modal)
	var sv := VBoxContainer.new()
	scorecard_modal.add_child(sv)
	scorecard_text = RichTextLabel.new()
	scorecard_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scorecard_text.bbcode_enabled = true
	sv.add_child(scorecard_text)
	var close_sc := Button.new()
	close_sc.text = "Close Scorecard"
	close_sc.custom_minimum_size = Vector2(180, 42)
	close_sc.pressed.connect(func() -> void: scorecard_modal.visible = false)
	sv.add_child(close_sc)

	# Bowler Picker Modal
	bowler_modal = UITheme.make_card()
	bowler_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	bowler_modal.offset_left = -220; bowler_modal.offset_right = 220
	bowler_modal.offset_top = -210; bowler_modal.offset_bottom = 210
	bowler_modal.visible = false
	add_child(bowler_modal)
	var bv_wrap := VBoxContainer.new()
	bowler_modal.add_child(bv_wrap)
	var btitle := Label.new()
	btitle.text = "SELECT NEXT BOWLER"
	btitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btitle.add_theme_font_size_override("font_size", 18)
	bv_wrap.add_child(btitle)
	bowler_list_box = VBoxContainer.new()
	bowler_list_box.add_theme_constant_override("separation", 6)
	bv_wrap.add_child(bowler_list_box)

	# Innings Break / Match Result Modal
	result_modal = UITheme.make_card()
	result_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	result_modal.offset_left = -270; result_modal.offset_right = 270
	result_modal.offset_top = -175; result_modal.offset_bottom = 175
	result_modal.visible = false
	add_child(result_modal)
	var rv := VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 12)
	result_modal.add_child(rv)
	result_title_lbl = Label.new()
	result_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_title_lbl.add_theme_font_size_override("font_size", 24)
	result_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	rv.add_child(result_title_lbl)
	result_desc_lbl = Label.new()
	result_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	rv.add_child(result_desc_lbl)

	innings_break_btn = Button.new()
	innings_break_btn.text = "Start Next Innings"
	innings_break_btn.custom_minimum_size = Vector2(240, 48)
	UITheme.style_primary_btn(innings_break_btn, UITheme.ACCENT_EMERALD)
	innings_break_btn.pressed.connect(_on_result_modal_action)
	rv.add_child(innings_break_btn)

	var exit_res_btn := Button.new()
	exit_res_btn.text = "View Scorecard / Exit"
	exit_res_btn.custom_minimum_size = Vector2(240, 42)
	exit_res_btn.pressed.connect(func() -> void:
		if world.match_state.phase == MatchState.Phase.COMPLETED:
			quit_to_menu_requested.emit()
		else:
			_open_scorecard()
	)
	rv.add_child(exit_res_btn)

func _add_slider_row(parent: VBoxContainer, label_txt: String, mn: float, mx: float, stp: float) -> HSlider:
	var r := HBoxContainer.new()
	parent.add_child(r)
	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size = Vector2(140, 26)
	l.add_theme_font_size_override("font_size", 13)
	r.add_child(l)
	var sl := HSlider.new()
	sl.min_value = mn; sl.max_value = mx; sl.step = stp
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(_v: float) -> void:
		if world != null:
			world.set_camera_adjustments(cam_h_slider.value, cam_d_slider.value, cam_z_slider.value)
	)
	r.add_child(sl)
	return sl

func open_pause_modal() -> void:
	ui_click_sfx.play()
	pause_modal.visible = not pause_modal.visible
	cam_modal.visible = false

func open_camera_modal() -> void:
	ui_click_sfx.play()
	pause_modal.visible = false
	cam_modal.visible = true

func handle_back_navigation() -> bool:
	if cam_modal.visible:
		cam_modal.visible = false
		return true
	if scorecard_modal.visible:
		scorecard_modal.visible = false
		return true
	if not result_modal.visible:
		pause_modal.visible = not pause_modal.visible
		return true
	return false

func _sync_intro_overlay() -> void:
	if world == null or world.match_state == null:
		return
	var is_intro := (world.live_phase == Match3DWorld.LivePhase.IDLE and world.cam_rig != null and world.cam_rig.mode == CricketCameraRig.CamMode.CINEMATIC_FLYOVER)
	intro_overlay.visible = is_intro
	if is_intro:
		var m := world.match_state
		intro_title_lbl.text = "%s  VS  %s" % [m.team_a.short_code, m.team_b.short_code]
		intro_desc_lbl.text = "%s • %s Pitch • %s | %s won toss" % [
			m.format.display_name, m.pitch_type.capitalize(), m.time_of_day.capitalize(),
			m.get_team(m.toss_winner_id).name if m.get_team(m.toss_winner_id) else "Host"
		]

func _process(delta: float) -> void:
	if world == null:
		return
	if banner_timer > 0.0:
		banner_timer -= delta
		if banner_timer <= 0.0:
			banner_card.visible = false
	if timing_feedback_timer > 0.0:
		timing_feedback_timer -= delta
		if timing_feedback_timer <= 0.0:
			timing_feedback_lbl.text = ""

	if world.live_phase == Match3DWorld.LivePhase.BALL_IN_FLIGHT:
		timing_bar.value = world.get_timing_indicator_progress() * 100.0
	else:
		timing_bar.value = 0.0

	if world.live_phase == Match3DWorld.LivePhase.AIM_BOWLING:
		meter_phase += delta * 3.4
		speed_meter.value = (sin(meter_phase) * 0.5 + 0.5) * 100.0

	# Context-sensitive fielding joystick & running buttons
	var outfield_live := world.live_phase == Match3DWorld.LivePhase.BALL_IN_OUTFIELD
	run_btn.visible = outfield_live
	cancel_run_btn.visible = outfield_live
	field_controls_root.visible = world.is_user_bowling() and outfield_live
	field_joystick.visible = manual_fielding_enabled and field_controls_root.visible
	if field_joystick.visible and field_joystick.value.length_squared() > 0.04:
		world.move_manual_fielder(field_joystick.value, delta)

func _on_swipe_input(ev: InputEvent) -> void:
	if world == null or not world.is_user_batting():
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			is_swiping = true; swipe_start = ev.position
		elif is_swiping:
			is_swiping = false; _dispatch_swipe(ev.position - swipe_start)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			is_swiping = true; swipe_start = ev.position
		elif is_swiping:
			is_swiping = false; _dispatch_swipe(ev.position - swipe_start)

func _dispatch_swipe(delta_vec: Vector2) -> void:
	if delta_vec.length() < 18.0:
		return
	var dir_xz := delta_vec.normalized()
	last_aim_dir = dir_xz
	shot_aim_lbl.text = "AIM: " + CricketJoystick.dir_shot_label(dir_xz)
	world.set_user_batting_loft(current_loft)
	world.trigger_user_bat_swing(dir_xz)

func _on_pitch_pad_input(ev: InputEvent) -> void:
	if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventScreenDrag) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		var lp: Vector2 = ev.position
		var sz := pitch_pad.size
		var xn := clampf((lp.x / maxf(1.0, sz.x)) * 2.0 - 1.0, -1.0, 1.0)
		var zn := clampf(lp.y / maxf(1.0, sz.y), 0.0, 1.0)
		pitch_dot.position = Vector2(clampf(lp.x - 7, 2, sz.x - 16), clampf(lp.y - 7, 2, sz.y - 16))
		world.set_user_bowling_target(xn, zn)

func _on_bowl_launch_pressed() -> void:
	ui_click_sfx.play()
	var meter_norm := speed_meter.value / 100.0
	var acc := 1.0 - absf(meter_norm - 0.85) * 1.1
	world.launch_user_delivery(clampf(acc, 0.25, 1.0), meter_norm)

func _toggle_foot() -> void:
	ui_click_sfx.play()
	current_foot = "BACK" if current_foot == "FRONT" else "FRONT"
	foot_btn.text = current_foot + " FOOT"
	world.set_user_batting_foot(current_foot)

func _on_state_updated(m: MatchState) -> void:
	if m == null:
		return
	var inn := m.get_current_innings()
	if inn == null:
		return
	var bat_team := m.get_batting_team()
	var bowl_team := m.get_bowling_team()
	if bat_team != null:
		team_badge_rect.color = bat_team.primary_color

	score_lbl.text = "%s %d/%d" % [bat_team.short_code, inn.total_runs, inn.wickets]
	overs_lbl.text = "Ov %s | CRR %.2f" % [m.format.format_overs(inn.legal_balls), inn.get_run_rate(m.format.balls_per_over)]
	if inn.target_runs > 0:
		var need := maxi(0, inn.target_runs - inn.total_runs)
		var rem_balls := maxi(0, m.format.max_balls_per_innings - inn.legal_balls)
		target_lbl.text = "Need %d (%db) • RRR %.2f" % [need, rem_balls, inn.get_required_run_rate(m.format)]
	else:
		var pp := m.format.get_active_powerplay_label(inn.legal_balls + 1)
		target_lbl.text = ("%s • %s" % [m.format.display_name, pp]) if pp != "" else m.format.display_name

	var sid := inn.get_striker_id()
	var nsid := inn.get_non_striker_id()
	var sb: Dictionary = inn.batting_card.get(sid, {})
	var nsb: Dictionary = inn.batting_card.get(nsid, {})
	batters_lbl.text = "%s* %d(%d)   %s %d(%d)" % [
		str(sb.get("name", "Bat1")), int(sb.get("runs", 0)), int(sb.get("balls", 0)),
		str(nsb.get("name", "Bat2")), int(nsb.get("runs", 0)), int(nsb.get("balls", 0))
	]
	partnership_lbl.text = "Partnership: %d (%d)" % [world.partnership_runs, world.partnership_balls]

	var bwc: Dictionary = inn.bowling_card.get(inn.current_bowler_id, {})
	bowler_lbl.text = "%s %s-%d-%d-%d" % [
		str(bwc.get("name", "Bowl")), m.format.format_overs(int(bwc.get("balls", 0))),
		int(bwc.get("maidens", 0)), int(bwc.get("runs", 0)), int(bwc.get("wickets", 0))
	]
	over_balls_lbl.text = " ".join(inn.current_over_events)
	free_hit_pill.visible = inn.is_free_hit

	var user_bat := world.is_user_batting()
	var user_bowl := world.is_user_bowling()
	bat_controls_root.visible = user_bat and not (world.live_phase in [Match3DWorld.LivePhase.POST_DELIVERY, Match3DWorld.LivePhase.SLOMO_REPLAY, Match3DWorld.LivePhase.IDLE])
	bowl_controls_root.visible = user_bowl and (world.live_phase == Match3DWorld.LivePhase.AIM_BOWLING)
	replay_bar.visible = (world.live_phase == Match3DWorld.LivePhase.SLOMO_REPLAY)

	if bowl_controls_root.visible:
		_refresh_delivery_buttons(bowl_team.get_player(inn.current_bowler_id))

	if m.phase == MatchState.Phase.INNINGS_BREAK and not world.is_practice_mode:
		result_title_lbl.text = "INNINGS BREAK"
		result_desc_lbl.text = "%s posted %d/%d (%s overs)\nTarget: %d" % [
			bat_team.name, inn.total_runs, inn.wickets,
			m.format.format_overs(inn.legal_balls), inn.total_runs + 1
		]
		innings_break_btn.text = "Start Chase"
		result_modal.visible = true

func _refresh_delivery_buttons(bowler: PlayerData) -> void:
	for ch in delivery_bar.get_children():
		ch.queue_free()
	for dtype in CricketAI.get_available_deliveries(bowler):
		var b := Button.new()
		b.text = CricketAI.delivery_name(dtype)
		b.custom_minimum_size = Vector2(76, 36)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void:
			ui_click_sfx.play()
			world.set_user_delivery_type(dtype)
		)
		delivery_bar.add_child(b)

func _on_delivery_resolved(summary: Dictionary) -> void:
	var ev: DeliveryEvent = summary["event"]
	var t_lbl := str(summary.get("timing_label", ""))
	delivery_meta_lbl.text = "%.0f km/h\n%s" % [ev.ball_speed_kmh, t_lbl]
	if t_lbl != "":
		timing_feedback_lbl.text = t_lbl
		timing_feedback_timer = 1.8

	if world.commentary_enabled:
		comm_lbl.text = str(summary.get("commentary", ""))

	var milestone := str(summary.get("milestone", ""))
	if milestone == "HAT_TRICK":
		_show_banner("HAT-TRICK!", Color("#ec4899"), "Three wickets in three consecutive balls!")
	elif ev.dismissal_type != DeliveryEvent.DismissalType.NONE:
		_show_banner("WICKET!", UITheme.ACCENT_RED, DeliveryEvent.dismissal_name(ev.dismissal_type).to_upper())
	elif milestone == "CENTURY":
		_show_banner("CENTURY! 100", UITheme.ACCENT_GOLD, "Sensational hundred!")
	elif milestone == "HALF_CENTURY":
		_show_banner("HALF CENTURY! 50", UITheme.ACCENT_GOLD, "Classy fifty!")
	elif ev.boundary_type == DeliveryEvent.BoundaryType.SIX:
		_show_banner("MAXIMUM SIX!", UITheme.ACCENT_GOLD, "%.0f km/h • %s" % [ev.ball_speed_kmh, ev.shot_name.replace("_", " ")])
	elif ev.boundary_type == DeliveryEvent.BoundaryType.FOUR:
		_show_banner("FOUR!", UITheme.ACCENT_EMERALD, ev.shot_name.replace("_", " "))
	elif ev.extra_type == DeliveryEvent.ExtraType.NO_BALL:
		_show_banner("NO BALL", UITheme.ACCENT_SKY, "FREE HIT NEXT DELIVERY!")

	replay_btn.visible = bool(summary.get("can_replay", false))
	drs_btn.visible = bool(summary.get("can_drs", false))
	post_bar.visible = true

func _show_banner(txt: String, col: Color, sub: String = "") -> void:
	banner_lbl.text = txt
	banner_sub_lbl.text = sub
	banner_lbl.add_theme_color_override("font_color", col)
	banner_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.04, 0.07, 0.15, 0.94), col, 12, 2))
	banner_card.visible = true
	banner_card.scale = Vector2(0.84, 0.84)
	var tw := create_tween()
	tw.tween_property(banner_card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	banner_timer = 2.4

func _on_replay_finished() -> void:
	replay_bar.visible = false
	post_bar.visible = true

func _on_drs_pressed() -> void:
	post_bar.visible = false
	var res := world.start_drs_review()
	drs_panel.visible = true
	drs_text.text = "DRS BALL TRACKING\n\nPitching: %s\nImpact: %s\nWickets: %s\n\nDecision: %s" % [
		str(res.get("pitch_zone", "-")),
		str(res.get("impact_zone", "-")),
		"HITTING" if bool(res.get("hitting_stumps", false)) else "MISSING",
		"OUT" if bool(res.get("is_out", false)) else "NOT OUT"
	]

func _on_drs_completed(_res: Dictionary) -> void:
	post_bar.visible = true

func _on_bowler_selection_required(avail: Array[PlayerData]) -> void:
	for ch in bowler_list_box.get_children():
		ch.queue_free()
	for b in avail:
		var btn := Button.new()
		btn.text = "%s (%s | Spd %d)" % [b.short_name, "Spin" if b.is_spin_bowler() else "Pace", b.bowling_speed]
		btn.custom_minimum_size = Vector2(360, 42)
		btn.pressed.connect(func() -> void:
			CricketRulesEngine.set_next_bowler(world.match_state, b.id)
			bowler_modal.visible = false
			world.prepare_next_ball()
		)
		bowler_list_box.add_child(btn)
	bowler_modal.visible = true

func _on_match_completed(m: MatchState) -> void:
	post_bar.visible = false
	replay_bar.visible = false
	_show_banner("MATCH WON!", UITheme.ACCENT_EMERALD, m.result_text)
	result_title_lbl.text = "MATCH COMPLETED"
	var pom := ""
	if m.player_of_match_id != "":
		var pa := m.team_a.get_player(m.player_of_match_id)
		var pb := m.team_b.get_player(m.player_of_match_id)
		var p := pa if pa != null else pb
		if p != null:
			pom = "\nPlayer of the Match: %s" % p.full_name
	result_desc_lbl.text = m.result_text + pom
	innings_break_btn.text = "Finish & Return"
	result_modal.visible = true

func _on_result_modal_action() -> void:
	result_modal.visible = false
	if world.match_state.phase == MatchState.Phase.INNINGS_BREAK:
		CricketRulesEngine.start_next_innings(world.match_state, CricketRulesEngine.can_enforce_follow_on(world.match_state))
		world.prepare_next_ball()
	else:
		quit_to_menu_requested.emit()

func _on_save_exit_pressed() -> void:
	pause_modal.visible = false
	match_saved_exit_requested.emit()

func _sim_step(scope: String) -> void:
	pause_modal.visible = false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	match scope:
		"OVER":
			MatchSimulator.simulate_over(world.match_state, rng, world.match_state.difficulty)
		"INNINGS":
			MatchSimulator.simulate_innings(world.match_state, rng, world.match_state.difficulty)
		"MATCH":
			MatchSimulator.simulate_full_match(world.match_state, rng, world.match_state.difficulty)
	_on_state_updated(world.match_state)
	if world.match_state.phase == MatchState.Phase.COMPLETED:
		_on_match_completed(world.match_state)
	elif world.match_state.phase != MatchState.Phase.INNINGS_BREAK:
		world.prepare_next_ball()

func _open_scorecard() -> void:
	if world == null or world.match_state == null:
		return
	var lines: Array[String] = []
	if world.match_state.result_text != "":
		lines.append("[b][color=#10b981]%s[/color][/b]\n" % world.match_state.result_text)
	for inn in world.match_state.innings_list:
		var bt := world.match_state.get_team(inn.batting_team_id)
		lines.append("[b][color=#f59e0b]%s — %d/%d (%s overs)[/color][/b]" % [
			bt.name if bt else inn.batting_team_id,
			inn.total_runs, inn.wickets, world.match_state.format.format_overs(inn.legal_balls)
		])
		for pid in inn.batting_order_ids:
			var bc: Dictionary = inn.batting_card.get(pid, {})
			if bool(bc.get("batted", false)):
				var sr := 0.0 if int(bc["balls"]) == 0 else float(bc["runs"]) * 100.0 / float(bc["balls"])
				lines.append("  %-18s %-24s %3d (%d)  4s:%d 6s:%d SR:%.1f" % [
					str(bc["name"]), str(bc["dismissal_text"]),
					int(bc["runs"]), int(bc["balls"]), int(bc["fours"]), int(bc["sixes"]), sr
				])
		lines.append("  Extras: %d (Wd %d, Nb %d, B %d, Lb %d)" % [inn.total_extras(), inn.wides, inn.no_balls, inn.byes, inn.leg_byes])
		if not inn.fall_of_wickets.is_empty():
			var fows: Array[String] = []
			for fw in inn.fall_of_wickets:
				fows.append("%s/%s (%s)" % [str(fw.get("runs", 0)), str(fw.get("wicket", 0)), str(fw.get("batter_name", ""))])
			lines.append("  [color=#f87171]FoW:[/color] " + ", ".join(fows))
		lines.append("  [color=#38bdf8]Bowling:[/color]")
		for pid in inn.bowling_squad_ids:
			var bw: Dictionary = inn.bowling_card.get(pid, {})
			var balls_b := int(bw.get("balls", 0))
			if balls_b > 0 or int(bw.get("wides", 0)) > 0 or int(bw.get("no_balls", 0)) > 0:
				var econ := 0.0 if balls_b == 0 else float(bw["runs"]) / (float(balls_b) / 6.0)
				lines.append("  %-18s %s-%d-%d-%d  (Econ %.2f)" % [
					str(bw["name"]), world.match_state.format.format_overs(balls_b),
					int(bw["maidens"]), int(bw["runs"]), int(bw["wickets"]), econ
				])
		lines.append("")
	scorecard_text.text = "\n".join(lines)
	scorecard_modal.visible = true
