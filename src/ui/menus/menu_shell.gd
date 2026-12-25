class_name MenuShell
extends Control

signal launch_quick_match(config: Dictionary)
signal simulate_quick_match(config: Dictionary)
signal resume_saved_match()
signal launch_tournament_match(tourn: TournamentEngine, fixture: Dictionary)
signal launch_career_match(career: CareerEngine)
signal launch_practice_mode(kind: String)
signal launch_showcase_mode()
signal settings_applied(settings: Dictionary)
signal custom_teams_saved()

var db: WorldDatabase
var settings: Dictionary
var match_history: Array[Dictionary] = []
var active_tournament: TournamentEngine

# 3D Live Stadium + Featured Batter Backdrop
var bg_viewport_container: SubViewportContainer
var bg_viewport: SubViewport
var bg_cam: Camera3D
var bg_orbit_time: float = 0.0

# AAA Commercial Home Hub + Panel Switcher (no plain rectangle sidebar!)
var home_hub: Control
var workspace_wrap: PanelContainer
var content_holder: Control
var top_bar_home_btn: Button
var resume_btn: Button
var status_toast: Label
var credits_modal: PanelContainer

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
var top_nav_buttons: Array[Button] = []

func setup(p_db: WorldDatabase, p_settings: Dictionary, p_history: Array[Dictionary], p_tourn: TournamentEngine) -> void:
	db = p_db
	settings = p_settings
	match_history = p_history
	active_tournament = p_tourn
	_build_shell()
	show_home_hub()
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

func handle_back_navigation() -> bool:
	if credits_modal != null and credits_modal.visible:
		credits_modal.visible = false
		return true
	if home_hub != null and not home_hub.visible:
		show_home_hub()
		return true
	return false

func _build_shell() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build_3d_backdrop()

	# Subtle Broadcast Dark Scrim over Live 3D Backdrop
	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scrim.color = Color(0.02, 0.05, 0.11, 0.62)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	outer.offset_left = 18; outer.offset_right = -18
	outer.offset_top = 12; outer.offset_bottom = -12
	outer.add_theme_constant_override("separation", 10)
	add_child(outer)

	# Top Commercial Sports Header Bar
	var top_card := UITheme.make_card(Color(0.04, 0.08, 0.16, 0.88), UITheme.ACCENT_GOLD)
	outer.add_child(top_card)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_card.add_child(top_row)

	var brand_col := VBoxContainer.new()
	top_row.add_child(brand_col)
	var brand := Label.new()
	brand.text = "CRICKET UNIVERSE"
	brand.add_theme_font_size_override("font_size", 22)
	brand.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	brand_col.add_child(brand)
	var sub := Label.new()
	sub.text = "PRO EDITION • 100% OFFLINE 3D"
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", UITheme.ACCENT_SKY)
	brand_col.add_child(sub)

	top_bar_home_btn = Button.new()
	top_bar_home_btn.text = "◀ HOME HUB"
	top_bar_home_btn.custom_minimum_size = Vector2(120, 38)
	top_bar_home_btn.visible = false
	top_bar_home_btn.pressed.connect(show_home_hub)
	top_row.add_child(top_bar_home_btn)

	status_toast = Label.new()
	status_toast.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_toast.text = "Skipper: %s  |  Ready Offline" % str(db.user_profile.get("manager_name", "Skipper"))
	status_toast.add_theme_font_size_override("font_size", 13)
	status_toast.add_theme_color_override("font_color", UITheme.ACCENT_EMERALD)
	top_row.add_child(status_toast)

	resume_btn = Button.new()
	resume_btn.text = "CONTINUE MATCH ▶"
	resume_btn.custom_minimum_size = Vector2(165, 38)
	UITheme.style_primary_btn(resume_btn, UITheme.ACCENT_GOLD)
	resume_btn.visible = false
	resume_btn.pressed.connect(func() -> void: resume_saved_match.emit())
	top_row.add_child(resume_btn)

	var show_btn := Button.new()
	show_btn.text = "★ SHOWCASE"
	show_btn.custom_minimum_size = Vector2(118, 38)
	UITheme.style_primary_btn(show_btn, Color("#7c3aed"))
	show_btn.pressed.connect(func() -> void: launch_showcase_mode.emit())
	top_row.add_child(show_btn)

	var cred_btn := Button.new()
	cred_btn.text = "Credits"
	cred_btn.custom_minimum_size = Vector2(82, 38)
	cred_btn.pressed.connect(func() -> void: credits_modal.visible = true)
	top_row.add_child(cred_btn)

	var set_top_btn := Button.new()
	set_top_btn.text = "Settings"
	set_top_btn.custom_minimum_size = Vector2(88, 38)
	set_top_btn.pressed.connect(func() -> void: show_tab(8))
	top_row.add_child(set_top_btn)

	# Main Stack: Either Commercial Home Hub Grid OR Active Workspace Card
	var main_stage := Control.new()
	main_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(main_stage)

	_build_home_hub(main_stage)

	workspace_wrap = UITheme.make_card(Color(0.05, 0.09, 0.17, 0.90), Color("#28416b"))
	workspace_wrap.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	workspace_wrap.visible = false
	main_stage.add_child(workspace_wrap)

	var ws_v := VBoxContainer.new()
	ws_v.add_theme_constant_override("separation", 8)
	workspace_wrap.add_child(ws_v)

	# Compact horizontal quick-jump pills when inside subscreens
	var pill_scroll := ScrollContainer.new()
	pill_scroll.custom_minimum_size = Vector2(0, 42)
	ws_v.add_child(pill_scroll)
	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 6)
	pill_scroll.add_child(pill_row)
	var pill_names := ["Quick Match", "Career", "Tournaments", "Auction", "Team Manager", "Practice", "Statistics", "Customize", "Settings"]
	top_nav_buttons.clear()
	for i in range(pill_names.size()):
		var b := Button.new()
		b.text = pill_names[i]
		b.custom_minimum_size = Vector2(108, 34)
		b.add_theme_font_size_override("font_size", 12)
		var idx := i
		b.pressed.connect(func() -> void: show_tab(idx))
		pill_row.add_child(b)
		top_nav_buttons.append(b)

	content_holder = Control.new()
	content_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ws_v.add_child(content_holder)

	_mount_all_panels()
	_build_credits_modal()

func _build_3d_backdrop() -> void:
	bg_viewport_container = SubViewportContainer.new()
	bg_viewport_container.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg_viewport_container.stretch = true
	bg_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_viewport_container)

	bg_viewport = SubViewport.new()
	bg_viewport.size = Vector2i(960, 540)
	bg_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	bg_viewport.own_world_3d = true
	bg_viewport_container.add_child(bg_viewport)

	var st := CricketStadium3D.new()
	bg_viewport.add_child(st)
	var wem: Dictionary = db.stadiums.get("mumbai_marine", {})
	st.configure_match(wem, "BALANCED", "EVENING", MatchFormat.BallColor.WHITE, "CLEAR", 0.15, 2)

	# Featured Hero 3D Cricketer standing at batting crease under evening floodlights
	var hero := CricketPlayer3D.new()
	bg_viewport.add_child(hero)
	var ind_team: TeamData = db.teams.get("int_ind_m", null)
	var star: PlayerData = ind_team.get_playing_xi()[0] if ind_team != null else null
	hero.configure(star, ind_team, CricketPlayer3D.EquipMode.BATTER, false)
	hero.position = Vector3(-0.35, 0.0, 8.85)
	hero.set_anim(CricketPlayer3D.AnimState.BAT_STANCE)

	bg_cam = Camera3D.new()
	bg_cam.fov = 33.0
	bg_cam.position = Vector3(1.15, 1.66, 4.7)
	bg_viewport.add_child(bg_cam)
	bg_cam.look_at_from_position(bg_cam.position, Vector3(1.25, 1.00, 8.85), Vector3.UP)

func _process(delta: float) -> void:
	if visible and home_hub != null and home_hub.visible and bg_cam != null:
		bg_orbit_time += delta * 0.22
		var p := Vector3(sin(bg_orbit_time) * 0.45 + 1.15, 1.66 + sin(bg_orbit_time * 0.7) * 0.14, 4.7 + cos(bg_orbit_time) * 0.45)
		bg_cam.position = p
		bg_cam.look_at_from_position(p, Vector3(1.25, 1.00, 8.85), Vector3.UP)

func _build_home_hub(parent: Control) -> void:
	home_hub = Control.new()
	home_hub.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	parent.add_child(home_hub)

	# Left Hero Match Banner + Feature Mode Cards Grid (leaving right 42% open for live 3D Stadium + Featured Player!)
	var left_v := VBoxContainer.new()
	left_v.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	left_v.offset_right = 730
	left_v.add_theme_constant_override("separation", 9)
	home_hub.add_child(left_v)

	# Top Hero Feature Card
	var hero_card := UITheme.make_card(Color(0.05, 0.11, 0.22, 0.90), UITheme.ACCENT_GOLD)
	hero_card.custom_minimum_size = Vector2(0, 128)
	left_v.add_child(hero_card)
	var hc_row := HBoxContainer.new()
	hc_row.add_theme_constant_override("separation", 14)
	hero_card.add_child(hc_row)
	var hc_txt := VBoxContainer.new()
	hc_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hc_row.add_child(hc_txt)
	var h_title := Label.new()
	h_title.text = "MATCHDAY 3D • EXHIBITION & SERIES"
	h_title.add_theme_font_size_override("font_size", 22)
	h_title.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	hc_txt.add_child(h_title)
	var h_sub := Label.new()
	h_sub.text = "72 International & Franchise Teams • Authentic Physics • Front-Facing & Broadcast Cameras"
	h_sub.add_theme_font_size_override("font_size", 13)
	h_sub.add_theme_color_override("font_color", Color("#cbd5e1"))
	h_sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	hc_txt.add_child(h_sub)
	var q_play := Button.new()
	q_play.text = "QUICK MATCH ▶"
	q_play.custom_minimum_size = Vector2(185, 58)
	UITheme.style_primary_btn(q_play, UITheme.ACCENT_EMERALD)
	q_play.pressed.connect(func() -> void: show_tab(0))
	hc_row.add_child(q_play)

	# Commercial Sports Grid Cards
	var cards_grid := GridContainer.new()
	cards_grid.columns = 3
	cards_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_grid.add_theme_constant_override("h_separation", 10)
	cards_grid.add_theme_constant_override("v_separation", 10)
	left_v.add_child(cards_grid)

	var mode_cards := [
		["CAREER MODE", "Rise Domestic to Int'l Captain", 1, UITheme.ACCENT_SKY],
		["TOURNAMENTS", "World Cup, Test Series & Knockouts", 2, UITheme.ACCENT_GOLD],
		["FRANCHISE AUCTION", "Live AI Bidding, Retentions & Purse", 3, Color("#a855f7")],
		["TEAM MANAGER", "XI Selection, Order & Transfers", 4, UITheme.ACCENT_EMERALD],
		["PRACTICE ARENA", "Batting Nets & Bowling Drills", 5, UITheme.ACCENT_SKY],
		["STATISTICS", "Rankings & Local Match History", 6, Color("#f97316")],
		["CUSTOMIZE", "Jerseys, Profiles & JSON Export", 7, UITheme.ACCENT_GOLD],
		["3D SHOWCASE", "Live Stadium, Camera & Physics Tour", -1, Color("#ec4899")],
		["SETTINGS", "Graphics, 60 FPS, Audio & Controls", 8, Color("#64748b")]
	]
	for item in mode_cards:
		var card := UITheme.make_card(Color(0.05, 0.10, 0.19, 0.88), item[3])
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cards_grid.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var ct := Label.new()
		ct.text = item[0]
		ct.add_theme_font_size_override("font_size", 15)
		ct.add_theme_color_override("font_color", item[3])
		cv.add_child(ct)
		var cd := Label.new()
		cd.text = item[1]
		cd.add_theme_font_size_override("font_size", 11)
		cd.add_theme_color_override("font_color", Color("#cbd5e1"))
		cd.autowrap_mode = TextServer.AUTOWRAP_WORD
		cd.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(cd)
		var ob := Button.new()
		ob.text = "OPEN ▶"
		ob.custom_minimum_size = Vector2(0, 32)
		var target_tab: int = int(item[2])
		ob.pressed.connect(func() -> void:
			if target_tab < 0:
				launch_showcase_mode.emit()
			else:
				show_tab(target_tab)
		)
		cv.add_child(ob)

func _mount_all_panels() -> void:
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

func _build_credits_modal() -> void:
	credits_modal = UITheme.make_card(Color("#08101e"), UITheme.ACCENT_GOLD)
	credits_modal.set_anchors_and_offsets_preset(PRESET_CENTER)
	credits_modal.offset_left = -280; credits_modal.offset_right = 280
	credits_modal.offset_top = -190; credits_modal.offset_bottom = 190
	credits_modal.visible = false
	add_child(credits_modal)
	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 10)
	credits_modal.add_child(cv)
	var ct := Label.new()
	ct.text = "CRICKET UNIVERSE — CREDITS & LICENSES"
	ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ct.add_theme_font_size_override("font_size", 19)
	ct.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	cv.add_child(ct)
	var cb := Label.new()
	cb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb.autowrap_mode = TextServer.AUTOWRAP_WORD
	cb.text = "Built natively on Godot Engine 4.8 (MIT License) for Android ARM64.\nAll 3D characters, stadiums, turf shaders, procedural PCM audio, offline cricket physics, and broadcast UI are original assets created for Cricket Universe.\n100% Offline • Zero Ads • Zero Accounts."
	cv.add_child(cb)
	var ok := Button.new()
	ok.text = "Close"
	ok.custom_minimum_size = Vector2(150, 40)
	ok.pressed.connect(func() -> void: credits_modal.visible = false)
	cv.add_child(ok)

func show_home_hub() -> void:
	if home_hub != null: home_hub.visible = true
	if workspace_wrap != null: workspace_wrap.visible = false
	if top_bar_home_btn != null: top_bar_home_btn.visible = false

func show_tab(idx: int) -> void:
	if home_hub != null: home_hub.visible = false
	if workspace_wrap != null: workspace_wrap.visible = true
	if top_bar_home_btn != null: top_bar_home_btn.visible = true
	for i in range(all_panels.size()):
		all_panels[i].visible = (i == idx)
		if i < top_nav_buttons.size():
			if i == idx:
				UITheme.style_primary_btn(top_nav_buttons[i], UITheme.ACCENT_EMERALD)
			else:
				top_nav_buttons[i].remove_theme_stylebox_override("normal")
				top_nav_buttons[i].remove_theme_stylebox_override("hover")
	if idx == 6 and stats_panel != null:
		stats_panel.queue_free()
		stats_panel = TeamStatsSettingsPanel.new()
		stats_panel.setup(db, settings, match_history, TeamStatsSettingsPanel.Mode.STATISTICS)
		content_holder.add_child(stats_panel)
		all_panels[6] = stats_panel
