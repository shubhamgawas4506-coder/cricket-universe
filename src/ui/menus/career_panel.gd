class_name CareerPanel
extends Control

signal play_career_match_3d(career: CareerEngine)

var db: WorldDatabase
var active_career: CareerEngine
var current_slot: int = 0
var slot_opt: OptionButton
var name_edit: LineEdit
var country_opt: OptionButton
var role_opt: OptionButton
var hand_opt: OptionButton
var bowl_opt: OptionButton

var create_box: VBoxContainer
var dash_box: VBoxContainer
var summary_lbl: RichTextLabel
var train_grid: GridContainer
var log_box: RichTextLabel

func setup(p_db: WorldDatabase) -> void:
	db = p_db
	_build_ui()
	_load_slot(0)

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
	hdr.text = "CAREER MODE"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	top.add_child(hdr)

	slot_opt = OptionButton.new()
	for s in range(3):
		slot_opt.add_item("Save Slot %d" % (s + 1))
	slot_opt.item_selected.connect(func(idx: int) -> void: _load_slot(idx))
	top.add_child(slot_opt)

	var del_btn := Button.new()
	del_btn.text = "Reset Slot"
	del_btn.pressed.connect(func() -> void:
		LocalStorageManager.delete_save("career_slot_%d" % current_slot)
		_load_slot(current_slot)
	)
	top.add_child(del_btn)

	# New Career Creation View
	create_box = VBoxContainer.new()
	create_box.add_theme_constant_override("separation", 10)
	root.add_child(create_box)

	var card := UITheme.make_card()
	create_box.add_child(card)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 8)
	card.add_child(g)

	name_edit = LineEdit.new()
	name_edit.text = "Aryan Malhotra"
	_add_row(g, "Player Name", name_edit)

	country_opt = OptionButton.new()
	for c in ["IND", "AUS", "ENG", "NZ", "SA", "PAK", "SL", "BAN", "AFG", "WI"]:
		country_opt.add_item(c)
	_add_row(g, "Nationality", country_opt)

	role_opt = OptionButton.new()
	for r in ["Batsman", "Bowler", "All-Rounder", "Wicketkeeper"]:
		role_opt.add_item(r)
	role_opt.selected = 2
	_add_row(g, "Primary Role", role_opt)

	hand_opt = OptionButton.new()
	hand_opt.add_item("Right Hand")
	hand_opt.add_item("Left Hand")
	_add_row(g, "Batting Hand", hand_opt)

	bowl_opt = OptionButton.new()
	for bs in ["Right-Arm Fast", "Right-Arm Medium", "Left-Arm Fast", "Off Spin", "Leg Spin"]:
		bowl_opt.add_item(bs)
	_add_row(g, "Bowling Style", bowl_opt)

	var start_c_btn := Button.new()
	start_c_btn.text = "START PRO CRICKET CAREER ▶"
	start_c_btn.custom_minimum_size = Vector2(260, 48)
	UITheme.style_primary_btn(start_c_btn, UITheme.ACCENT_EMERALD)
	start_c_btn.pressed.connect(_create_career)
	create_box.add_child(start_c_btn)

	# Active Career Dashboard
	dash_box = VBoxContainer.new()
	dash_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dash_box.add_theme_constant_override("separation", 10)
	root.add_child(dash_box)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	dash_box.add_child(split)

	var sum_card := UITheme.make_card()
	sum_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(sum_card)
	summary_lbl = RichTextLabel.new()
	summary_lbl.bbcode_enabled = true
	sum_card.add_child(summary_lbl)

	var tr_card := UITheme.make_card()
	tr_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(tr_card)
	var tr_v := VBoxContainer.new()
	tr_card.add_child(tr_v)
	var tr_title := Label.new()
	tr_title.text = "TRAINING & SKILL UPGRADES (+2 per SP)"
	tr_title.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	tr_v.add_child(tr_title)
	train_grid = GridContainer.new()
	train_grid.columns = 2
	train_grid.add_theme_constant_override("h_separation", 8)
	train_grid.add_theme_constant_override("v_separation", 8)
	tr_v.add_child(train_grid)

	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.custom_minimum_size = Vector2(0, 95)
	tr_v.add_child(log_box)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	dash_box.add_child(actions)

	var play_btn := Button.new()
	play_btn.text = "Play Career Match (3D) ▶"
	play_btn.custom_minimum_size = Vector2(220, 48)
	UITheme.style_primary_btn(play_btn, UITheme.ACCENT_EMERALD)
	play_btn.pressed.connect(func() -> void:
		if active_career != null:
			play_career_match_3d.emit(active_career)
	)
	actions.add_child(play_btn)

	var sim_btn := Button.new()
	sim_btn.text = "Sim Next Career Match"
	sim_btn.custom_minimum_size = Vector2(200, 48)
	UITheme.style_primary_btn(sim_btn, UITheme.ACCENT_SKY)
	sim_btn.pressed.connect(_sim_career_match)
	actions.add_child(sim_btn)

func _add_row(g: GridContainer, label: String, c: Control) -> void:
	var l := Label.new()
	l.text = label
	g.add_child(l)
	c.custom_minimum_size = Vector2(260, 38)
	g.add_child(c)

func _load_slot(slot: int) -> void:
	current_slot = slot
	var key := "career_slot_%d" % slot
	if LocalStorageManager.has_save(key):
		var res := LocalStorageManager.load_with_recovery(key)
		if not bool(res.get("used_default", true)):
			active_career = CareerEngine.from_dict(res["data"])
			create_box.visible = false
			dash_box.visible = true
			_refresh_dashboard()
			return
	active_career = null
	create_box.visible = true
	dash_box.visible = false

func _create_career() -> void:
	var pname := name_edit.text.strip_edges()
	if pname == "": pname = "Cricket Star"
	var country := country_opt.get_item_text(country_opt.selected)
	var bstyles := [
		PlayerData.BowlingStyle.RIGHT_ARM_FAST,
		PlayerData.BowlingStyle.RIGHT_ARM_MEDIUM,
		PlayerData.BowlingStyle.LEFT_ARM_FAST,
		PlayerData.BowlingStyle.RIGHT_ARM_OFF_SPIN,
		PlayerData.BowlingStyle.RIGHT_ARM_LEG_SPIN
	]
	active_career = CareerEngine.create_new_career(current_slot, pname, country, role_opt.selected, hand_opt.selected, bstyles[bowl_opt.selected])
	_save_career()
	create_box.visible = false
	dash_box.visible = true
	_refresh_dashboard()

func _sim_career_match() -> void:
	if active_career == null or active_career.tier == CareerEngine.Tier.RETIRED:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var p := active_career.player
	var bat_skill := float(p.get_batting_overall()) / 100.0
	var bowl_skill := float(p.get_bowling_overall()) / 100.0
	var runs := clampi(int(rng.randfn(bat_skill * 48.0, 22.0)), 0, 145)
	var balls := maxi(4, int(float(runs) * rng.randf_range(0.68, 1.15)))
	var sixes := int(runs / 24)
	var fours := int((runs - sixes * 6) / 9)
	var wkts := 0 if p.role == PlayerData.Role.BATTER else clampi(int(rng.randfn(bowl_skill * 2.1, 1.1)), 0, 5)
	active_career.record_match_performance(runs, balls, fours, sixes, rng.randf() < 0.78, wkts, 24 if wkts > 0 or p.role != PlayerData.Role.BATTER else 0, rng.randi_range(16, 42))
	_save_career()
	_refresh_dashboard()

func save_external_update() -> void:
	_save_career()
	_refresh_dashboard()

func _save_career() -> void:
	if active_career != null:
		LocalStorageManager.save_atomic("career_slot_%d" % current_slot, active_career.to_dict())

func _refresh_dashboard() -> void:
	if active_career == null:
		return
	var p := active_career.player
	summary_lbl.text = "[b][color=#f59e0b]%s[/color][/b] (Age %d | %s)\n" % [p.full_name, p.age, p.nationality]
	summary_lbl.text += "Stage: [color=#10b981]%s[/color]%s\n" % [CareerEngine.tier_label(active_career.tier), " (CAPTAIN)" if active_career.is_captain else ""]
	summary_lbl.text += "Season %d (%d/%d Matches) | Contract: $%dk\n" % [active_career.season, active_career.match_in_season, active_career.matches_per_season, int(p.contract_value / 1000)]
	summary_lbl.text += "Overall: [b]%d[/b] | BAT %d | BOWL %d | Form %d | World Rank #%d\n\n" % [p.get_overall_rating(), p.get_batting_overall(), p.get_bowling_overall(), p.form, active_career.world_rank]
	summary_lbl.text += "[b]Career Totals:[/b] %d Matches | %d Runs | %d Wickets\n" % [active_career.get_total_matches(), active_career.get_total_runs(), active_career.get_total_wickets()]
	summary_lbl.text += "[b]Skill Points Available:[/b] [color=#38bdf8]%d[/color]\n" % active_career.skill_points
	if not active_career.milestones.is_empty():
		summary_lbl.text += "\n[b]Milestones:[/b] " + ", ".join(active_career.milestones)

	for ch in train_grid.get_children():
		ch.queue_free()
	var attrs := [
		["Technique", "batting_technique"],
		["Timing", "shot_timing"],
		["Power", "power"],
		["Footwork", "footwork"],
		["Bowl Speed", "bowling_speed"],
		["Accuracy", "bowling_accuracy"],
		["Swing", "swing"],
		["Spin", "spin"],
		["Fielding", "fielding"],
		["Stamina", "stamina"]
	]
	for a in attrs:
		var btn := Button.new()
		btn.text = "%s: %d (+)" % [a[0], int(p.get(a[1]))]
		btn.disabled = active_career.skill_points <= 0 or active_career.tier == CareerEngine.Tier.RETIRED
		btn.custom_minimum_size = Vector2(180, 38)
		btn.pressed.connect(func() -> void:
			if active_career.train_attribute(a[1]):
				_save_career()
				_refresh_dashboard()
		)
		train_grid.add_child(btn)

	var rev := active_career.career_log.duplicate()
	rev.reverse()
	log_box.text = "[b]Career Feed:[/b]\n" + "\n".join(rev.slice(0, 6))
