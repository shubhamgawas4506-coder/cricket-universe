class_name MenuShell
extends Control

signal launch_quick_match(config: Dictionary)
signal simulate_quick_match(config: Dictionary)
signal resume_saved_match()
signal launch_tournament_match(tourn: TournamentEngine, fixture: Dictionary)
signal launch_career_match(career: CareerEngine)
signal launch_practice_mode(kind: String)
signal settings_applied(settings: Dictionary)
signal custom_teams_saved()

var db: WorldDatabase
var settings: Dictionary
var match_history: Array[Dictionary] = []
var active_tournament: TournamentEngine

var nav_buttons: Array[Button] = []
var content_holder: Control
var resume_btn: Button
var status_toast: Label

var quick_panel: QuickMatchPanel
var tourn_panel: TournamentPanel
var career_panel: CareerPanel
var auction_panel: AuctionPanel
var tm_panel: TeamStatsSettingsPanel
var prac_panel: TeamStatsSettingsPanel
var stats_panel: TeamStatsSettingsPanel
var cust_panel: TeamStatsSettingsPanel
var settings_panel: TeamStatsSettingsPanel
var all_panels: Array[Control] = []

func setup(p_db: WorldDatabase, p_settings: Dictionary, p_history: Array[Dictionary], p_tourn: TournamentEngine) -> void:
	db = p_db
	settings = p_settings
	match_history = p_history
	active_tournament = p_tourn
	_build_shell()
	show_tab(0)
	refresh_resume_banner()

func refresh_resume_banner() -> void:
	if resume_btn != null:
		resume_btn.visible = LocalStorageManager.has_save("match_resume")

func notify_match_completed(summary_text: String) -> void:
	if status_toast != null:
		status_toast.text = summary_text
	if tourn_panel != null:
		tourn_panel._refresh_view()
	if career_panel != null:
		career_panel.save_external_update()

func _build_shell() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.color = UITheme.BG_DARK
	add_child(bg)

	var hsplit := HBoxContainer.new()
	hsplit.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hsplit.offset_left = 14
	hsplit.offset_right = -14
	hsplit.offset_top = 12
	hsplit.offset_bottom = -12
	hsplit.add_theme_constant_override("separation", 14)
	add_child(hsplit)

	# Left Navigation Rail
	var nav_card := UITheme.make_card(UITheme.BG_PANEL, Color("#243b61"))
	nav_card.custom_minimum_size = Vector2(248, 0)
	hsplit.add_child(nav_card)

	var nav_v := VBoxContainer.new()
	nav_v.add_theme_constant_override("separation", 6)
	nav_card.add_child(nav_v)

	var brand := Label.new()
	brand.text = "CRICKET UNIVERSE"
	brand.add_theme_font_size_override("font_size", 21)
	brand.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	nav_v.add_child(brand)

	var sub := Label.new()
	sub.text = "100% OFFLINE 3D EDITION"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	nav_v.add_child(sub)

	resume_btn = Button.new()
	resume_btn.text = "Resume Saved Match ▶"
	resume_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_primary_btn(resume_btn, UITheme.ACCENT_GOLD)
	resume_btn.pressed.connect(func() -> void: resume_saved_match.emit())
	resume_btn.visible = false
	nav_v.add_child(resume_btn)

	var nav_scroll := ScrollContainer.new()
	nav_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_v.add_child(nav_scroll)

	var nav_list := VBoxContainer.new()
	nav_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_list.add_theme_constant_override("separation", 6)
	nav_scroll.add_child(nav_list)

	var items := [
		"Quick Match",
		"Career",
		"Tournaments",
		"Franchise Auction",
		"Team Manager",
		"Practice",
		"Statistics",
		"Customize",
		"Settings"
	]
	nav_buttons.clear()
	for i in range(items.size()):
		var b := Button.new()
		b.text = items[i]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(210, 42)
		var idx := i
		b.pressed.connect(func() -> void: show_tab(idx))
		nav_list.add_child(b)
		nav_buttons.append(b)

	# Right Main Content Area
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	hsplit.add_child(right_v)

	status_toast = Label.new()
	status_toast.text = "Ready for kickoff — All modes playable offline."
	status_toast.add_theme_font_size_override("font_size", 13)
	status_toast.add_theme_color_override("font_color", UITheme.ACCENT_EMERALD)
	right_v.add_child(status_toast)

	var main_card := UITheme.make_card(UITheme.BG_PANEL, Color("#243b61"))
	main_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(main_card)

	content_holder = Control.new()
	content_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_card.add_child(content_holder)

	quick_panel = QuickMatchPanel.new()
	quick_panel.setup(db, settings)
	quick_panel.start_match_requested.connect(func(cfg: Dictionary) -> void: launch_quick_match.emit(cfg))
	quick_panel.sim_match_requested.connect(func(cfg: Dictionary) -> void: simulate_quick_match.emit(cfg))

	career_panel = CareerPanel.new()
	career_panel.setup(db)
	career_panel.play_career_match_3d.connect(func(c: CareerEngine) -> void: launch_career_match.emit(c))

	tourn_panel = TournamentPanel.new()
	tourn_panel.setup(db, active_tournament)
	tourn_panel.play_tournament_match.connect(func(t: TournamentEngine, fx: Dictionary) -> void: launch_tournament_match.emit(t, fx))

	auction_panel = AuctionPanel.new()
	auction_panel.setup(db)
	auction_panel.auction_completed_saved.connect(func() -> void: custom_teams_saved.emit())

	tm_panel = TeamStatsSettingsPanel.new()
	tm_panel.setup(db, settings, match_history, TeamStatsSettingsPanel.Mode.TEAM_MANAGER)
	tm_panel.teams_customized_saved.connect(func() -> void: custom_teams_saved.emit())

	prac_panel = TeamStatsSettingsPanel.new()
	prac_panel.setup(db, settings, match_history, TeamStatsSettingsPanel.Mode.PRACTICE)
	prac_panel.start_practice_requested.connect(func(k: String) -> void: launch_practice_mode.emit(k))

	stats_panel = TeamStatsSettingsPanel.new()
	stats_panel.setup(db, settings, match_history, TeamStatsSettingsPanel.Mode.STATISTICS)

	cust_panel = TeamStatsSettingsPanel.new()
	cust_panel.setup(db, settings, match_history, TeamStatsSettingsPanel.Mode.CUSTOMIZE)
	cust_panel.teams_customized_saved.connect(func() -> void: custom_teams_saved.emit())

	settings_panel = TeamStatsSettingsPanel.new()
	settings_panel.setup(db, settings, match_history, TeamStatsSettingsPanel.Mode.SETTINGS)
	settings_panel.settings_updated.connect(func(s: Dictionary) -> void: settings_applied.emit(s))

	all_panels = [quick_panel, career_panel, tourn_panel, auction_panel, tm_panel, prac_panel, stats_panel, cust_panel, settings_panel]
	for p in all_panels:
		content_holder.add_child(p)
		p.visible = false

func show_tab(idx: int) -> void:
	for i in range(all_panels.size()):
		all_panels[i].visible = (i == idx)
		if i == idx:
			UITheme.style_primary_btn(nav_buttons[i], UITheme.ACCENT_EMERALD)
		else:
			nav_buttons[i].remove_theme_stylebox_override("normal")
			nav_buttons[i].remove_theme_stylebox_override("hover")
	# Rebuild stats panel dynamically when opened
	if idx == 6 and stats_panel != null:
		stats_panel.queue_free()
		stats_panel = TeamStatsSettingsPanel.new()
		stats_panel.setup(db, settings, match_history, TeamStatsSettingsPanel.Mode.STATISTICS)
		content_holder.add_child(stats_panel)
		all_panels[6] = stats_panel
