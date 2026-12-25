class_name ShowcaseDirector
extends Node

signal showcase_finished()

var db: WorldDatabase
var settings: Dictionary
var world: Match3DWorld
var overlay: Control
var chap_title_lbl: Label
var chap_desc_lbl: Label
var chap_meta_lbl: Label
var chapter_idx: int = 0
var chapter_timer: float = 0.0
var sub_step: int = 0

const CHAPTERS := [
	{
		"title": "1 / 8 • FLOODLIGHT STADIUM FLYOVER",
		"desc": "Real-time procedural open-bowl stadium, stepped tiers, 3,000 animated spectators, cross-cut mowing turf & 4 floodlight towers.",
		"dur": 5.5
	},
	{
		"title": "2 / 8 • SCULPTED 3D PLAYER & EQUIPMENT",
		"desc": "Lofted anatomical player rigs, English-willow bat profile, contoured batting pads, multi-bar titanium helmet grill & team jersey weave.",
		"dur": 4.8
	},
	{
		"title": "3 / 8 • FRONT-FACING BATTER CAMERA",
		"desc": "Preferred default Cricket 24-inspired front perspective keeping bowler release, bounce trajectory, footwork & bat swing clear.",
		"dur": 5.5
	},
	{
		"title": "4 / 8 • MULTI-ANGLE BROADCAST CAMERAS",
		"desc": "Smooth interpolated switching across Behind Batter, Left-Side, Right-Side, Bowler & TV Broadcast cameras.",
		"dur": 6.0
	},
	{
		"title": "5 / 8 • LIVE PHYSICS DELIVERY & LOFTED DRIVE",
		"desc": "Real 120 Hz fixed-timestep ball aerodynamics, pitch friction bounce, bat OBB collision & outfield chase.",
		"dur": 5.5
	},
	{
		"title": "6 / 8 • SLOW-MOTION REPLAY & BALL TRACKING",
		"desc": "Multi-angle slow-motion playback scrubbing exact captured 3D delivery physics trajectory.",
		"dur": 5.0
	},
	{
		"title": "7 / 8 • WEATHER, TIME-OF-DAY & GRAPHICS PRESETS",
		"desc": "Dynamic switching across Clear Day, Golden Sunset Evening, Night Floodlights & Light Rain.",
		"dur": 5.5
	},
	{
		"title": "8 / 8 • COMPLETE OFFLINE CRICKET UNIVERSE",
		"desc": "72 Teams • Career Mode • Tournaments • Franchise Auctions • Team Manager • 100% Standalone Android APK.",
		"dur": 5.5
	}
]

func start(p_db: WorldDatabase, p_settings: Dictionary) -> void:
	db = p_db
	settings = p_settings
	var m := MatchState.new()
	m.match_id = "showcase"
	m.format = MatchFormat.create_preset(MatchFormat.FormatType.T20)
	m.team_a = db.teams["int_ind_m"]
	m.team_b = db.teams["int_aus_m"]
	m.stadium_id = "mumbai_marine"
	m.time_of_day = "NIGHT"
	m.weather = "CLEAR"
	CricketRulesEngine.start_match(m, "int_ind_m", true)

	world = Match3DWorld.new()
	add_child(world)
	var st_data: Dictionary = db.stadiums.get("mumbai_marine", {})
	world.start_match_view(m, st_data, "int_ind_m", int(settings.get("graphics_preset", 2)), true, "BATTING", true)
	world.live_phase = Match3DWorld.LivePhase.IDLE

	_build_overlay()
	_enter_chapter(0)

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(overlay)

	var top_card := UITheme.make_card(Color(0.03, 0.06, 0.13, 0.88), UITheme.ACCENT_GOLD)
	top_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_card.offset_left = 18; top_card.offset_right = -18
	top_card.offset_top = 12; top_card.offset_bottom = 112
	overlay.add_child(top_card)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	top_card.add_child(tv)

	var r1 := HBoxContainer.new()
	tv.add_child(r1)
	chap_title_lbl = Label.new()
	chap_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chap_title_lbl.add_theme_font_size_override("font_size", 20)
	chap_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	r1.add_child(chap_title_lbl)

	chap_meta_lbl = Label.new()
	chap_meta_lbl.add_theme_font_size_override("font_size", 13)
	chap_meta_lbl.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	r1.add_child(chap_meta_lbl)

	chap_desc_lbl = Label.new()
	chap_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	chap_desc_lbl.add_theme_font_size_override("font_size", 14)
	tv.add_child(chap_desc_lbl)

	var bot_bar := HBoxContainer.new()
	bot_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bot_bar.offset_right = -20; bot_bar.offset_bottom = -18
	bot_bar.offset_left = -410; bot_bar.offset_top = -70
	bot_bar.add_theme_constant_override("separation", 8)
	overlay.add_child(bot_bar)

	var prev_btn := Button.new()
	prev_btn.text = "◀ Prev"
	prev_btn.custom_minimum_size = Vector2(96, 46)
	prev_btn.pressed.connect(func() -> void: _enter_chapter(posmod(chapter_idx - 1, CHAPTERS.size())))
	bot_bar.add_child(prev_btn)

	var next_btn := Button.new()
	next_btn.text = "Next ▶"
	next_btn.custom_minimum_size = Vector2(110, 46)
	UITheme.style_primary_btn(next_btn, UITheme.ACCENT_SKY)
	next_btn.pressed.connect(func() -> void: _enter_chapter((chapter_idx + 1) % CHAPTERS.size()))
	bot_bar.add_child(next_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Showcase"
	exit_btn.custom_minimum_size = Vector2(150, 46)
	UITheme.style_primary_btn(exit_btn, UITheme.ACCENT_RED)
	exit_btn.pressed.connect(func() -> void: showcase_finished.emit())
	bot_bar.add_child(exit_btn)

func _enter_chapter(idx: int) -> void:
	chapter_idx = idx
	chapter_timer = 0.0
	sub_step = 0
	var ch: Dictionary = CHAPTERS[idx]
	chap_title_lbl.text = "CRICKET UNIVERSE SHOWCASE • " + str(ch["title"])
	chap_desc_lbl.text = str(ch["desc"])

	match idx:
		0:
			world.live_phase = Match3DWorld.LivePhase.IDLE
			world.stadium.configure_match(world.stadium_data, "BALANCED", "NIGHT", MatchFormat.BallColor.WHITE, "CLEAR", 0.15, 3)
			world.cam_rig.snap_to_mode(CricketCameraRig.CamMode.CINEMATIC_FLYOVER)
			chap_meta_lbl.text = "Camera: Flyover • Time: Night Floodlights"
		1:
			world.live_phase = Match3DWorld.LivePhase.IDLE
			world.stadium.configure_match(world.stadium_data, "BALANCED", "DAY", MatchFormat.BallColor.WHITE, "CLEAR", 0.15, 3)
			world.cam_rig.snap_to_mode(CricketCameraRig.CamMode.CINEMATIC_WALKOUT, world.striker_3d.position)
			chap_meta_lbl.text = "Camera: Character Close-Up • Rig: Procedural Anatomical"
		2:
			world.set_camera_preference("BAT_FRONT_FACING")
			world.cam_rig.snap_to_mode(CricketCameraRig.CamMode.BAT_FRONT_FACING)
			world.prepare_next_ball()
			chap_meta_lbl.text = "Camera: Front-Facing Batter (Default)"
		3:
			world.live_phase = Match3DWorld.LivePhase.IDLE
			world.cam_rig.snap_to_mode(CricketCameraRig.CamMode.BAT_BEHIND)
			chap_meta_lbl.text = "Camera: Behind Batter"
		4:
			world.set_camera_preference("BAT_FRONT_FACING")
			world.cam_rig.snap_to_mode(CricketCameraRig.CamMode.BAT_FRONT_FACING)
			world.prepare_next_ball()
			chap_meta_lbl.text = "Live 120 Hz Physics Delivery"
		5:
			if world.replay_frames.size() >= 4:
				world.start_slomo_replay(CricketCameraRig.CamMode.REPLAY_CONTACT)
			else:
				world.cam_rig.snap_to_mode(CricketCameraRig.CamMode.REPLAY_LEFT)
			chap_meta_lbl.text = "Slow-Motion Ball Contact Replay"
		6:
			world.live_phase = Match3DWorld.LivePhase.IDLE
			world.stadium.configure_match(world.stadium_data, "GREEN", "EVENING", MatchFormat.BallColor.WHITE, "LIGHT_RAIN", 0.35, 3)
			world.cam_rig.snap_to_mode(CricketCameraRig.CamMode.CINEMATIC_FLYOVER)
			chap_meta_lbl.text = "Weather: Light Rain • Evening Sunset • Ultra"
		7:
			world.live_phase = Match3DWorld.LivePhase.IDLE
			world.stadium.configure_match(world.stadium_data, "FLAT", "NIGHT", MatchFormat.BallColor.WHITE, "CLEAR", 0.25, 3)
			world.bowler_3d.set_anim(CricketPlayer3D.AnimState.CELEBRATE_WICKET)
			world.stadium.trigger_crowd_cheer(4.0)
			world.cam_rig.snap_to_mode(CricketCameraRig.CamMode.CINEMATIC_CELEBRATION, world.bowler_3d.position)
			chap_meta_lbl.text = "All Modes Offline • Ready for APK Release"

func _process(delta: float) -> void:
	if world == null:
		return
	chapter_timer += delta
	# Live interactive moments inside chapters
	if chapter_idx == 3:
		if sub_step == 0 and chapter_timer >= 1.5:
			sub_step = 1; world.set_camera_mode(CricketCameraRig.CamMode.SIDE_LEFT)
			chap_meta_lbl.text = "Camera: Left-Side"
		elif sub_step == 1 and chapter_timer >= 3.0:
			sub_step = 2; world.set_camera_mode(CricketCameraRig.CamMode.SIDE_RIGHT)
			chap_meta_lbl.text = "Camera: Right-Side"
		elif sub_step == 2 and chapter_timer >= 4.5:
			sub_step = 3; world.set_camera_mode(CricketCameraRig.CamMode.BROADCAST)
			chap_meta_lbl.text = "Camera: TV Broadcast"
	elif chapter_idx == 4:
		# Automatically execute clean lofted cover drive when ball nears hitting zone
		if world.live_phase == Match3DWorld.LivePhase.BALL_IN_FLIGHT and not world.user_swing_triggered and world.sim_ball.pos.z >= 7.6:
			world.set_user_batting_foot("FRONT")
			world.set_user_batting_loft(true)
			world.trigger_user_bat_swing(Vector2(0.75, -0.65))
	elif chapter_idx == 5:
		if sub_step == 0 and chapter_timer >= 2.2:
			sub_step = 1; world.set_replay_angle(CricketCameraRig.CamMode.REPLAY_LEFT)
			chap_meta_lbl.text = "Replay: Side-On Contact"
	elif chapter_idx == 6:
		if sub_step == 0 and chapter_timer >= 2.5:
			sub_step = 1
			world.stadium.configure_match(world.stadium_data, "BALANCED", "DAY", MatchFormat.BallColor.RED, "CLEAR", 0.10, 3)
			chap_meta_lbl.text = "Format: Test Cricket • Crisp Daylight • Red Ball"

	var dur := float(CHAPTERS[chapter_idx]["dur"])
	if chapter_timer >= dur:
		_enter_chapter((chapter_idx + 1) % CHAPTERS.size())
