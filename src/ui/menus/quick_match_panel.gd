class_name QuickMatchPanel
extends Control

signal start_match_requested(config: Dictionary)
signal sim_match_requested(config: Dictionary)

var db: WorldDatabase
var settings: Dictionary
var cat_opt: OptionButton
var team_a_opt: OptionButton
var team_b_opt: OptionButton
var fmt_opt: OptionButton
var custom_overs_spin: SpinBox
var stadium_opt: OptionButton
var pitch_opt: OptionButton
var time_opt: OptionButton
var weather_opt: OptionButton
var diff_opt: OptionButton
var toss_opt: OptionButton
var filtered_teams: Array[TeamData] = []
var stadium_ids: Array[String] = []
var preview_lbl: Label

func setup(p_db: WorldDatabase, p_settings: Dictionary) -> void:
	db = p_db
	settings = p_settings
	_build_ui()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)
	scroll.add_child(root)

	var hdr := Label.new()
	hdr.text = "QUICK MATCH SETUP"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	root.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)

	cat_opt = OptionButton.new()
	cat_opt.add_item("International Men (24 Nations)")
	cat_opt.add_item("International Women (24 Nations)")
	cat_opt.add_item("Global Franchise Leagues (24 Teams)")
	cat_opt.item_selected.connect(func(_idx: int) -> void: _populate_teams())
	_add_field(grid, "Pool / Category", cat_opt)

	fmt_opt = OptionButton.new()
	for label in ["5-Over Blitz", "T10", "T20", "ODI (50 Overs)", "Test Match", "100-Ball", "Custom Overs"]:
		fmt_opt.add_item(label)
	fmt_opt.selected = 0
	fmt_opt.item_selected.connect(func(idx: int) -> void:
		custom_overs_spin.editable = (idx == 6)
		_update_preview()
	)
	_add_field(grid, "Match Format", fmt_opt)

	team_a_opt = OptionButton.new()
	team_a_opt.item_selected.connect(func(_i: int) -> void: _update_preview())
	_add_field(grid, "Your Team", team_a_opt)

	team_b_opt = OptionButton.new()
	team_b_opt.item_selected.connect(func(_i: int) -> void: _update_preview())
	_add_field(grid, "Opponent Team", team_b_opt)

	custom_overs_spin = SpinBox.new()
	custom_overs_spin.min_value = 1
	custom_overs_spin.max_value = 50
	custom_overs_spin.value = 8
	custom_overs_spin.editable = false
	_add_field(grid, "Custom Overs", custom_overs_spin)

	stadium_opt = OptionButton.new()
	stadium_ids.clear()
	for sid in db.stadiums:
		var st: Dictionary = db.stadiums[sid]
		stadium_ids.append(sid)
		stadium_opt.add_item("%s (%s)" % [st["name"], st["city"]])
	_add_field(grid, "Stadium Venue", stadium_opt)

	pitch_opt = OptionButton.new()
	for p in ["BALANCED", "FLAT", "GREEN", "DUSTY", "HARD", "DAMP"]:
		pitch_opt.add_item(p)
	_add_field(grid, "Pitch Condition", pitch_opt)

	time_opt = OptionButton.new()
	for t in ["DAY", "EVENING", "NIGHT"]:
		time_opt.add_item(t)
	_add_field(grid, "Time of Day", time_opt)

	weather_opt = OptionButton.new()
	for w in ["CLEAR", "OVERCAST", "HUMID", "WINDY", "LIGHT_RAIN"]:
		weather_opt.add_item(w)
	_add_field(grid, "Weather", weather_opt)

	diff_opt = OptionButton.new()
	for d in ["Beginner", "Amateur", "Professional", "Expert", "Legendary"]:
		diff_opt.add_item(d)
	diff_opt.selected = int(settings.get("difficulty", 2))
	_add_field(grid, "AI Difficulty", diff_opt)

	toss_opt = OptionButton.new()
	toss_opt.add_item("Bat First")
	toss_opt.add_item("Bowl First")
	toss_opt.add_item("Random Toss")
	_add_field(grid, "Toss Preference", toss_opt)

	var pcard := UITheme.make_card()
	root.add_child(pcard)
	preview_lbl = Label.new()
	preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	pcard.add_child(preview_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	root.add_child(actions)

	var play_btn := Button.new()
	play_btn.text = "PLAY 3D MATCH NOW ▶"
	play_btn.custom_minimum_size = Vector2(240, 52)
	UITheme.style_primary_btn(play_btn, UITheme.ACCENT_EMERALD)
	play_btn.pressed.connect(func() -> void: start_match_requested.emit(_collect_config()))
	actions.add_child(play_btn)

	var sim_btn := Button.new()
	sim_btn.text = "Fast Simulate Match"
	sim_btn.custom_minimum_size = Vector2(200, 52)
	UITheme.style_primary_btn(sim_btn, UITheme.ACCENT_SKY)
	sim_btn.pressed.connect(func() -> void: sim_match_requested.emit(_collect_config()))
	actions.add_child(sim_btn)

	_populate_teams()

func _add_field(grid: GridContainer, label_txt: String, ctrl: Control) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := Label.new()
	l.text = label_txt
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	box.add_child(l)
	ctrl.custom_minimum_size.y = 40
	box.add_child(ctrl)
	grid.add_child(box)

func _populate_teams() -> void:
	var cat := TeamData.TeamCategory.INTERNATIONAL_MEN
	if cat_opt.selected == 1: cat = TeamData.TeamCategory.INTERNATIONAL_WOMEN
	elif cat_opt.selected == 2: cat = TeamData.TeamCategory.FRANCHISE
	filtered_teams = db.get_teams_by_category(cat)
	team_a_opt.clear()
	team_b_opt.clear()
	for t in filtered_teams:
		var lbl := "%s [%s] (OVR %d)" % [t.name, t.short_code, t.get_team_rating()]
		team_a_opt.add_item(lbl)
		team_b_opt.add_item(lbl)
	if filtered_teams.size() >= 2:
		team_a_opt.selected = 0
		team_b_opt.selected = 1
	_update_preview()

func _update_preview() -> void:
	if filtered_teams.size() < 2 or preview_lbl == null:
		return
	var ta := filtered_teams[team_a_opt.selected]
	var tb := filtered_teams[team_b_opt.selected]
	preview_lbl.text = "MATCHUP: %s (BAT %d / BOWL %d)  vs  %s (BAT %d / BOWL %d)" % [
		ta.name, ta.get_batting_rating(), ta.get_bowling_rating(),
		tb.name, tb.get_batting_rating(), tb.get_bowling_rating()
	]

func _collect_config() -> Dictionary:
	var ta := filtered_teams[team_a_opt.selected]
	var tb := filtered_teams[team_b_opt.selected]
	if tb.id == ta.id and filtered_teams.size() >= 2:
		tb = filtered_teams[(team_a_opt.selected + 1) % filtered_teams.size()]
	var fmt_map := [
		MatchFormat.FormatType.FIVE_OVER,
		MatchFormat.FormatType.T10,
		MatchFormat.FormatType.T20,
		MatchFormat.FormatType.ODI,
		MatchFormat.FormatType.TEST,
		MatchFormat.FormatType.HUNDRED,
		MatchFormat.FormatType.CUSTOM
	]
	return {
		"team_a_id": ta.id,
		"team_b_id": tb.id,
		"format_type": fmt_map[fmt_opt.selected],
		"custom_overs": int(custom_overs_spin.value),
		"stadium_id": stadium_ids[stadium_opt.selected],
		"pitch_type": pitch_opt.get_item_text(pitch_opt.selected),
		"time_of_day": time_opt.get_item_text(time_opt.selected),
		"weather": weather_opt.get_item_text(weather_opt.selected),
		"difficulty": diff_opt.selected,
		"toss_mode": toss_opt.selected
	}
