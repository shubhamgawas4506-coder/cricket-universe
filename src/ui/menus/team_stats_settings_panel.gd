class_name TeamStatsSettingsPanel
extends Control

signal start_practice_requested(kind: String)
signal settings_updated(new_settings: Dictionary)
signal teams_customized_saved()

enum Mode { TEAM_MANAGER, PRACTICE, STATISTICS, CUSTOMIZE, SETTINGS }

var db: WorldDatabase
var settings: Dictionary
var match_history: Array[Dictionary] = []
var panel_mode: int = Mode.TEAM_MANAGER

# Team Manager refs
var all_teams: Array[TeamData] = []
var tm_team_opt: OptionButton
var tm_player_opt: OptionButton
var tm_info_lbl: RichTextLabel
var tm_status_lbl: Label

# Customize refs
var cust_mgr_edit: LineEdit
var cust_team_opt: OptionButton
var cust_code_edit: LineEdit
var cust_pcol: ColorPickerButton
var cust_scol: ColorPickerButton
var cust_status_lbl: Label

# Settings refs
var gfx_opt: OptionButton
var fps_opt: OptionButton
var dyn_res_chk: CheckBox
var shadows_chk: CheckBox
var crowd_slider: HSlider
var vol_slider: HSlider
var comm_chk: CheckBox
var ctrl_opt: OptionButton
var diff_opt: OptionButton
var settings_status_lbl: Label

func setup(p_db: WorldDatabase, p_settings: Dictionary, p_history: Array[Dictionary], p_mode: int) -> void:
	db = p_db
	settings = p_settings
	match_history = p_history
	panel_mode = p_mode
	_build_ui()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	match panel_mode:
		Mode.TEAM_MANAGER: _build_team_manager()
		Mode.PRACTICE: _build_practice()
		Mode.STATISTICS: _build_statistics()
		Mode.CUSTOMIZE: _build_customize()
		Mode.SETTINGS: _build_settings()

func _build_team_manager() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)

	var hdr := Label.new()
	hdr.text = "TEAM MANAGER & ROSTER EDITOR"
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	top.add_child(hdr)

	all_teams = db.get_all_teams()
	tm_team_opt = OptionButton.new()
	for t in all_teams:
		tm_team_opt.add_item("%s (%s)" % [t.name, t.short_code])
	tm_team_opt.item_selected.connect(func(_i: int) -> void: _refresh_team_mgr())
	top.add_child(tm_team_opt)

	tm_player_opt = OptionButton.new()
	tm_player_opt.item_selected.connect(func(_i: int) -> void: _refresh_player_detail())
	top.add_child(tm_player_opt)

	var card := UITheme.make_card()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(card)
	tm_info_lbl = RichTextLabel.new()
	tm_info_lbl.bbcode_enabled = true
	card.add_child(tm_info_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	root.add_child(btns)

	var cap_btn := Button.new()
	cap_btn.text = "Set Captain"
	cap_btn.pressed.connect(_set_captain)
	btns.add_child(cap_btn)

	var wk_btn := Button.new()
	wk_btn.text = "Set Wicketkeeper"
	wk_btn.pressed.connect(_set_keeper)
	btns.add_child(wk_btn)

	var xi_btn := Button.new()
	xi_btn.text = "Toggle Playing XI"
	xi_btn.pressed.connect(_toggle_xi)
	btns.add_child(xi_btn)

	var exp_btn := Button.new()
	exp_btn.text = "Export Roster JSON"
	UITheme.style_primary_btn(exp_btn, UITheme.ACCENT_SKY)
	exp_btn.pressed.connect(_export_team_json)
	btns.add_child(exp_btn)

	var imp_btn := Button.new()
	imp_btn.text = "Import Saved Roster"
	imp_btn.pressed.connect(_import_team_json)
	btns.add_child(imp_btn)

	tm_status_lbl = Label.new()
	tm_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_EMERALD)
	root.add_child(tm_status_lbl)

	_refresh_team_mgr()

func _refresh_team_mgr() -> void:
	var t := all_teams[tm_team_opt.selected]
	tm_player_opt.clear()
	for p in t.squad:
		var tag := "[XI] " if t.playing_xi_ids.has(p.id) else "[Bench] "
		if p.id == t.captain_id: tag += "(C) "
		if p.id == t.wicketkeeper_id: tag += "(WK) "
		tm_player_opt.add_item("%s%s (OVR %d)" % [tag, p.full_name, p.get_overall_rating()])
	_refresh_player_detail()

func _refresh_player_detail() -> void:
	var t := all_teams[tm_team_opt.selected]
	var p := t.squad[clampi(tm_player_opt.selected, 0, t.squad.size() - 1)]
	tm_info_lbl.text = "[b][color=#f59e0b]%s[/color][/b] — %s (%s | Age %d | #%d)\n" % [t.name, p.full_name, p.nationality, p.age, p.jersey_number]
	tm_info_lbl.text += "Team Rating: %d (BAT %d / BOWL %d) | Home: %s\n\n" % [t.get_team_rating(), t.get_batting_rating(), t.get_bowling_rating(), t.home_stadium_id]
	tm_info_lbl.text += "[b]Player Attributes:[/b]\n"
	tm_info_lbl.text += "BAT: Tech %d | Timing %d | Power %d | Footwork %d | Aggr %d | Comp %d\n" % [p.batting_technique, p.shot_timing, p.power, p.footwork, p.aggression, p.composure]
	tm_info_lbl.text += "BOWL: Speed %d | Acc %d | Swing %d | Spin %d | Var %d\n" % [p.bowling_speed, p.bowling_accuracy, p.swing, p.spin, p.variations]
	tm_info_lbl.text += "FIELD: Fld %d | Catch %d | Throw %d | WK %d | Stamina %d | Form %d\n\n" % [p.fielding, p.catching, p.throwing, p.wicketkeeping, p.stamina, p.form]
	tm_info_lbl.text += "[b]Playing XI Order:[/b]\n"
	var xi := t.get_playing_xi()
	for i in range(xi.size()):
		var xp := xi[i]
		var marks := ""
		if xp.id == t.captain_id: marks += " (C)"
		if xp.id == t.wicketkeeper_id: marks += " (WK)"
		tm_info_lbl.text += "%2d. %-22s%s  [OVR %d]\n" % [i + 1, xp.full_name, marks, xp.get_overall_rating()]

func _set_captain() -> void:
	var t := all_teams[tm_team_opt.selected]
	var p := t.squad[tm_player_opt.selected]
	t.captain_id = p.id
	teams_customized_saved.emit()
	_refresh_team_mgr()

func _set_keeper() -> void:
	var t := all_teams[tm_team_opt.selected]
	var p := t.squad[tm_player_opt.selected]
	t.wicketkeeper_id = p.id
	teams_customized_saved.emit()
	_refresh_team_mgr()

func _toggle_xi() -> void:
	var t := all_teams[tm_team_opt.selected]
	var p := t.squad[tm_player_opt.selected]
	if t.playing_xi_ids.has(p.id) and t.playing_xi_ids.size() > 11:
		t.playing_xi_ids.erase(p.id)
	elif not t.playing_xi_ids.has(p.id):
		if t.playing_xi_ids.size() >= 11:
			t.playing_xi_ids.pop_back()
		t.playing_xi_ids.append(p.id)
	t.ensure_valid_xi()
	teams_customized_saved.emit()
	_refresh_team_mgr()

func _export_team_json() -> void:
	var t := all_teams[tm_team_opt.selected]
	var out := LocalStorageManager.export_bundle_json("roster_%s.json" % t.id, t.to_dict())
	tm_status_lbl.text = "Exported team roster JSON to: %s" % out

func _import_team_json() -> void:
	var t := all_teams[tm_team_opt.selected]
	var path := ProjectSettings.globalize_path("%s/roster_%s.json" % [LocalStorageManager.EXPORT_DIR, t.id])
	var res := LocalStorageManager.import_bundle_json(path)
	if res["ok"]:
		t.from_dict(res["data"])
		teams_customized_saved.emit()
		_refresh_team_mgr()
		tm_status_lbl.text = "Imported roster JSON successfully for %s!" % t.name
	else:
		tm_status_lbl.text = "No exported file found yet at %s (export a roster first)." % path

func _build_practice() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	var hdr := Label.new()
	hdr.text = "3D PRACTICE & SKILL CHALLENGES"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	root.add_child(hdr)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	root.add_child(row)

	var drills := [
		["BATTING NETS", "Face pace, swing & spin with real-time timing feedback and footwork drills.", "BATTING", UITheme.ACCENT_EMERALD],
		["BOWLING TARGETS", "Practice yorkers, bouncers, swing & spin deliveries onto pitch target zones.", "BOWLING", UITheme.ACCENT_SKY],
		["FIELDING & MATCH DRILLS", "Test shot gaps, outfield running, and boundary strikes in live 3D.", "FIELDING", UITheme.ACCENT_GOLD]
	]
	for d in drills:
		var card := UITheme.make_card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		card.add_child(v)
		var t := Label.new()
		t.text = d[0]
		t.add_theme_font_size_override("font_size", 18)
		t.add_theme_color_override("font_color", d[3])
		v.add_child(t)
		var desc := Label.new()
		desc.text = d[1]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		v.add_child(desc)
		var btn := Button.new()
		btn.text = "Enter 3D Ground ▶"
		btn.custom_minimum_size = Vector2(180, 46)
		UITheme.style_primary_btn(btn, d[3])
		var kind: String = d[2]
		btn.pressed.connect(func() -> void: start_practice_requested.emit(kind))
		v.add_child(btn)

func _build_statistics() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var hdr := Label.new()
	hdr.text = "STATISTICS, RANKINGS & MATCH HISTORY"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	root.add_child(hdr)

	var card := UITheme.make_card()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(card)

	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	card.add_child(rt)

	var prof := db.user_profile
	rt.text = "[b][color=#38bdf8]LOCAL PROFILE SUMMARY[/color][/b]\n"
	rt.text += "Manager: %s | Matches Played: %d | Wins: %d\n\n" % [str(prof.get("manager_name", "Skipper")), int(prof.get("matches_played", 0)), int(prof.get("matches_won", 0))]

	rt.text += "[b][color=#f59e0b]TOP INTERNATIONAL MEN'S RANKINGS[/color][/b]\n"
	var men := db.get_teams_by_category(TeamData.TeamCategory.INTERNATIONAL_MEN)
	men.sort_custom(func(a: TeamData, b: TeamData) -> bool: return a.get_team_rating() > b.get_team_rating())
	for i in range(mini(8, men.size())):
		rt.text += "%d. %-20s (OVR %d | BAT %d | BOWL %d)\n" % [i + 1, men[i].name, men[i].get_team_rating(), men[i].get_batting_rating(), men[i].get_bowling_rating()]

	rt.text += "\n[b][color=#10b981]RECENT MATCH HISTORY[/color][/b]\n"
	if match_history.is_empty():
		rt.text += "No completed matches recorded yet."
	else:
		var rev := match_history.duplicate()
		rev.reverse()
		for h in rev.slice(0, 10):
			rt.text += "• [%s] %s vs %s — %s\n" % [str(h.get("format", "")), str(h.get("team_a", "")), str(h.get("team_b", "")), str(h.get("result", ""))]

func _build_customize() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var hdr := Label.new()
	hdr.text = "CUSTOMIZE TEAM KITS & PROFILE"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	root.add_child(hdr)

	var card := UITheme.make_card()
	root.add_child(card)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 10)
	card.add_child(g)

	cust_mgr_edit = LineEdit.new()
	cust_mgr_edit.text = str(db.user_profile.get("manager_name", "Skipper"))
	_add_grid(g, "Manager / Profile Name", cust_mgr_edit)

	all_teams = db.get_all_teams()
	cust_team_opt = OptionButton.new()
	for t in all_teams:
		cust_team_opt.add_item(t.name)
	cust_team_opt.item_selected.connect(func(_i: int) -> void: _load_cust_team())
	_add_grid(g, "Customize Team", cust_team_opt)

	cust_code_edit = LineEdit.new()
	_add_grid(g, "3-Letter Short Code", cust_code_edit)

	cust_pcol = ColorPickerButton.new()
	_add_grid(g, "Jersey Primary Color", cust_pcol)

	cust_scol = ColorPickerButton.new()
	_add_grid(g, "Jersey Secondary Accent", cust_scol)

	var save_btn := Button.new()
	save_btn.text = "Save Customizations Locally"
	save_btn.custom_minimum_size = Vector2(240, 48)
	UITheme.style_primary_btn(save_btn, UITheme.ACCENT_EMERALD)
	save_btn.pressed.connect(_save_customize)
	root.add_child(save_btn)

	cust_status_lbl = Label.new()
	cust_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_EMERALD)
	root.add_child(cust_status_lbl)
	_load_cust_team()

func _load_cust_team() -> void:
	var t := all_teams[cust_team_opt.selected]
	cust_code_edit.text = t.short_code
	cust_pcol.color = t.primary_color
	cust_scol.color = t.secondary_color

func _save_customize() -> void:
	db.user_profile["manager_name"] = cust_mgr_edit.text.strip_edges()
	var t := all_teams[cust_team_opt.selected]
	if cust_code_edit.text.strip_edges() != "":
		t.short_code = cust_code_edit.text.strip_edges().left(4).to_upper()
	t.primary_color = cust_pcol.color
	t.secondary_color = cust_scol.color
	teams_customized_saved.emit()
	cust_status_lbl.text = "Saved profile & %s kit colors locally!" % t.name

# Extended Settings refs
var music_slider: HSlider
var sfx_slider: HSlider
var crowd_vol_slider: HSlider
var comm_vol_slider: HSlider
var cam_preset_opt: OptionButton
var ctrl_preset_opt: OptionButton
var left_hand_chk: CheckBox
var sens_slider: HSlider

func _build_settings() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)
	scroll.add_child(root)

	var hdr := Label.new()
	hdr.text = "GRAPHICS, AUDIO, CAMERA & CONTROLS SETTINGS"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	root.add_child(hdr)

	var card := UITheme.make_card()
	root.add_child(card)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 10)
	card.add_child(g)

	gfx_opt = OptionButton.new()
	for p in ["Low (Battery Saver)", "Medium", "High (Recommended)", "Ultra"]:
		gfx_opt.add_item(p)
	gfx_opt.selected = int(settings.get("graphics_preset", 2))
	_add_grid(g, "Graphics Quality Preset", gfx_opt)

	fps_opt = OptionButton.new()
	fps_opt.add_item("30 FPS (Battery Friendly)")
	fps_opt.add_item("60 FPS (Smooth Gameplay)")
	fps_opt.selected = 1 if int(settings.get("target_fps", 60)) >= 60 else 0
	_add_grid(g, "Target Frame Rate", fps_opt)

	dyn_res_chk = CheckBox.new()
	dyn_res_chk.text = "Enable Dynamic Resolution Scaling"
	dyn_res_chk.button_pressed = bool(settings.get("dynamic_resolution", true))
	_add_grid(g, "Resolution Scaling", dyn_res_chk)

	shadows_chk = CheckBox.new()
	shadows_chk.text = "Real-Time Stadium Shadows"
	shadows_chk.button_pressed = bool(settings.get("shadows_enabled", true))
	_add_grid(g, "Shadows", shadows_chk)

	crowd_slider = HSlider.new()
	crowd_slider.min_value = 0.2; crowd_slider.max_value = 1.0; crowd_slider.step = 0.1
	crowd_slider.value = float(settings.get("crowd_density", 0.85))
	_add_grid(g, "Crowd Density", crowd_slider)

	cam_preset_opt = OptionButton.new()
	var cam_keys := ["BAT_FRONT_FACING", "BAT_BEHIND", "SIDE_LEFT", "SIDE_RIGHT", "BROADCAST", "BOWLER_CAM"]
	var cam_labels := ["Front-Facing Batter (Default)", "Behind Batter", "Left-Side", "Right-Side", "TV Broadcast", "Bowler View"]
	for lbl in cam_labels:
		cam_preset_opt.add_item(lbl)
	cam_preset_opt.selected = maxi(0, cam_keys.find(str(settings.get("camera_preset", "BAT_FRONT_FACING"))))
	_add_grid(g, "Default Batting Camera", cam_preset_opt)

	vol_slider = HSlider.new()
	vol_slider.min_value = 0.0; vol_slider.max_value = 1.0; vol_slider.step = 0.05
	vol_slider.value = float(settings.get("master_volume", 0.85))
	_add_grid(g, "Master Volume", vol_slider)

	music_slider = HSlider.new()
	music_slider.min_value = 0.0; music_slider.max_value = 1.0; music_slider.step = 0.05
	music_slider.value = float(settings.get("music_volume", 0.55))
	_add_grid(g, "Menu Music Volume", music_slider)

	sfx_slider = HSlider.new()
	sfx_slider.min_value = 0.0; sfx_slider.max_value = 1.0; sfx_slider.step = 0.05
	sfx_slider.value = float(settings.get("sfx_volume", 0.90))
	_add_grid(g, "Gameplay SFX Volume", sfx_slider)

	crowd_vol_slider = HSlider.new()
	crowd_vol_slider.min_value = 0.0; crowd_vol_slider.max_value = 1.0; crowd_vol_slider.step = 0.05
	crowd_vol_slider.value = float(settings.get("crowd_volume", 0.72))
	_add_grid(g, "Stadium Crowd Ambience", crowd_vol_slider)

	comm_vol_slider = HSlider.new()
	comm_vol_slider.min_value = 0.0; comm_vol_slider.max_value = 1.0; comm_vol_slider.step = 0.05
	comm_vol_slider.value = float(settings.get("commentary_volume", 0.85))
	_add_grid(g, "Commentary & Calls Volume", comm_vol_slider)

	comm_chk = CheckBox.new()
	comm_chk.text = "Offline Dynamic Broadcast Commentary"
	comm_chk.button_pressed = bool(settings.get("commentary_enabled", true))
	_add_grid(g, "Commentary Text", comm_chk)

	ctrl_opt = OptionButton.new()
	for cm in ["HYBRID (Joystick + Buttons + Swipe)", "SWIPE", "BUTTONS"]:
		ctrl_opt.add_item(cm)
	_add_grid(g, "Touch Input Method", ctrl_opt)

	ctrl_preset_opt = OptionButton.new()
	ctrl_preset_opt.add_item("Advanced (All Shot Buttons + Special)")
	ctrl_preset_opt.add_item("Classic (Streamlined 1-Tap)")
	ctrl_preset_opt.selected = 1 if str(settings.get("control_preset", "ADVANCED")) == "CLASSIC" else 0
	_add_grid(g, "Controls Preset", ctrl_preset_opt)

	left_hand_chk = CheckBox.new()
	left_hand_chk.text = "Left-Handed Controls Layout (Swap Sides)"
	left_hand_chk.button_pressed = bool(settings.get("left_handed_controls", false))
	_add_grid(g, "Handedness", left_hand_chk)

	sens_slider = HSlider.new()
	sens_slider.min_value = 0.6; sens_slider.max_value = 1.8; sens_slider.step = 0.1
	sens_slider.value = float(settings.get("control_sensitivity", 1.0))
	_add_grid(g, "Joystick Sensitivity", sens_slider)

	diff_opt = OptionButton.new()
	for d in ["Beginner", "Amateur", "Professional", "Expert", "Legendary"]:
		diff_opt.add_item(d)
	diff_opt.selected = int(settings.get("difficulty", 2))
	_add_grid(g, "Default AI Difficulty", diff_opt)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	root.add_child(btns)

	var save_btn := Button.new()
	save_btn.text = "Save & Apply Settings"
	save_btn.custom_minimum_size = Vector2(220, 46)
	UITheme.style_primary_btn(save_btn, UITheme.ACCENT_EMERALD)
	save_btn.pressed.connect(_save_settings)
	btns.add_child(save_btn)

	var backup_btn := Button.new()
	backup_btn.text = "Export Full Offline Backup JSON"
	backup_btn.custom_minimum_size = Vector2(240, 46)
	UITheme.style_primary_btn(backup_btn, UITheme.ACCENT_SKY)
	backup_btn.pressed.connect(_export_full_backup)
	btns.add_child(backup_btn)

	var note := Label.new()
	note.text = "Offline Storage Info: All saves, squads, career slots, and match history are stored locally in Android app-specific internal storage (no broad storage permissions required). Uninstalling the app removes local data unless you export a backup."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	root.add_child(note)

	settings_status_lbl = Label.new()
	settings_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_EMERALD)
	root.add_child(settings_status_lbl)

func _add_grid(g: GridContainer, lbl: String, c: Control) -> void:
	var l := Label.new()
	l.text = lbl
	g.add_child(l)
	c.custom_minimum_size = Vector2(260, 38)
	g.add_child(c)

func _save_settings() -> void:
	var cam_keys := ["BAT_FRONT_FACING", "BAT_BEHIND", "SIDE_LEFT", "SIDE_RIGHT", "BROADCAST", "BOWLER_CAM"]
	settings["graphics_preset"] = gfx_opt.selected
	settings["target_fps"] = 60 if fps_opt.selected == 1 else 30
	settings["dynamic_resolution"] = dyn_res_chk.button_pressed
	settings["shadows_enabled"] = shadows_chk.button_pressed
	settings["crowd_density"] = crowd_slider.value
	settings["camera_preset"] = cam_keys[clampi(cam_preset_opt.selected, 0, cam_keys.size() - 1)]
	settings["camera_mode"] = settings["camera_preset"]
	settings["master_volume"] = vol_slider.value
	settings["music_volume"] = music_slider.value
	settings["sfx_volume"] = sfx_slider.value
	settings["crowd_volume"] = crowd_vol_slider.value
	settings["ambience_volume"] = crowd_vol_slider.value
	settings["commentary_volume"] = comm_vol_slider.value
	settings["commentary_enabled"] = comm_chk.button_pressed
	settings["control_mode"] = ["HYBRID", "SWIPE", "BUTTONS"][ctrl_opt.selected]
	settings["control_preset"] = "CLASSIC" if ctrl_preset_opt.selected == 1 else "ADVANCED"
	settings["left_handed_controls"] = left_hand_chk.button_pressed
	settings["control_sensitivity"] = sens_slider.value
	settings["difficulty"] = diff_opt.selected
	LocalStorageManager.save_atomic("settings", settings)
	settings_updated.emit(settings)
	settings_status_lbl.text = "Settings applied and saved locally!"

func _export_full_backup() -> void:
	var bundle := {
		"settings": settings,
		"profile": db.user_profile,
		"match_history": match_history
	}
	var out := LocalStorageManager.export_bundle_json("cricket_universe_backup.json", bundle)
	settings_status_lbl.text = "Backup exported to: %s" % out
