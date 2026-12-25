extends Node

var db: WorldDatabase
var settings: Dictionary
var match_history: Array[Dictionary] = []
var active_tournament: TournamentEngine

var menu_shell: MenuShell
var match_world: Match3DWorld
var match_hud: MatchHUD
var showcase_director: Node
var menu_music_player: AudioStreamPlayer

# Active context for post-match hookups
var context_kind: String = "QUICK" # QUICK, TOURNAMENT, CAREER, PRACTICE
var context_tourn: TournamentEngine
var context_fixture: Dictionary = {}
var context_career: CareerEngine
var current_match: MatchState

func _ready() -> void:
	get_window().set_theme(UITheme.build_theme())
	get_tree().set_auto_accept_quit(false)
	LocalStorageManager.ensure_dirs()
	SoundAndCommentary.ensure_audio_buses()
	menu_music_player = AudioStreamPlayer.new()
	menu_music_player.stream = SoundAndCommentary.generate_menu_music_loop_wav()
	menu_music_player.bus = "Music"
	add_child(menu_music_player)
	db = WorldDatabase.create_default_database()
	_load_persistent_data()
	_apply_runtime_settings()
	_show_main_menu()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
		_autosave_active_match()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if what == NOTIFICATION_WM_CLOSE_REQUEST and OS.get_name() != "Android":
			_autosave_active_match()
			get_tree().quit()
			return
		_handle_android_back()

func _handle_android_back() -> void:
	if showcase_director != null:
		showcase_director.queue_free()
		showcase_director = null
		_show_main_menu()
		return
	if match_hud != null and match_hud.visible:
		if match_hud.handle_back_navigation():
			return
	if menu_shell != null and menu_shell.visible:
		if menu_shell.handle_back_navigation():
			return
	_autosave_active_match()
	get_tree().quit()

func _load_persistent_data() -> void:
	var s_res := LocalStorageManager.load_with_recovery("settings", LocalStorageManager.default_settings())
	settings = s_res["data"]
	if bool(s_res.get("used_default", false)):
		LocalStorageManager.save_atomic("settings", settings)

	var p_res := LocalStorageManager.load_with_recovery("profile", db.user_profile)
	db.user_profile = p_res["data"]
	if bool(p_res.get("used_default", false)):
		LocalStorageManager.save_atomic("profile", db.user_profile)

	var h_res := LocalStorageManager.load_with_recovery("match_history", {"items": []})
	match_history.clear()
	for item in h_res["data"].get("items", []):
		match_history.append(item)

	var t_res := LocalStorageManager.load_with_recovery("tournament_active", {})
	if not bool(t_res.get("used_default", true)) and not t_res["data"].is_empty():
		active_tournament = TournamentEngine.from_dict(t_res["data"])

	var c_res := LocalStorageManager.load_with_recovery("teams_custom", {})
	if not bool(c_res.get("used_default", true)) and c_res["data"].has("teams"):
		for tid in c_res["data"]["teams"]:
			if db.teams.has(tid):
				db.teams[tid].from_dict(c_res["data"]["teams"][tid])

func _save_custom_teams_snapshot() -> void:
	var tmap := {}
	for tid in db.teams:
		tmap[tid] = db.teams[tid].to_dict()
	LocalStorageManager.save_atomic("teams_custom", {"teams": tmap})
	LocalStorageManager.save_atomic("profile", db.user_profile)

func _apply_runtime_settings() -> void:
	Engine.max_fps = int(settings.get("target_fps", 60))
	var preset := int(settings.get("graphics_preset", 2))
	var dyn_res := bool(settings.get("dynamic_resolution", true))
	var scale_table: Array[float] = [0.68, 0.82, 0.94, 1.0]
	var scale: float = scale_table[clampi(preset, 0, 3)]
	if not dyn_res and preset >= 2:
		scale = 1.0
	get_viewport().scaling_3d_scale = scale
	SoundAndCommentary.apply_audio_volumes(settings)

	if match_world != null:
		match_world.set_graphics_preset(preset)
		match_world.commentary_enabled = bool(settings.get("commentary_enabled", true))

func _show_main_menu() -> void:
	_teardown_match_view()
	if menu_music_player != null and not menu_music_player.playing:
		menu_music_player.play()
	if menu_shell == null:
		menu_shell = MenuShell.new()
		add_child(menu_shell)
		menu_shell.setup(db, settings, match_history, active_tournament)
		menu_shell.launch_quick_match.connect(_on_launch_quick_match)
		menu_shell.simulate_quick_match.connect(_on_sim_quick_match)
		menu_shell.resume_saved_match.connect(_on_resume_saved_match)
		menu_shell.launch_tournament_match.connect(_on_launch_tournament_match)
		menu_shell.launch_career_match.connect(_on_launch_career_match)
		menu_shell.launch_practice_mode.connect(_on_launch_practice_mode)
		if menu_shell.has_signal("launch_showcase_mode"):
			menu_shell.launch_showcase_mode.connect(_on_launch_showcase_mode)
		menu_shell.settings_applied.connect(func(s: Dictionary) -> void:
			settings = s
			_apply_runtime_settings()
		)
		menu_shell.custom_teams_saved.connect(_save_custom_teams_snapshot)
	menu_shell.visible = true
	menu_shell.refresh_resume_banner()

func _teardown_match_view() -> void:
	if showcase_director != null:
		showcase_director.queue_free()
		showcase_director = null
	if match_hud != null:
		match_hud.queue_free()
		match_hud = null
	if match_world != null:
		match_world.queue_free()
		match_world = null

func _on_launch_showcase_mode() -> void:
	if menu_music_player != null and menu_music_player.playing:
		menu_music_player.stop()
	if menu_shell != null:
		menu_shell.visible = false
	_teardown_match_view()
	var sc := ShowcaseDirector.new()
	showcase_director = sc
	add_child(sc)
	sc.showcase_finished.connect(_show_main_menu)
	sc.start(db, settings)

func _launch_3d_match(state: MatchState, user_team_id: String, p_practice: bool = false, p_practice_kind: String = "BATTING") -> void:
	current_match = state
	if menu_music_player != null and menu_music_player.playing:
		menu_music_player.stop()
	if menu_shell != null:
		menu_shell.visible = false
	_teardown_match_view()

	match_world = Match3DWorld.new()
	add_child(match_world)
	match_world.commentary_enabled = bool(settings.get("commentary_enabled", true))
	match_world.delivery_resolved.connect(func(_s: Dictionary) -> void:
		if bool(settings.get("auto_save", true)) and not p_practice:
			_autosave_active_match()
	)
	match_world.match_completed.connect(_on_live_match_completed)

	match_hud = MatchHUD.new()
	add_child(match_hud)
	match_hud.quit_to_menu_requested.connect(_on_exit_from_match)
	match_hud.match_saved_exit_requested.connect(func() -> void:
		_autosave_active_match()
		_show_main_menu()
	)
	match_hud.settings_changed_in_match.connect(func(p: int, f: int, cam_name: String) -> void:
		if p >= 0: settings["graphics_preset"] = p
		if f > 0: settings["target_fps"] = f
		if cam_name != "":
			settings["camera_preset"] = cam_name
			settings["camera_mode"] = cam_name
		LocalStorageManager.save_atomic("settings", settings)
		_apply_runtime_settings()
	)

	var st_data: Dictionary = db.stadiums.get(state.stadium_id, db.stadiums["mumbai_marine"])
	match_world.start_match_view(
		state,
		st_data,
		user_team_id,
		int(settings.get("graphics_preset", 2)),
		p_practice,
		p_practice_kind,
		not p_practice
	)
	match_hud.bind_world(match_world, str(settings.get("control_mode", "HYBRID")), settings)

func _on_launch_quick_match(cfg: Dictionary) -> void:
	context_kind = "QUICK"
	var m := _create_match_from_config(cfg)
	_launch_3d_match(m, cfg["team_a_id"])

func _on_sim_quick_match(cfg: Dictionary) -> void:
	var m := _create_match_from_config(cfg)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	MatchSimulator.simulate_full_match(m, rng, m.difficulty)
	_record_completed_match(m, cfg["team_a_id"])
	if menu_shell != null:
		menu_shell.notify_match_completed("Simulated Match: %s" % m.result_text)

func _create_match_from_config(cfg: Dictionary) -> MatchState:
	var m := MatchState.new()
	m.match_id = "m_%d" % int(Time.get_unix_time_from_system())
	m.format = MatchFormat.create_preset(int(cfg["format_type"]), int(cfg.get("custom_overs", 8)))
	m.team_a = db.teams[cfg["team_a_id"]]
	m.team_b = db.teams[cfg["team_b_id"]]
	m.stadium_id = str(cfg["stadium_id"])
	m.pitch_type = str(cfg["pitch_type"])
	m.time_of_day = str(cfg["time_of_day"])
	m.weather = str(cfg["weather"])
	m.difficulty = int(cfg["difficulty"])
	var toss_mode := int(cfg.get("toss_mode", 0))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if toss_mode == 0:
		CricketRulesEngine.start_match(m, m.team_a.id, true)
	elif toss_mode == 1:
		CricketRulesEngine.start_match(m, m.team_a.id, false)
	else:
		var tw := m.team_a.id if rng.randf() < 0.5 else m.team_b.id
		CricketRulesEngine.start_match(m, tw, rng.randf() < 0.55)
	return m

func _on_launch_tournament_match(tourn: TournamentEngine, fx: Dictionary) -> void:
	context_kind = "TOURNAMENT"
	context_tourn = tourn
	context_fixture = fx
	var m := MatchState.new()
	m.match_id = str(fx["id"])
	m.format = MatchFormat.create_preset(tourn.format_type)
	m.team_a = db.teams[fx["home_id"]]
	m.team_b = db.teams[fx["away_id"]]
	m.stadium_id = m.team_a.home_stadium_id
	m.difficulty = int(settings.get("difficulty", 2))
	CricketRulesEngine.start_match(m, tourn.user_team_id if (tourn.user_team_id == m.team_a.id or tourn.user_team_id == m.team_b.id) else m.team_a.id, true)
	_launch_3d_match(m, tourn.user_team_id)

func _on_launch_career_match(c: CareerEngine) -> void:
	context_kind = "CAREER"
	context_career = c
	var user_team_id := c.franchise_team_id if c.tier <= CareerEngine.Tier.FRANCHISE else c.international_team_id
	if not db.teams.has(user_team_id):
		user_team_id = "int_ind_m"
	var user_team: TeamData = db.teams[user_team_id]
	# Temporarily ensure career player is in XI
	if user_team.get_player(c.player.id) == null:
		user_team.squad[0] = c.player
		user_team.playing_xi_ids[0] = c.player.id
	var opp_id := "fr_che" if user_team_id != "fr_che" else "fr_blr"
	if c.tier == CareerEngine.Tier.INTERNATIONAL:
		opp_id = "int_aus_m" if user_team_id != "int_aus_m" else "int_eng_m"

	var m := MatchState.new()
	m.match_id = "career_%d" % int(Time.get_unix_time_from_system())
	m.format = MatchFormat.create_preset(MatchFormat.FormatType.FIVE_OVER)
	m.team_a = user_team
	m.team_b = db.teams[opp_id]
	m.stadium_id = user_team.home_stadium_id
	m.difficulty = int(settings.get("difficulty", 2))
	CricketRulesEngine.start_match(m, user_team.id, true)
	_launch_3d_match(m, user_team.id)

func _on_launch_practice_mode(kind: String) -> void:
	context_kind = "PRACTICE"
	var m := MatchState.new()
	m.format = MatchFormat.create_preset(MatchFormat.FormatType.FIVE_OVER)
	m.team_a = db.teams["int_ind_m"]
	m.team_b = db.teams["int_aus_m"]
	m.stadium_id = "mumbai_marine"
	m.difficulty = int(settings.get("difficulty", 2))
	CricketRulesEngine.start_match(m, m.team_a.id, true)
	_launch_3d_match(m, m.team_a.id, true, kind)

func _on_live_match_completed(m: MatchState) -> void:
	LocalStorageManager.delete_save("match_resume")
	var utid := match_world.user_controls_team_id if match_world != null else m.team_a.id
	_record_completed_match(m, utid)

	if context_kind == "TOURNAMENT" and context_tourn != null and not context_fixture.is_empty():
		context_tourn.record_match_result(context_fixture["id"], m)
		LocalStorageManager.save_atomic("tournament_active", context_tourn.to_dict())
	elif context_kind == "CAREER" and context_career != null:
		var runs := 0
		var balls := 0
		var fours := 0
		var sixes := 0
		var out_flag := false
		var wkts := 0
		var b_bowled := 0
		var r_conc := 0
		for inn in m.innings_list:
			if inn.batting_card.has(context_career.player.id):
				var bc: Dictionary = inn.batting_card[context_career.player.id]
				runs += int(bc.get("runs", 0))
				balls += int(bc.get("balls", 0))
				fours += int(bc.get("fours", 0))
				sixes += int(bc.get("sixes", 0))
				out_flag = bool(bc.get("out", false))
			if inn.bowling_card.has(context_career.player.id):
				var bw: Dictionary = inn.bowling_card[context_career.player.id]
				wkts += int(bw.get("wickets", 0))
				b_bowled += int(bw.get("balls", 0))
				r_conc += int(bw.get("runs", 0))
		context_career.record_match_performance(runs, balls, fours, sixes, out_flag, wkts, b_bowled, r_conc)
		LocalStorageManager.save_atomic("career_slot_%d" % context_career.slot_index, context_career.to_dict())

func _record_completed_match(m: MatchState, user_team_id: String) -> void:
	db.user_profile["matches_played"] = int(db.user_profile.get("matches_played", 0)) + 1
	if m.winner_team_id == user_team_id:
		db.user_profile["matches_won"] = int(db.user_profile.get("matches_won", 0)) + 1
	LocalStorageManager.save_atomic("profile", db.user_profile)

	match_history.append({
		"format": m.format.display_name,
		"team_a": m.team_a.short_code,
		"team_b": m.team_b.short_code,
		"result": m.result_text
	})
	LocalStorageManager.save_atomic("match_history", {"items": match_history})

func _on_exit_from_match() -> void:
	var txt := ""
	if current_match != null and current_match.phase == MatchState.Phase.COMPLETED:
		txt = "Match Completed: %s" % current_match.result_text
	_show_main_menu()
	if txt != "" and menu_shell != null:
		menu_shell.notify_match_completed(txt)

func _autosave_active_match() -> void:
	if current_match == null or current_match.phase == MatchState.Phase.COMPLETED or context_kind == "PRACTICE":
		return
	var inns := []
	for inn in current_match.innings_list:
		inns.append(inn.to_dict())
	var payload := {
		"match_id": current_match.match_id,
		"format_type": current_match.format.format_type,
		"custom_overs": current_match.format.max_overs_per_innings,
		"team_a_id": current_match.team_a.id,
		"team_b_id": current_match.team_b.id,
		"stadium_id": current_match.stadium_id,
		"pitch_type": current_match.pitch_type,
		"time_of_day": current_match.time_of_day,
		"weather": current_match.weather,
		"difficulty": current_match.difficulty,
		"phase": current_match.phase,
		"current_innings_index": current_match.current_innings_index,
		"innings_list": inns,
		"user_team_id": match_world.user_controls_team_id if match_world != null else current_match.team_a.id
	}
	LocalStorageManager.save_atomic("match_resume", payload)

func _on_resume_saved_match() -> void:
	var res := LocalStorageManager.load_with_recovery("match_resume", {})
	if bool(res.get("used_default", true)) or res["data"].is_empty():
		return
	var d: Dictionary = res["data"]
	var m := MatchState.new()
	m.match_id = str(d.get("match_id", "resume"))
	m.format = MatchFormat.create_preset(int(d.get("format_type", MatchFormat.FormatType.FIVE_OVER)), int(d.get("custom_overs", 5)))
	m.team_a = db.teams.get(str(d.get("team_a_id", "int_ind_m")), db.teams["int_ind_m"])
	m.team_b = db.teams.get(str(d.get("team_b_id", "int_aus_m")), db.teams["int_aus_m"])
	m.stadium_id = str(d.get("stadium_id", "mumbai_marine"))
	m.pitch_type = str(d.get("pitch_type", "BALANCED"))
	m.time_of_day = str(d.get("time_of_day", "DAY"))
	m.weather = str(d.get("weather", "CLEAR"))
	m.difficulty = int(d.get("difficulty", 2))
	m.phase = int(d.get("phase", MatchState.Phase.INNINGS_1))
	m.current_innings_index = int(d.get("current_innings_index", 0))
	m.innings_list.clear()
	for idict in d.get("innings_list", []):
		var inn := InningsState.new()
		inn.from_dict(idict)
		m.innings_list.append(inn)
	context_kind = "QUICK"
	_launch_3d_match(m, str(d.get("user_team_id", m.team_a.id)))
