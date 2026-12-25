class_name TestModesAndStorage
extends RefCounted

static func run(t: TestAssert) -> void:
	_test_world_database(t)
	_test_match_simulator_and_ai(t)
	_test_tournament_and_playoffs(t)
	_test_auction_budgets_and_squads(t)
	_test_career_progression(t)
	_test_local_storage_and_corruption_recovery(t)
	_test_fielding_powerplay_cap(t)

static func _test_world_database(t: TestAssert) -> void:
	var db := WorldDatabase.create_default_database()
	var men := db.get_teams_by_category(TeamData.TeamCategory.INTERNATIONAL_MEN)
	var women := db.get_teams_by_category(TeamData.TeamCategory.INTERNATIONAL_WOMEN)
	var fran := db.get_teams_by_category(TeamData.TeamCategory.FRANCHISE)
	t.ok(men.size() >= 22, "Has >= 22 international men's teams (got %d)" % men.size())
	t.ok(women.size() >= 22, "Has >= 22 international women's teams (got %d)" % women.size())
	t.ok(fran.size() >= 20, "Has >= 20 franchise teams (got %d)" % fran.size())
	t.ok(db.stadiums.size() >= 8, "Has >= 8 stadiums")
	var ind: TeamData = db.teams["int_ind_m"]
	t.eq(ind.get_playing_xi().size(), 11, "India Men XI has 11 players")
	t.ok(ind.captain_id != "" and ind.wicketkeeper_id != "", "Captain and Wicketkeeper assigned")

static func _test_match_simulator_and_ai(t: TestAssert) -> void:
	var db := WorldDatabase.create_default_database()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var m := MatchState.new()
	m.format = MatchFormat.create_preset(MatchFormat.FormatType.FIVE_OVER)
	m.team_a = db.teams["int_ind_m"]
	m.team_b = db.teams["int_aus_m"]
	MatchSimulator.simulate_full_match(m, rng, CricketAI.Difficulty.PROFESSIONAL)
	t.eq(m.phase, MatchState.Phase.COMPLETED, "Simulated 5-over match completes cleanly")
	t.ok(m.innings_list.size() == 2, "Two innings recorded")
	t.ok(m.innings_list[0].total_runs >= 20, "Realistic 5-over total (%d)" % m.innings_list[0].total_runs)
	t.ok(m.result_text != "", "Result text populated: %s" % m.result_text)

	var t20 := MatchState.new()
	t20.format = MatchFormat.create_preset(MatchFormat.FormatType.T20)
	t20.team_a = db.teams["int_ind_m"]
	t20.team_b = db.teams["int_aus_m"]
	MatchSimulator.simulate_full_match(t20, rng, CricketAI.Difficulty.PROFESSIONAL)
	t.eq(t20.phase, MatchState.Phase.COMPLETED, "Simulated T20 match completes cleanly")
	t.ok(t20.innings_list[0].total_runs >= 85, "Realistic T20 1st innings total (%d/%d)" % [t20.innings_list[0].total_runs, t20.innings_list[0].wickets])
	t.ok(t20.innings_list[0].wickets < 10 or t20.innings_list[1].wickets < 10, "At least one T20 innings avoids 10-wicket collapse")

static func _test_tournament_and_playoffs(t: TestAssert) -> void:
	var db := WorldDatabase.create_default_database()
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var team_ids: Array[String] = ["fr_mum", "fr_che", "fr_blr", "fr_kol"]
	var tourn := TournamentEngine.create_tournament("t_ipc", "Test IPC", MatchFormat.FormatType.FIVE_OVER, TournamentEngine.TournamentType.FRANCHISE_LEAGUE, team_ids, "fr_mum")
	t.eq(tourn.fixtures.size(), 12, "4-team double round robin generates 12 league fixtures")

	var guard := 0
	while tourn.champion_team_id == "" and guard < 40:
		var fx := tourn.get_next_unplayed_fixture()
		if fx.is_empty():
			break
		var m := MatchState.new()
		m.format = MatchFormat.create_preset(tourn.format_type)
		m.team_a = db.teams[fx["home_id"]]
		m.team_b = db.teams[fx["away_id"]]
		MatchSimulator.simulate_full_match(m, rng, CricketAI.Difficulty.PROFESSIONAL)
		tourn.record_match_result(fx["id"], m)
		guard += 1

	t.ok(tourn.champion_team_id != "", "Tournament crowned champion after playoffs (%s)" % tourn.champion_team_id)
	t.eq(tourn.season_history.size(), 1, "Season history logged")
	var tbl := tourn.get_sorted_table()
	t.eq(tbl.size(), 4, "Standings table has 4 teams")
	t.eq(int(tbl[0]["played"]), 6, "Each team played 6 league games")

static func _test_auction_budgets_and_squads(t: TestAssert) -> void:
	var db := WorldDatabase.create_default_database()
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	var fteams: Array[TeamData] = [db.teams["fr_mum"], db.teams["fr_che"], db.teams["fr_blr"], db.teams["fr_kol"]]
	var auc := AuctionEngine.new()
	auc.setup_auction(fteams, "fr_mum", [], rng)
	t.ok(auc.auction_pool.size() > 20, "Auction pool populated with released players")
	t.ok(auc.place_user_bid(), "User can place valid bid within purse")
	auc.auto_complete_remaining(rng)
	t.ok(auc.is_finished, "Auction finished cleanly")
	for tid in auc.franchises:
		var f: Dictionary = auc.franchises[tid]
		t.ok(int(f["budget"]) >= 0, "Franchise %s budget non-negative (%d)" % [tid, int(f["budget"])])
		t.ok(int(f["overseas_count"]) <= AuctionEngine.MAX_OVERSEAS, "Overseas cap respected")

static func _test_career_progression(t: TestAssert) -> void:
	var c := CareerEngine.create_new_career(0, "Rohan Kapoor", "IND", PlayerData.Role.ALL_ROUNDER, PlayerData.Hand.RIGHT, PlayerData.BowlingStyle.RIGHT_ARM_FAST)
	t.eq(c.tier, CareerEngine.Tier.DOMESTIC, "Career starts in Domestic circuit")
	var sp_before := c.skill_points
	t.ok(c.train_attribute("batting_technique"), "Training consumes skill point and improves attribute")
	t.eq(c.skill_points, sp_before - 1, "Skill points decremented")
	for _i in range(6):
		c.record_match_performance(82, 48, 8, 4, true, 3, 24, 21)
		c.train_attribute("power")
		c.train_attribute("bowling_speed")
	t.ok(c.tier >= CareerEngine.Tier.FRANCHISE, "Strong domestic performances earn Franchise/International promotion")
	t.ok(c.milestones.size() >= 1, "Half-century milestone unlocked")

static func _test_local_storage_and_corruption_recovery(t: TestAssert) -> void:
	var key := "unit_test_storage"
	LocalStorageManager.delete_save(key)
	var v1 := {"manager": "Alpha", "coins": 500}
	var v2 := {"manager": "Beta", "coins": 900}
	t.ok(LocalStorageManager.save_atomic(key, v1)["ok"], "First atomic save succeeds")
	t.ok(LocalStorageManager.save_atomic(key, v2)["ok"], "Second atomic save creates .bak of v1")

	var loaded := LocalStorageManager.load_with_recovery(key)
	t.ok(not loaded["recovered"], "Clean load does not trigger recovery")
	t.eq(loaded["data"]["manager"], "Beta", "Latest payload Beta loaded")

	# Corrupt primary JSON file to simulate power-loss corruption -> must recover v1 from .bak!
	var primary_path := LocalStorageManager._save_path(key)
	var f := FileAccess.open(primary_path, FileAccess.WRITE)
	f.store_string("{CORRUPTED_SAVE_BYTES")
	f.close()

	var rec := LocalStorageManager.load_with_recovery(key)
	t.ok(rec["recovered"], "Corruption detected and recovered automatically from .bak")
	t.eq(rec["data"]["manager"], "Alpha", "Backup payload Alpha restored seamlessly")
	LocalStorageManager.delete_save(key)

	# Verify backward-compatible migration merges new setting defaults onto legacy v1.0 settings
	var skey := "unit_test_legacy_settings"
	LocalStorageManager.delete_save(skey)
	LocalStorageManager.save_atomic(skey, {"graphics_preset": 1, "master_volume": 0.42})
	var srec := LocalStorageManager.load_with_recovery(skey, LocalStorageManager.default_settings())
	t.eq(int(srec["data"]["graphics_preset"]), 1, "Legacy graphics_preset value preserved on upgrade")
	t.eq(str(srec["data"]["camera_preset"]), "BAT_FRONT_FACING", "New camera_preset default injected during upgrade")
	t.eq(str(srec["data"]["control_preset"]), "ADVANCED", "New control_preset default injected during upgrade")
	LocalStorageManager.delete_save(skey)

static func _test_fielding_powerplay_cap(t: TestAssert) -> void:
	var raw := FieldEngine.get_preset_positions("DEATH_PROTECT", PlayerData.Hand.RIGHT, 65.0)
	t.ok(FieldEngine.count_outside_circle(raw) > 2, "Death field has >2 outside 30-yard circle before cap")
	var capped := FieldEngine.enforce_powerplay_cap(raw, 2)
	t.ok(FieldEngine.count_outside_circle(capped) <= 2, "Powerplay enforcer limits outside-circle fielders to <= 2")
