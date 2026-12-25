class_name TournamentPanel
extends Control

signal play_tournament_match(tourn: TournamentEngine, fixture: Dictionary)

var db: WorldDatabase
var active_tournament: TournamentEngine
var comp_opt: OptionButton
var user_team_opt: OptionButton
var status_lbl: Label
var table_box: RichTextLabel
var fixture_box: RichTextLabel
var play_next_btn: Button
var sim_next_btn: Button
var sim_all_btn: Button

func setup(p_db: WorldDatabase, p_existing: TournamentEngine = null) -> void:
	db = p_db
	active_tournament = p_existing
	_build_ui()
	_refresh_view()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)

	var hdr := Label.new()
	hdr.text = "TOURNAMENTS & LEAGUES"
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	top.add_child(hdr)

	comp_opt = OptionButton.new()
	for c in db.competitions:
		comp_opt.add_item(c["name"])
	comp_opt.item_selected.connect(func(_i: int) -> void: _populate_comp_teams())
	top.add_child(comp_opt)

	user_team_opt = OptionButton.new()
	top.add_child(user_team_opt)

	var start_btn := Button.new()
	start_btn.text = "New Season"
	UITheme.style_primary_btn(start_btn, UITheme.ACCENT_SKY)
	start_btn.pressed.connect(_start_new_tournament)
	top.add_child(start_btn)

	status_lbl = Label.new()
	status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_EMERALD)
	root.add_child(status_lbl)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	var left_card := UITheme.make_card()
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left_card)
	table_box = RichTextLabel.new()
	table_box.bbcode_enabled = true
	left_card.add_child(table_box)

	var right_card := UITheme.make_card()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right_card)
	fixture_box = RichTextLabel.new()
	fixture_box.bbcode_enabled = true
	right_card.add_child(fixture_box)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	root.add_child(btns)

	play_next_btn = Button.new()
	play_next_btn.text = "Play Next Match (3D) ▶"
	play_next_btn.custom_minimum_size = Vector2(210, 46)
	UITheme.style_primary_btn(play_next_btn, UITheme.ACCENT_EMERALD)
	play_next_btn.pressed.connect(_on_play_next)
	btns.add_child(play_next_btn)

	sim_next_btn = Button.new()
	sim_next_btn.text = "Sim Next Match"
	sim_next_btn.custom_minimum_size = Vector2(160, 46)
	sim_next_btn.pressed.connect(_on_sim_next)
	btns.add_child(sim_next_btn)

	sim_all_btn = Button.new()
	sim_all_btn.text = "Sim Remaining Tournament"
	sim_all_btn.custom_minimum_size = Vector2(210, 46)
	sim_all_btn.pressed.connect(_on_sim_all)
	btns.add_child(sim_all_btn)

	_populate_comp_teams()

func _populate_comp_teams() -> void:
	user_team_opt.clear()
	var comp: Dictionary = db.competitions[comp_opt.selected]
	for tid in comp["team_ids"]:
		var t: TeamData = db.teams.get(tid, null)
		if t != null:
			user_team_opt.add_item(t.name)

func _start_new_tournament() -> void:
	var comp: Dictionary = db.competitions[comp_opt.selected]
	var tids: Array[String] = []
	for tid in comp["team_ids"]:
		tids.append(str(tid))
	var utid: String = tids[clampi(user_team_opt.selected, 0, tids.size() - 1)]
	var ttype := TournamentEngine.TournamentType.ROUND_ROBIN
	if comp["type"] == "FRANCHISE_LEAGUE":
		ttype = TournamentEngine.TournamentType.FRANCHISE_LEAGUE
	elif comp["type"] == "KNOCKOUT_LEAGUE":
		ttype = TournamentEngine.TournamentType.ROUND_ROBIN
	active_tournament = TournamentEngine.create_tournament(comp["id"], comp["name"], int(comp["format"]), ttype, tids, utid)
	_save_tournament()
	_refresh_view()

func _on_play_next() -> void:
	if active_tournament == null:
		_start_new_tournament()
	var fx := active_tournament.get_next_unplayed_fixture()
	if not fx.is_empty():
		play_tournament_match.emit(active_tournament, fx)

func _on_sim_next() -> void:
	if active_tournament == null:
		_start_new_tournament()
	var fx := active_tournament.get_next_unplayed_fixture()
	if fx.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var m := MatchState.new()
	m.format = MatchFormat.create_preset(active_tournament.format_type)
	m.team_a = db.teams[fx["home_id"]]
	m.team_b = db.teams[fx["away_id"]]
	MatchSimulator.simulate_full_match(m, rng, 2)
	active_tournament.record_match_result(fx["id"], m)
	_save_tournament()
	_refresh_view()

func _on_sim_all() -> void:
	if active_tournament == null:
		_start_new_tournament()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var guard := 0
	while active_tournament.champion_team_id == "" and guard < 80:
		var fx := active_tournament.get_next_unplayed_fixture()
		if fx.is_empty():
			break
		var m := MatchState.new()
		m.format = MatchFormat.create_preset(active_tournament.format_type)
		m.team_a = db.teams[fx["home_id"]]
		m.team_b = db.teams[fx["away_id"]]
		MatchSimulator.simulate_full_match(m, rng, 2)
		active_tournament.record_match_result(fx["id"], m)
		guard += 1
	_save_tournament()
	_refresh_view()

func _save_tournament() -> void:
	if active_tournament != null:
		LocalStorageManager.save_atomic("tournament_active", active_tournament.to_dict())

func _refresh_view() -> void:
	if active_tournament == null:
		status_lbl.text = "Select a competition and press 'New Season' to begin."
		table_box.text = "[b]POINTS TABLE[/b]\nNo active season."
		fixture_box.text = "[b]SCHEDULE[/b]\nCreate a tournament to generate fixtures."
		return

	if active_tournament.champion_team_id != "":
		var ch: TeamData = db.teams.get(active_tournament.champion_team_id, null)
		status_lbl.text = "%s — CHAMPION: %s!" % [active_tournament.name, ch.name if ch else active_tournament.champion_team_id]
	else:
		status_lbl.text = "%s — Season %d Active" % [active_tournament.name, active_tournament.season_number]

	var tlines: Array[String] = ["[b][color=#f59e0b]POINTS TABLE[/color][/b]\n[code]TEAM   P  W  L  PTS   NRR[/code]"]
	for row in active_tournament.get_sorted_table():
		var t: TeamData = db.teams.get(row["team_id"], null)
		var code := t.short_code if t else str(row["team_id"])
		tlines.append("[code]%-5s %2d %2d %2d  %3d  %+.2f[/code]" % [
			code, int(row["played"]), int(row["won"]), int(row["lost"]), int(row["pts"]), float(row["nrr"])
		])
	if not active_tournament.season_history.is_empty():
		tlines.append("\n[b]Champions History:[/b]")
		for sh in active_tournament.season_history:
			var ct: TeamData = db.teams.get(sh["champion_id"], null)
			tlines.append("• Season %d: %s" % [int(sh["season"]), ct.name if ct else str(sh["champion_id"])])
	table_box.text = "\n".join(tlines)

	var flines: Array[String] = ["[b][color=#38bdf8]FIXTURES & RESULTS[/color][/b]"]
	for f in active_tournament.fixtures:
		var ha: TeamData = db.teams.get(f["home_id"], null)
		var aw: TeamData = db.teams.get(f["away_id"], null)
		var tag := "[%s] " % str(f["stage"])
		if bool(f["played"]):
			flines.append("%s%s vs %s — [color=#10b981]%s[/color]" % [tag, ha.short_code if ha else f["home_id"], aw.short_code if aw else f["away_id"], str(f["result_text"])])
		else:
			flines.append("%s[b]%s vs %s[/b] (Upcoming)" % [tag, ha.name if ha else f["home_id"], aw.name if aw else f["away_id"]])
	fixture_box.text = "\n".join(flines)
	var has_next := not active_tournament.get_next_unplayed_fixture().is_empty()
	play_next_btn.disabled = not has_next
	sim_next_btn.disabled = not has_next
	sim_all_btn.disabled = not has_next
