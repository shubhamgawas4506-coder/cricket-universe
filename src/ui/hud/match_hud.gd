class_name MatchHUD
extends Control

signal quit_to_menu_requested()
signal match_saved_exit_requested()
signal settings_changed_in_match(preset: int, fps: int, cam_name: String)

var world: Match3DWorld
var ui_click_sfx: AudioStreamPlayer

# Top Broadcast Scorebug
var score_lbl: Label
var overs_lbl: Label
var target_lbl: Label
var batters_lbl: Label
var bowler_lbl: Label
var over_balls_lbl: Label
var free_hit_pill: Label
var comm_lbl: Label
var banner_lbl: Label
var banner_timer: float = 0.0

# Batting Controls
var bat_controls_root: Control
var swipe_zone: Control
var swipe_start: Vector2 = Vector2.ZERO
var is_swiping: bool = false
var foot_btn: Button
var loft_btn: Button
var timing_bar: ProgressBar
var run_btn: Button
var cancel_run_btn: Button

# Bowling Controls
var bowl_controls_root: Control
var pitch_pad: Control
var pitch_dot: ColorRect
var delivery_bar: HBoxContainer
var speed_meter: ProgressBar
var meter_phase: float = 0.0
var bowl_launch_btn: Button

# Post-delivery / Replay / DRS / Next
var post_bar: HBoxContainer
var next_ball_btn: Button
var replay_btn: Button
var drs_btn: Button
var drs_panel: PanelContainer
var drs_text: Label

# Modals
var pause_modal: PanelContainer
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
	_build_post_bar_and_drs()
	_build_modals()

func bind_world(p_world: Match3DWorld, p_control_mode: String = "HYBRID") -> void:
	_ensure_initialized()
	world = p_world
	control_mode = p_control_mode
	world.state_updated.connect(_on_state_updated)
	world.delivery_resolved.connect(_on_delivery_resolved)
	world.match_completed.connect(_on_match_completed)
	world.replay_finished.connect(_on_replay_finished)
	world.drs_completed.connect(_on_drs_completed)
	world.bowler_selection_required.connect(_on_bowler_selection_required)
	_on_state_updated(world.match_state)

func _build_top_broadcast_bar() -> void:
	var top_wrap := VBoxContainer.new()
	top_wrap.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	top_wrap.offset_left = 14
	top_wrap.offset_right = -14
	top_wrap.offset_top = 10
	top_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_wrap)

	var bug := PanelContainer.new()
	bug.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.04, 0.08, 0.16, 0.90), Color("#38bdf8"), 10, 1))
	top_wrap.add_child(bug)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bug.add_child(row)

	score_lbl = Label.new()
	score_lbl.add_theme_font_size_override("font_size", 22)
	score_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	row.add_child(score_lbl)

	overs_lbl = Label.new()
	overs_lbl.add_theme_font_size_override("font_size", 16)
	row.add_child(overs_lbl)

	target_lbl = Label.new()
	target_lbl.add_theme_font_size_override("font_size", 15)
	target_lbl.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	row.add_child(target_lbl)

	batters_lbl = Label.new()
	batters_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	batters_lbl.add_theme_font_size_override("font_size", 14)
	row.add_child(batters_lbl)

	bowler_lbl = Label.new()
	bowler_lbl.add_theme_font_size_override("font_size", 14)
	bowler_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	row.add_child(bowler_lbl)

	over_balls_lbl = Label.new()
	over_balls_lbl.add_theme_font_size_override("font_size", 15)
	over_balls_lbl.add_theme_color_override("font_color", UITheme.ACCENT_EMERALD)
	row.add_child(over_balls_lbl)

	free_hit_pill = Label.new()
	free_hit_pill.text = " FREE HIT "
	free_hit_pill.visible = false
	free_hit_pill.add_theme_color_override("font_color", Color("#fef08a"))
	row.add_child(free_hit_pill)

	var sc_btn := Button.new()
	sc_btn.text = "Scorecard"
	sc_btn.custom_minimum_size = Vector2(98, 36)
	sc_btn.pressed.connect(_open_scorecard)
	row.add_child(sc_btn)

	var pause_btn := Button.new()
	pause_btn.text = "Menu"
	pause_btn.custom_minimum_size = Vector2(74, 36)
	pause_btn.pressed.connect(func() -> void:
		ui_click_sfx.play()
		pause_modal.visible = true
	)
	row.add_child(pause_btn)

	var comm_panel := PanelContainer.new()
	comm_panel.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.05, 0.10, 0.19, 0.78), Color(1, 1, 1, 0.12), 6, 1))
	top_wrap.add_child(comm_panel)
	comm_lbl = Label.new()
	comm_lbl.text = "Welcome to Cricket Universe — Live 3D Matchday!"
	comm_lbl.add_theme_font_size_override("font_size", 14)
	comm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	comm_panel.add_child(comm_lbl)

	# Center Big Event Banner
	banner_lbl = Label.new()
	banner_lbl.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	banner_lbl.offset_top = 120
	banner_lbl.offset_left = -260
	banner_lbl.offset_right = 260
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lbl.add_theme_font_size_override("font_size", 42)
	banner_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	banner_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	banner_lbl.add_theme_constant_override("outline_size", 6)
	banner_lbl.visible = false
	add_child(banner_lbl)

func _build_batting_controls() -> void:
	bat_controls_root = Control.new()
	bat_controls_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bat_controls_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(bat_controls_root)

	# Full-area swipe zone for natural touch batting
	swipe_zone = Control.new()
	swipe_zone.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	swipe_zone.offset_top = 105
	swipe_zone.offset_bottom = -135
	swipe_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	swipe_zone.gui_input.connect(_on_swipe_input)
	bat_controls_root.add_child(swipe_zone)

	# Left cluster: Footwork + Loft + Timing Meter
	var left_box := VBoxContainer.new()
	left_box.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	left_box.offset_left = 18
	left_box.offset_bottom = -18
	left_box.offset_top = -170
	left_box.offset_right = 225
	left_box.add_theme_constant_override("separation", 8)
	bat_controls_root.add_child(left_box)

	var t_lbl := Label.new()
	t_lbl.text = "TIMING (Green = Sweet Spot)"
	t_lbl.add_theme_font_size_override("font_size", 12)
	left_box.add_child(t_lbl)

	timing_bar = ProgressBar.new()
	timing_bar.max_value = 100.0
	timing_bar.custom_minimum_size = Vector2(200, 18)
	timing_bar.show_percentage = false
	left_box.add_child(timing_bar)

	var toggle_row := HBoxContainer.new()
	toggle_row.add_theme_constant_override("separation", 8)
	left_box.add_child(toggle_row)

	foot_btn = Button.new()
	foot_btn.text = "FOOT: FRONT"
	foot_btn.custom_minimum_size = Vector2(105, 48)
	foot_btn.pressed.connect(_toggle_foot)
	toggle_row.add_child(foot_btn)

	loft_btn = Button.new()
	loft_btn.text = "GROUND"
	loft_btn.custom_minimum_size = Vector2(92, 48)
	loft_btn.pressed.connect(_toggle_loft)
	toggle_row.add_child(loft_btn)

	var run_row := HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 8)
	left_box.add_child(run_row)
	run_btn = Button.new()
	run_btn.text = "RUN"
	run_btn.custom_minimum_size = Vector2(98, 44)
	UITheme.style_primary_btn(run_btn, UITheme.ACCENT_EMERALD)
	run_btn.pressed.connect(func() -> void: world.request_run_between_wickets())
	run_row.add_child(run_btn)

	cancel_run_btn = Button.new()
	cancel_run_btn.text = "STAY"
	cancel_run_btn.custom_minimum_size = Vector2(98, 44)
	UITheme.style_primary_btn(cancel_run_btn, UITheme.ACCENT_RED)
	cancel_run_btn.pressed.connect(func() -> void: world.cancel_run_between_wickets())
	run_row.add_child(cancel_run_btn)

	# Right cluster: 3x3 Shot Wheel + Swipe Hint
	var right_box := VBoxContainer.new()
	right_box.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	right_box.offset_right = -18
	right_box.offset_bottom = -16
	right_box.offset_left = -280
	right_box.offset_top = -195
	bat_controls_root.add_child(right_box)

	var hint := Label.new()
	hint.text = "SWIPE SCREEN or TAP SHOT DIRECTION"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	right_box.add_child(hint)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	right_box.add_child(grid)

	var dirs := [
		["Pull / Leg", Vector2(-0.85, -0.45)],
		["Straight", Vector2(0.0, -1.0)],
		["Cover", Vector2(0.85, -0.55)],
		["Square Leg", Vector2(-1.0, 0.0)],
		["Defend", Vector2(0.05, -0.85)],
		["Cut / Point", Vector2(1.0, 0.05)],
		["Fine Leg", Vector2(-0.7, 0.7)],
		["Leave", Vector2.ZERO],
		["Third Man", Vector2(0.7, 0.7)]
	]
	for item in dirs:
		var b := Button.new()
		b.text = item[0]
		b.custom_minimum_size = Vector2(82, 44)
		b.add_theme_font_size_override("font_size", 12)
		var dv: Vector2 = item[1]
		b.pressed.connect(func() -> void:
			if item[0] == "Defend":
				current_loft = false
				loft_btn.text = "GROUND"
				world.set_user_batting_loft(false)
			if dv != Vector2.ZERO:
				world.trigger_user_bat_swing(dv)
		)
		grid.add_child(b)

func _build_bowling_controls() -> void:
	bowl_controls_root = Control.new()
	bowl_controls_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bowl_controls_root.mouse_filter = Control.MOUSE_FILTER_PASS
	bowl_controls_root.visible = false
	add_child(bowl_controls_root)

	# Left: Pitch Target Pad
	var pad_card := UITheme.make_card()
	pad_card.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	pad_card.offset_left = 18
	pad_card.offset_bottom = -18
	pad_card.offset_top = -230
	pad_card.offset_right = 215
	bowl_controls_root.add_child(pad_card)

	var pv := VBoxContainer.new()
	pad_card.add_child(pv)
	var plbl := Label.new()
	plbl.text = "TAP PITCH SPOT (Line / Length)"
	plbl.add_theme_font_size_override("font_size", 12)
	pv.add_child(plbl)

	pitch_pad = Panel.new()
	pitch_pad.custom_minimum_size = Vector2(165, 160)
	pitch_pad.add_theme_stylebox_override("panel", UITheme.make_box(Color("#6b593d"), Color("#cbd5e1"), 6, 2))
	pitch_pad.gui_input.connect(_on_pitch_pad_input)
	pv.add_child(pitch_pad)

	pitch_dot = ColorRect.new()
	pitch_dot.color = Color("#22c55e")
	pitch_dot.size = Vector2(14, 14)
	pitch_dot.position = Vector2(80, 95)
	pitch_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pitch_pad.add_child(pitch_dot)

	# Right: Variations + Speed Meter + BOWL Button
	var r_card := UITheme.make_card()
	r_card.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	r_card.offset_right = -18
	r_card.offset_bottom = -18
	r_card.offset_left = -430
	r_card.offset_top = -175
	bowl_controls_root.add_child(r_card)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	r_card.add_child(rv)

	delivery_bar = HBoxContainer.new()
	delivery_bar.add_theme_constant_override("separation", 6)
	rv.add_child(delivery_bar)

	var mlbl := Label.new()
	mlbl.text = "DELIVERY SPEED & ACCURACY METER"
	mlbl.add_theme_font_size_override("font_size", 12)
	rv.add_child(mlbl)

	speed_meter = ProgressBar.new()
	speed_meter.max_value = 100.0
	speed_meter.custom_minimum_size = Vector2(360, 20)
	speed_meter.show_percentage = false
	rv.add_child(speed_meter)

	bowl_launch_btn = Button.new()
	bowl_launch_btn.text = "BOWL DELIVERY"
	bowl_launch_btn.custom_minimum_size = Vector2(220, 48)
	UITheme.style_primary_btn(bowl_launch_btn, UITheme.ACCENT_GOLD)
	bowl_launch_btn.pressed.connect(_on_bowl_launch_pressed)
	rv.add_child(bowl_launch_btn)

func _build_post_bar_and_drs() -> void:
	post_bar = HBoxContainer.new()
	post_bar.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	post_bar.offset_bottom = -18
	post_bar.offset_top = -68
	post_bar.offset_left = -210
	post_bar.offset_right = 210
	post_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	post_bar.add_theme_constant_override("separation", 10)
	post_bar.visible = false
	add_child(post_bar)

	replay_btn = Button.new()
	replay_btn.text = "Slow-Mo Replay"
	replay_btn.custom_minimum_size = Vector2(130, 46)
	replay_btn.pressed.connect(func() -> void:
		post_bar.visible = false
		world.start_slomo_replay()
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
	next_ball_btn.custom_minimum_size = Vector2(140, 46)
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
	# Pause / Match Actions Modal
	pause_modal = UITheme.make_card()
	pause_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	pause_modal.offset_left = -220
	pause_modal.offset_right = 220
	pause_modal.offset_top = -220
	pause_modal.offset_bottom = 220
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
		["Camera: Broadcast / Batter / Bowler", _cycle_camera],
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

	# Scorecard Modal
	scorecard_modal = UITheme.make_card()
	scorecard_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	scorecard_modal.offset_left = -420
	scorecard_modal.offset_right = 420
	scorecard_modal.offset_top = -260
	scorecard_modal.offset_bottom = 260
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
	bowler_modal.offset_left = -220
	bowler_modal.offset_right = 220
	bowler_modal.offset_top = -210
	bowler_modal.offset_bottom = 210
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
	result_modal.offset_left = -260
	result_modal.offset_right = 260
	result_modal.offset_top = -170
	result_modal.offset_bottom = 170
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

func _process(delta: float) -> void:
	if world == null:
		return
	if banner_timer > 0.0:
		banner_timer -= delta
		if banner_timer <= 0.0:
			banner_lbl.visible = false

	if world.live_phase == Match3DWorld.LivePhase.BALL_IN_FLIGHT:
		timing_bar.value = world.get_timing_indicator_progress() * 100.0
	else:
		timing_bar.value = 0.0

	if world.live_phase == Match3DWorld.LivePhase.AIM_BOWLING:
		meter_phase += delta * 3.4
		speed_meter.value = (sin(meter_phase) * 0.5 + 0.5) * 100.0

func _on_swipe_input(ev: InputEvent) -> void:
	if world == null or not world.is_user_batting():
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			is_swiping = true
			swipe_start = ev.position
		else:
			if is_swiping:
				is_swiping = false
				_dispatch_swipe(ev.position - swipe_start)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			is_swiping = true
			swipe_start = ev.position
		else:
			if is_swiping:
				is_swiping = false
				_dispatch_swipe(ev.position - swipe_start)

func _dispatch_swipe(delta_vec: Vector2) -> void:
	if delta_vec.length() < 18.0:
		return
	# Screen up (-Y) -> straight toward bowler (z = -1); Screen right (+X) -> off-side (+X)
	var dir_xz := Vector2(delta_vec.x, delta_vec.y).normalized()
	world.trigger_user_bat_swing(dir_xz)

func _on_pitch_pad_input(ev: InputEvent) -> void:
	if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventScreenDrag) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		var lp: Vector2 = ev.position
		var sz := pitch_pad.size
		var xn := clampf((lp.x / sz.x) * 2.0 - 1.0, -1.0, 1.0)
		var zn := clampf(lp.y / sz.y, 0.0, 1.0)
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
	foot_btn.text = "FOOT: " + current_foot
	world.set_user_batting_foot(current_foot)

func _toggle_loft() -> void:
	ui_click_sfx.play()
	current_loft = not current_loft
	loft_btn.text = "LOFT" if current_loft else "GROUND"
	world.set_user_batting_loft(current_loft)

func _on_state_updated(m: MatchState) -> void:
	if m == null:
		return
	var inn := m.get_current_innings()
	if inn == null:
		return
	var bat_team := m.get_batting_team()
	var bowl_team := m.get_bowling_team()

	score_lbl.text = "%s %d/%d" % [bat_team.short_code, inn.total_runs, inn.wickets]
	overs_lbl.text = "Ov %s  |  CRR %.2f" % [m.format.format_overs(inn.legal_balls), inn.get_run_rate(m.format.balls_per_over)]
	if inn.target_runs > 0:
		var need := maxi(0, inn.target_runs - inn.total_runs)
		var rem_balls := maxi(0, m.format.max_balls_per_innings - inn.legal_balls)
		target_lbl.text = "Need %d (%d b) | RRR %.2f" % [need, rem_balls, inn.get_required_run_rate(m.format)]
	else:
		var pp := m.format.get_active_powerplay_label(inn.legal_balls + 1)
		target_lbl.text = ("%s (%s)" % [m.format.display_name, pp]) if pp != "" else m.format.display_name

	var sid := inn.get_striker_id()
	var nsid := inn.get_non_striker_id()
	var sb: Dictionary = inn.batting_card.get(sid, {})
	var nsb: Dictionary = inn.batting_card.get(nsid, {})
	batters_lbl.text = "%s* %d(%d)   %s %d(%d)" % [
		str(sb.get("name", "Bat1")), int(sb.get("runs", 0)), int(sb.get("balls", 0)),
		str(nsb.get("name", "Bat2")), int(nsb.get("runs", 0)), int(nsb.get("balls", 0))
	]

	var bwc: Dictionary = inn.bowling_card.get(inn.current_bowler_id, {})
	bowler_lbl.text = "%s %s-%d-%d-%d" % [
		str(bwc.get("name", "Bowl")),
		m.format.format_overs(int(bwc.get("balls", 0))),
		int(bwc.get("maidens", 0)),
		int(bwc.get("runs", 0)),
		int(bwc.get("wickets", 0))
	]
	over_balls_lbl.text = " ".join(inn.current_over_events)
	free_hit_pill.visible = inn.is_free_hit

	var user_bat := world.is_user_batting()
	var user_bowl := world.is_user_bowling()
	bat_controls_root.visible = user_bat and (world.live_phase != Match3DWorld.LivePhase.POST_DELIVERY)
	bowl_controls_root.visible = user_bowl and (world.live_phase == Match3DWorld.LivePhase.AIM_BOWLING)

	if bowl_controls_root.visible:
		_refresh_delivery_buttons(bowl_team.get_player(inn.current_bowler_id))

	if m.phase == MatchState.Phase.INNINGS_BREAK and not world.is_practice_mode:
		result_title_lbl.text = "INNINGS BREAK"
		result_desc_lbl.text = "%s scored %d/%d (%s overs)\nTarget: %d" % [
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
		b.custom_minimum_size = Vector2(78, 38)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void:
			ui_click_sfx.play()
			world.set_user_delivery_type(dtype)
		)
		delivery_bar.add_child(b)

func _on_delivery_resolved(summary: Dictionary) -> void:
	var ev: DeliveryEvent = summary["event"]
	if world.commentary_enabled:
		comm_lbl.text = str(summary.get("commentary", ""))
	if ev.dismissal_type != DeliveryEvent.DismissalType.NONE:
		_show_banner("WICKET! " + DeliveryEvent.dismissal_name(ev.dismissal_type).to_upper(), UITheme.ACCENT_RED)
	elif ev.boundary_type == DeliveryEvent.BoundaryType.SIX:
		_show_banner("MAXIMUM SIX!", UITheme.ACCENT_GOLD)
	elif ev.boundary_type == DeliveryEvent.BoundaryType.FOUR:
		_show_banner("CRACKING FOUR!", UITheme.ACCENT_EMERALD)
	elif ev.extra_type == DeliveryEvent.ExtraType.NO_BALL:
		_show_banner("NO BALL — FREE HIT!", UITheme.ACCENT_SKY)

	replay_btn.visible = bool(summary.get("can_replay", false))
	drs_btn.visible = bool(summary.get("can_drs", false))
	post_bar.visible = true

func _show_banner(txt: String, col: Color) -> void:
	banner_lbl.text = txt
	banner_lbl.add_theme_color_override("font_color", col)
	banner_lbl.visible = true
	banner_timer = 2.1

func _on_replay_finished() -> void:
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

func _cycle_camera() -> void:
	if world.cam_rig == null:
		return
	var next_m := (world.cam_rig.mode + 1) % 3
	var names := ["BROADCAST", "BATSMAN", "BOWLER"]
	world.set_camera_preference(names[next_m])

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
		lines.append("  [color=#38bdf8]Bowling:[/color]")
		for pid in inn.bowling_squad_ids:
			var bw: Dictionary = inn.bowling_card.get(pid, {})
			if int(bw.get("balls", 0)) > 0 or int(bw.get("wides", 0)) > 0 or int(bw.get("no_balls", 0)) > 0:
				lines.append("  %-18s %s-%d-%d-%d" % [
					str(bw["name"]), world.match_state.format.format_overs(int(bw["balls"])),
					int(bw["maidens"]), int(bw["runs"]), int(bw["wickets"])
				])
		lines.append("")
	scorecard_text.text = "\n".join(lines)
	scorecard_modal.visible = true
