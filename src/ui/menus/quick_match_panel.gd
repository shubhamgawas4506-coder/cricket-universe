class_name QuickMatchPanel
extends Control

signal start_match_requested(config: Dictionary)
signal sim_match_requested(config: Dictionary)

var db: WorldDatabase
var settings: Dictionary
var cat_opt: OptionButton
var cat_btns: Array[Button] = []
var team_a_opt: OptionButton
var team_b_opt: OptionButton
var fmt_btns: Array[Button] = []
var custom_overs_spin: SpinBox
var stadium_opt: OptionButton
var pitch_opt: OptionButton
var time_opt: OptionButton
var weather_opt: OptionButton
var diff_opt: OptionButton
var toss_opt: OptionButton
var filtered_teams: Array[TeamData] = []
var stadium_ids: Array[String] = []
var selected_format_idx: int = 2 # Default T20

# Visual Card Refs
var team_a_flag: ColorRect
var team_a_stripe: ColorRect
var team_a_name_lbl: Label
var team_a_stats_lbl: Label
var team_b_flag: ColorRect
var team_b_stripe: ColorRect
var team_b_name_lbl: Label
var team_b_stats_lbl: Label
var stadium_card_lbl: Label
var preview_lbl: Label

# Modals: Toss Presentation + Quick Playing XI
var toss_modal: PanelContainer
var toss_status_lbl: Label
var toss_result_winner: String = ""
var xi_modal: PanelContainer
var xi_title_lbl: Label
var xi_list_box: VBoxContainer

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
	root.add_theme_constant_override("separation", 7)
	scroll.add_child(root)

	# Header + Pool Switcher Pills
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	root.add_child(hdr_row)
	var hdr := Label.new()
	hdr.text = "MATCH DAY SETUP"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	hdr_row.add_child(hdr)

	cat_opt = OptionButton.new()
	cat_opt.visible = false
	for c_lbl in ["International Men", "International Women", "Franchise Leagues"]:
		cat_opt.add_item(c_lbl)
	add_child(cat_opt)

	var cat_titles := ["Int'l Men", "Int'l Women", "Franchise Leagues"]
	cat_btns.clear()
	for ci in range(3):
		var cb := Button.new()
		cb.text = cat_titles[ci]
		cb.custom_minimum_size = Vector2(142, 32)
		var c_idx := ci
		cb.pressed.connect(func() -> void: _select_category(c_idx))
		hdr_row.add_child(cb)
		cat_btns.append(cb)

	# Format Selection Strip
	var fmt_row := HBoxContainer.new()
	fmt_row.add_theme_constant_override("separation", 6)
	root.add_child(fmt_row)
	var fmt_names := ["5-Over", "T10", "T20", "ODI 50", "Test", "100-Ball", "Custom"]
	fmt_btns.clear()
	for fi in range(fmt_names.size()):
		var fb := Button.new()
		fb.text = fmt_names[fi]
		fb.custom_minimum_size = Vector2(92, 34)
		var f_idx := fi
		fb.pressed.connect(func() -> void: _select_format(f_idx))
		fmt_row.add_child(fb)
		fmt_btns.append(fb)

	custom_overs_spin = SpinBox.new()
	custom_overs_spin.min_value = 1; custom_overs_spin.max_value = 50; custom_overs_spin.value = 8
	custom_overs_spin.editable = false
	custom_overs_spin.custom_minimum_size = Vector2(84, 34)
	fmt_row.add_child(custom_overs_spin)

	# Head-to-Head Visual Team Cards
	var vs_row := HBoxContainer.new()
	vs_row.add_theme_constant_override("separation", 10)
	root.add_child(vs_row)

	var card_a := UITheme.make_card(Color("#0c182c"), UITheme.ACCENT_SKY)
	card_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vs_row.add_child(card_a)
	var box_a := VBoxContainer.new()
	box_a.add_theme_constant_override("separation", 4)
	card_a.add_child(box_a)
	var head_a := HBoxContainer.new()
	box_a.add_child(head_a)
	team_a_flag = ColorRect.new()
	team_a_flag.custom_minimum_size = Vector2(40, 26)
	team_a_stripe = ColorRect.new()
	team_a_stripe.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	team_a_stripe.custom_minimum_size = Vector2(0, 8)
	team_a_flag.add_child(team_a_stripe)
	head_a.add_child(team_a_flag)
	team_a_name_lbl = Label.new()
	team_a_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_a_name_lbl.add_theme_font_size_override("font_size", 16)
	head_a.add_child(team_a_name_lbl)
	team_a_opt = OptionButton.new()
	team_a_opt.item_selected.connect(func(_i: int) -> void: _update_preview())
	box_a.add_child(team_a_opt)
	team_a_stats_lbl = Label.new()
	team_a_stats_lbl.add_theme_font_size_override("font_size", 12)
	team_a_stats_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	box_a.add_child(team_a_stats_lbl)
	var xi_a_btn := Button.new()
	xi_a_btn.text = "Inspect Playing XI / Order"
	xi_a_btn.custom_minimum_size = Vector2(0, 28)
	xi_a_btn.add_theme_font_size_override("font_size", 12)
	xi_a_btn.pressed.connect(func() -> void: _open_xi_modal(filtered_teams[team_a_opt.selected]))
	box_a.add_child(xi_a_btn)

	var vs_badge := Label.new()
	vs_badge.text = "VS"
	vs_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_badge.add_theme_font_size_override("font_size", 20)
	vs_badge.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	vs_row.add_child(vs_badge)

	var card_b := UITheme.make_card(Color("#0c182c"), UITheme.ACCENT_GOLD)
	card_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vs_row.add_child(card_b)
	var box_b := VBoxContainer.new()
	box_b.add_theme_constant_override("separation", 4)
	card_b.add_child(box_b)
	var head_b := HBoxContainer.new()
	box_b.add_child(head_b)
	team_b_flag = ColorRect.new()
	team_b_flag.custom_minimum_size = Vector2(40, 26)
	team_b_stripe = ColorRect.new()
	team_b_stripe.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	team_b_stripe.custom_minimum_size = Vector2(0, 8)
	team_b_flag.add_child(team_b_stripe)
	head_b.add_child(team_b_flag)
	team_b_name_lbl = Label.new()
	team_b_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_b_name_lbl.add_theme_font_size_override("font_size", 16)
	head_b.add_child(team_b_name_lbl)
	team_b_opt = OptionButton.new()
	team_b_opt.item_selected.connect(func(_i: int) -> void: _update_preview())
	box_b.add_child(team_b_opt)
	team_b_stats_lbl = Label.new()
	team_b_stats_lbl.add_theme_font_size_override("font_size", 12)
	team_b_stats_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	box_b.add_child(team_b_stats_lbl)
	var xi_b_btn := Button.new()
	xi_b_btn.text = "Inspect Opponent XI"
	xi_b_btn.custom_minimum_size = Vector2(0, 28)
	xi_b_btn.add_theme_font_size_override("font_size", 12)
	xi_b_btn.pressed.connect(func() -> void: _open_xi_modal(filtered_teams[team_b_opt.selected]))
	box_b.add_child(xi_b_btn)

	# Stadium & Match Conditions Cards
	var cond_row := HBoxContainer.new()
	cond_row.add_theme_constant_override("separation", 10)
	root.add_child(cond_row)

	var st_card := UITheme.make_card()
	st_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cond_row.add_child(st_card)
	var st_box := VBoxContainer.new()
	st_box.add_theme_constant_override("separation", 4)
	st_card.add_child(st_box)
	stadium_opt = OptionButton.new()
	stadium_ids.clear()
	for sid in db.stadiums:
		var st: Dictionary = db.stadiums[sid]
		stadium_ids.append(sid)
		stadium_opt.add_item("%s (%s)" % [st["name"], st["city"]])
	stadium_opt.item_selected.connect(func(_i: int) -> void: _update_preview())
	_add_field(st_box, "Stadium Venue", stadium_opt)
	stadium_card_lbl = Label.new()
	stadium_card_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	stadium_card_lbl.add_theme_font_size_override("font_size", 12)
	stadium_card_lbl.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	st_box.add_child(stadium_card_lbl)

	var env_card := UITheme.make_card()
	env_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cond_row.add_child(env_card)
	var env_grid := GridContainer.new()
	env_grid.columns = 3
	env_grid.add_theme_constant_override("h_separation", 8)
	env_grid.add_theme_constant_override("v_separation", 4)
	env_card.add_child(env_grid)

	pitch_opt = OptionButton.new()
	for p in ["BALANCED", "FLAT", "GREEN", "DUSTY", "HARD", "DAMP"]:
		pitch_opt.add_item(p)
	_add_field(env_grid, "Pitch Condition", pitch_opt)

	time_opt = OptionButton.new()
	for t in ["DAY", "EVENING", "NIGHT"]:
		time_opt.add_item(t)
	_add_field(env_grid, "Time of Day", time_opt)

	weather_opt = OptionButton.new()
	for w in ["CLEAR", "OVERCAST", "HUMID", "WINDY", "LIGHT_RAIN"]:
		weather_opt.add_item(w)
	_add_field(env_grid, "Weather", weather_opt)

	diff_opt = OptionButton.new()
	for d in ["Beginner", "Amateur", "Professional", "Expert", "Legendary"]:
		diff_opt.add_item(d)
	diff_opt.selected = int(settings.get("difficulty", 2))
	_add_field(env_grid, "AI Difficulty", diff_opt)

	toss_opt = OptionButton.new()
	toss_opt.add_item("Bat First (Instant)")
	toss_opt.add_item("Bowl First (Instant)")
	toss_opt.add_item("Coin Toss Coin-Flip")
	_add_field(env_grid, "Toss Mode", toss_opt)

	preview_lbl = Label.new()
	preview_lbl.add_theme_font_size_override("font_size", 13)
	preview_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	root.add_child(preview_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	root.add_child(actions)

	var play_btn := Button.new()
	play_btn.text = "PLAY 3D MATCH ▶"
	play_btn.custom_minimum_size = Vector2(230, 50)
	UITheme.style_primary_btn(play_btn, UITheme.ACCENT_EMERALD)
	play_btn.pressed.connect(func() -> void:
		if toss_opt.selected == 2:
			_open_toss_modal()
		else:
			start_match_requested.emit(_collect_config())
	)
	actions.add_child(play_btn)

	var sim_btn := Button.new()
	sim_btn.text = "Fast Simulate Match"
	sim_btn.custom_minimum_size = Vector2(200, 50)
	UITheme.style_primary_btn(sim_btn, UITheme.ACCENT_SKY)
	sim_btn.pressed.connect(func() -> void: sim_match_requested.emit(_collect_config()))
	actions.add_child(sim_btn)

	_build_modals()
	_select_category(0)
	_select_format(2)

func _build_modals() -> void:
	toss_modal = UITheme.make_card(Color("#08101e"), UITheme.ACCENT_GOLD)
	toss_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	toss_modal.offset_left = -240; toss_modal.offset_right = 240
	toss_modal.offset_top = -150; toss_modal.offset_bottom = 150
	toss_modal.visible = false
	add_child(toss_modal)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 12)
	toss_modal.add_child(tv)
	var th := Label.new()
	th.text = "CENTER WICKET COIN TOSS"
	th.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	th.add_theme_font_size_override("font_size", 20)
	th.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	tv.add_child(th)
	toss_status_lbl = Label.new()
	toss_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toss_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	tv.add_child(toss_status_lbl)
	var trow := HBoxContainer.new()
	trow.alignment = BoxContainer.ALIGNMENT_CENTER
	trow.add_theme_constant_override("separation", 12)
	tv.add_child(trow)
	for choice in [["Call HEADS & Bat", 0], ["Call TAILS & Bowl", 1]]:
		var b := Button.new()
		b.text = choice[0]
		b.custom_minimum_size = Vector2(180, 44)
		UITheme.style_primary_btn(b, UITheme.ACCENT_EMERALD if choice[1] == 0 else UITheme.ACCENT_SKY)
		var tm: int = int(choice[1])
		b.pressed.connect(func() -> void:
			toss_modal.visible = false
			var cfg := _collect_config()
			cfg["toss_mode"] = tm
			start_match_requested.emit(cfg)
		)
		trow.add_child(b)

	xi_modal = UITheme.make_card(Color("#08101e"), UITheme.ACCENT_SKY)
	xi_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	xi_modal.offset_left = -280; xi_modal.offset_right = 280
	xi_modal.offset_top = -220; xi_modal.offset_bottom = 220
	xi_modal.visible = false
	add_child(xi_modal)
	var xv := VBoxContainer.new()
	xv.add_theme_constant_override("separation", 6)
	xi_modal.add_child(xv)
	xi_title_lbl = Label.new()
	xi_title_lbl.add_theme_font_size_override("font_size", 18)
	xi_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	xv.add_child(xi_title_lbl)
	var xscroll := ScrollContainer.new()
	xscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	xv.add_child(xscroll)
	xi_list_box = VBoxContainer.new()
	xi_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xscroll.add_child(xi_list_box)
	var xclose := Button.new()
	xclose.text = "Close Playing XI"
	xclose.custom_minimum_size = Vector2(160, 38)
	xclose.pressed.connect(func() -> void: xi_modal.visible = false)
	xv.add_child(xclose)

func _open_toss_modal() -> void:
	if filtered_teams.size() < 2:
		return
	var ta := filtered_teams[team_a_opt.selected]
	var tb := filtered_teams[team_b_opt.selected]
	toss_status_lbl.text = "%s vs %s at %s\nSelect your toss call & opening strategy:" % [
		ta.name, tb.name, stadium_opt.get_item_text(stadium_opt.selected)
	]
	toss_modal.visible = true

func _open_xi_modal(team: TeamData) -> void:
	if team == null:
		return
	xi_title_lbl.text = "%s — Playing XI & Roles" % team.name
	for ch in xi_list_box.get_children():
		ch.queue_free()
	var xi := team.get_playing_xi()
	for i in range(xi.size()):
		var p: PlayerData = xi[i]
		var tags := ""
		if p.id == team.captain_id: tags += " [C]"
		if p.id == team.wicketkeeper_id: tags += " [WK]"
		var lbl := Label.new()
		lbl.text = "%2d. %-20s%s  | BAT %d  BOWL %d  (%s)" % [
			i + 1, p.full_name, tags, p.get_batting_ovr(), p.get_bowling_ovr(), p.role_name()
		]
		lbl.add_theme_font_size_override("font_size", 13)
		xi_list_box.add_child(lbl)
	xi_modal.visible = true

func _select_category(ci: int) -> void:
	cat_opt.selected = ci
	for i in range(cat_btns.size()):
		if i == ci: UITheme.style_primary_btn(cat_btns[i], UITheme.ACCENT_SKY)
		else:
			cat_btns[i].remove_theme_stylebox_override("normal")
			cat_btns[i].remove_theme_stylebox_override("hover")
	_populate_teams()

func _select_format(fi: int) -> void:
	selected_format_idx = fi
	custom_overs_spin.editable = (fi == 6)
	for i in range(fmt_btns.size()):
		if i == fi: UITheme.style_primary_btn(fmt_btns[i], UITheme.ACCENT_EMERALD)
		else:
			fmt_btns[i].remove_theme_stylebox_override("normal")
			fmt_btns[i].remove_theme_stylebox_override("hover")
	_update_preview()

func _add_field(parent: Control, label_txt: String, ctrl: Control) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := Label.new()
	l.text = label_txt
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	box.add_child(l)
	ctrl.custom_minimum_size.y = 36
	box.add_child(ctrl)
	parent.add_child(box)

func _populate_teams() -> void:
	var cat := TeamData.TeamCategory.INTERNATIONAL_MEN
	if cat_opt.selected == 1: cat = TeamData.TeamCategory.INTERNATIONAL_WOMEN
	elif cat_opt.selected == 2: cat = TeamData.TeamCategory.FRANCHISE
	filtered_teams = db.get_teams_by_category(cat)
	team_a_opt.clear()
	team_b_opt.clear()
	var def_a := 0
	var def_b := 1
	for i in range(filtered_teams.size()):
		var t: TeamData = filtered_teams[i]
		var lbl := "%s [%s] (OVR %d)" % [t.name, t.short_code, t.get_team_rating()]
		team_a_opt.add_item(lbl)
		team_b_opt.add_item(lbl)
		if t.id == "int_ind_m" or t.id == "int_ind_w" or t.id == "fr_mum": def_a = i
		elif t.id == "int_aus_m" or t.id == "int_aus_w" or t.id == "fr_che": def_b = i
	if filtered_teams.size() >= 2:
		team_a_opt.selected = def_a
		team_b_opt.selected = def_b if def_b != def_a else ((def_a + 1) % filtered_teams.size())
	_update_preview()

func _update_preview() -> void:
	if filtered_teams.size() < 2 or team_a_name_lbl == null:
		return
	var ta := filtered_teams[team_a_opt.selected]
	var tb := filtered_teams[team_b_opt.selected]
	team_a_flag.color = ta.primary_color
	team_a_stripe.color = ta.secondary_color
	team_a_name_lbl.text = "%s (%s)" % [ta.name, ta.short_code]
	team_a_stats_lbl.text = "OVR %d  •  BAT %d  •  BOWL %d" % [ta.get_team_rating(), ta.get_batting_rating(), ta.get_bowling_rating()]

	team_b_flag.color = tb.primary_color
	team_b_stripe.color = tb.secondary_color
	team_b_name_lbl.text = "%s (%s)" % [tb.name, tb.short_code]
	team_b_stats_lbl.text = "OVR %d  •  BAT %d  •  BOWL %d" % [tb.get_team_rating(), tb.get_batting_rating(), tb.get_bowling_rating()]

	if stadium_ids.size() > 0:
		var st: Dictionary = db.stadiums[stadium_ids[stadium_opt.selected]]
		stadium_card_lbl.text = "Venue: %s (%s) • Boundary: %.0fx%.0fm" % [
			str(st.get("name", "")), str(st.get("country", "")),
			float(st.get("boundary_x", 68.0)), float(st.get("boundary_z", 70.0))
		]
	if preview_lbl != null:
		preview_lbl.text = "Ready: %s vs %s — Playing XI loaded from local offline database." % [ta.name, tb.name]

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
		"format_type": fmt_map[selected_format_idx],
		"custom_overs": int(custom_overs_spin.value),
		"stadium_id": stadium_ids[stadium_opt.selected],
		"pitch_type": pitch_opt.get_item_text(pitch_opt.selected),
		"time_of_day": time_opt.get_item_text(time_opt.selected),
		"weather": weather_opt.get_item_text(weather_opt.selected),
		"difficulty": diff_opt.selected,
		"toss_mode": toss_opt.selected
	}
