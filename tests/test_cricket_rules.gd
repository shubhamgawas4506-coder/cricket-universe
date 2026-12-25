class_name TestCricketRules
extends RefCounted

static func _make_team(tid: String, code: String) -> TeamData:
	var t := TeamData.new()
	t.id = tid
	t.name = "Team " + code
	t.short_code = code
	for i in range(11):
		var p := PlayerData.new()
		p.id = "%s_p%d" % [tid, i]
		p.full_name = "%s Player %d" % [code, i + 1]
		p.short_name = "%s P%d" % [code, i + 1]
		if i < 5:
			p.role = PlayerData.Role.BATTER
		elif i == 5:
			p.role = PlayerData.Role.WICKETKEEPER
			p.wicketkeeping = 85
		elif i == 6:
			p.role = PlayerData.Role.ALL_ROUNDER
			p.bowling_style = PlayerData.BowlingStyle.RIGHT_ARM_MEDIUM
			p.bowling_speed = 70
		else:
			p.role = PlayerData.Role.BOWLER
			p.bowling_style = PlayerData.BowlingStyle.RIGHT_ARM_FAST if i % 2 == 0 else PlayerData.BowlingStyle.RIGHT_ARM_OFF_SPIN
			p.bowling_speed = 80
		t.squad.append(p)
		t.playing_xi_ids.append(p.id)
	t.captain_id = t.playing_xi_ids[0]
	t.wicketkeeper_id = t.playing_xi_ids[5]
	return t

static func run(t: TestAssert) -> void:
	_test_basic_scoring_and_strike_rotation(t)
	_test_extras_and_free_hit_rules(t)
	_test_dismissals_and_bowler_quotas(t)
	_test_five_over_chase_and_super_over(t)
	_test_test_match_follow_on_and_declaration(t)
	_test_hundred_format_and_icc_nrr(t)

static func _test_basic_scoring_and_strike_rotation(t: TestAssert) -> void:
	var state := MatchState.new()
	state.format = MatchFormat.create_preset(MatchFormat.FormatType.FIVE_OVER)
	state.team_a = _make_team("ind", "IND")
	state.team_b = _make_team("aus", "AUS")
	CricketRulesEngine.start_match(state, "ind", true)
	var inn := state.get_current_innings()
	t.eq(inn.get_striker_id(), "ind_p0", "Initial striker is opener 1")
	t.eq(inn.get_non_striker_id(), "ind_p1", "Initial non-striker is opener 2")

	# Ball 1: single -> strike swaps
	var ev := DeliveryEvent.new()
	ev.runs_off_bat = 1
	CricketRulesEngine.apply_delivery(state, ev)
	t.eq(inn.total_runs, 1, "Score 1 after single")
	t.eq(inn.get_striker_id(), "ind_p1", "Striker rotated after odd run")

	# Ball 2: four -> strike stays
	ev = DeliveryEvent.new()
	ev.runs_off_bat = 4
	ev.boundary_type = DeliveryEvent.BoundaryType.FOUR
	CricketRulesEngine.apply_delivery(state, ev)
	t.eq(inn.total_runs, 5, "Score 5 after four")
	t.eq(inn.get_striker_id(), "ind_p1", "Striker stays after boundary 4")

	# Balls 3-5: dots
	for _i in range(3):
		CricketRulesEngine.apply_delivery(state, DeliveryEvent.new())
	# Ball 6: 1 run on final ball of over -> odd run swaps AND end-of-over swaps back!
	ev = DeliveryEvent.new()
	ev.runs_off_bat = 1
	var res := CricketRulesEngine.apply_delivery(state, ev)
	t.ok(res["over_completed"], "Over completed after 6 legal balls")
	t.eq(inn.get_striker_id(), "ind_p1", "Batter running 1 on 6th ball retains strike")
	t.eq(inn.legal_balls, 6, "6 legal balls recorded")
	t.eq(inn.over_history.size(), 1, "Over history recorded")

static func _test_extras_and_free_hit_rules(t: TestAssert) -> void:
	var state := MatchState.new()
	state.format = MatchFormat.create_preset(MatchFormat.FormatType.T20)
	state.team_a = _make_team("a", "TMA")
	state.team_b = _make_team("b", "TMB")
	CricketRulesEngine.start_match(state, "a", true)
	var inn := state.get_current_innings()
	var bowler := inn.current_bowler_id

	# Wide + 1 extra run
	var ev := DeliveryEvent.new()
	ev.extra_type = DeliveryEvent.ExtraType.WIDE
	ev.extra_runs_completed = 1
	CricketRulesEngine.apply_delivery(state, ev)
	t.eq(inn.total_runs, 2, "Wide + 1 run = 2 runs")
	t.eq(inn.wides, 2, "2 wides logged")
	t.eq(inn.legal_balls, 0, "Wide does not count as legal ball")
	t.eq(inn.get_striker_id(), "a_p1", "1 run completed on wide swaps strike")
	t.eq(int(inn.bowling_card[bowler]["runs"]), 2, "Bowler charged 2 runs for wide+1")

	# No-Ball + 4 off bat -> triggers free hit!
	ev = DeliveryEvent.new()
	ev.extra_type = DeliveryEvent.ExtraType.NO_BALL
	ev.runs_off_bat = 4
	ev.boundary_type = DeliveryEvent.BoundaryType.FOUR
	ev.dismissal_type = DeliveryEvent.DismissalType.CAUGHT # Cannot be caught off no-ball!
	CricketRulesEngine.apply_delivery(state, ev)
	t.eq(inn.total_runs, 7, "1 nb + 4 bat = 5 added -> 7 total")
	t.eq(inn.wickets, 0, "Cannot be caught off no-ball")
	t.ok(inn.is_free_hit, "Free hit active after no-ball")
	t.eq(inn.legal_balls, 0, "Still 0 legal balls")

	# Free Hit delivery: bowled must NOT dismiss batter!
	ev = DeliveryEvent.new()
	ev.dismissal_type = DeliveryEvent.DismissalType.BOWLED
	CricketRulesEngine.apply_delivery(state, ev)
	t.eq(inn.wickets, 0, "Free hit protects batter from Bowled")
	t.ok(not inn.is_free_hit, "Free hit cleared after legal ball")
	t.eq(inn.legal_balls, 1, "1 legal ball")

	# Another No-Ball then Run Out on Free Hit -> Run Out IS valid!
	ev = DeliveryEvent.new()
	ev.extra_type = DeliveryEvent.ExtraType.NO_BALL
	CricketRulesEngine.apply_delivery(state, ev)
	t.ok(inn.is_free_hit, "Second free hit armed")

	ev = DeliveryEvent.new()
	ev.runs_off_bat = 1
	ev.dismissal_type = DeliveryEvent.DismissalType.RUN_OUT
	ev.dismissed_batter_is_non_striker = true
	ev.fielder_id = "b_p7"
	CricketRulesEngine.apply_delivery(state, ev)
	t.eq(inn.wickets, 1, "Run Out IS valid on Free Hit")

	# Bye does NOT debit bowler
	var bowler_runs_before := int(inn.bowling_card[bowler]["runs"])
	ev = DeliveryEvent.new()
	ev.extra_type = DeliveryEvent.ExtraType.BYE
	ev.extra_runs_completed = 2
	CricketRulesEngine.apply_delivery(state, ev)
	t.eq(inn.byes, 2, "2 byes recorded")
	t.eq(int(inn.bowling_card[bowler]["runs"]), bowler_runs_before, "Byes do not debit bowler")

static func _test_dismissals_and_bowler_quotas(t: TestAssert) -> void:
	var state := MatchState.new()
	state.format = MatchFormat.create_preset(MatchFormat.FormatType.FIVE_OVER)
	state.team_a = _make_team("a", "TMA")
	state.team_b = _make_team("b", "TMB")
	CricketRulesEngine.start_match(state, "a", true)
	var inn := state.get_current_innings()
	var b1 := inn.current_bowler_id
	t.ok(not CricketRulesEngine.can_bowler_bowl(state, "b_p5"), "Wicketkeeper cannot bowl")

	# Maiden over with 1 caught wicket (batter crosses -> new batter STILL on strike under Law 18.11)
	for i in range(6):
		var ev := DeliveryEvent.new()
		if i == 2:
			ev.dismissal_type = DeliveryEvent.DismissalType.CAUGHT
			ev.batters_crossed = true
			ev.fielder_id = "b_p0"
		CricketRulesEngine.apply_delivery(state, ev)
	t.eq(int(inn.bowling_card[b1]["maidens"]), 1, "Maiden over credited")
	t.eq(int(inn.bowling_card[b1]["wickets"]), 1, "Wicket credited to bowler")
	t.ok(not CricketRulesEngine.can_bowler_bowl(state, b1), "Bowler cannot bowl consecutive overs")

	# Complete b1's 2nd over later -> quota reached (2 overs max in 5-over preset)
	var avail := CricketRulesEngine.get_available_bowlers(state)
	var b2 := avail[0].id
	CricketRulesEngine.set_next_bowler(state, b2)
	for _i in range(6):
		CricketRulesEngine.apply_delivery(state, DeliveryEvent.new())
	t.ok(CricketRulesEngine.can_bowler_bowl(state, b1), "Bowler b1 eligible after 1 over gap")
	CricketRulesEngine.set_next_bowler(state, b1)
	for _i in range(6):
		CricketRulesEngine.apply_delivery(state, DeliveryEvent.new())
	# Over 4 uses b2
	CricketRulesEngine.set_next_bowler(state, b2)
	for _i in range(6):
		CricketRulesEngine.apply_delivery(state, DeliveryEvent.new())
	t.ok(not CricketRulesEngine.can_bowler_bowl(state, b1), "Bowler b1 reached 2-over quota in 5-over match")

static func _test_five_over_chase_and_super_over(t: TestAssert) -> void:
	var state := MatchState.new()
	state.format = MatchFormat.create_preset(MatchFormat.FormatType.FIVE_OVER)
	state.team_a = _make_team("a", "TMA")
	state.team_b = _make_team("b", "TMB")
	CricketRulesEngine.start_match(state, "a", true)

	# Innings 1: score 30 runs in 5 overs
	for i in range(30):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 1
		CricketRulesEngine.apply_delivery(state, ev)
		if i % 6 == 5 and state.phase == MatchState.Phase.INNINGS_1:
			var avail := CricketRulesEngine.get_available_bowlers(state)
			CricketRulesEngine.set_next_bowler(state, avail[0].id)
	t.eq(state.phase, MatchState.Phase.INNINGS_BREAK, "Match reaches innings break after 5 overs")
	t.eq(state.innings_list[0].total_runs, 30, "Innings 1 total is 30")

	# Innings 2: tie on exactly 30 runs -> triggers Super Over!
	CricketRulesEngine.start_next_innings(state)
	t.eq(state.phase, MatchState.Phase.INNINGS_2, "Innings 2 started")
	t.eq(state.innings_list[1].target_runs, 31, "Target is 31")
	for i in range(30):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 1
		CricketRulesEngine.apply_delivery(state, ev)
		if i % 6 == 5 and state.phase == MatchState.Phase.INNINGS_2:
			var avail := CricketRulesEngine.get_available_bowlers(state)
			CricketRulesEngine.set_next_bowler(state, avail[0].id)
	t.ok(state.is_super_over, "Tied 5-over match triggers Super Over")
	t.eq(state.phase, MatchState.Phase.SUPER_OVER_1, "In Super Over 1")

	# Super over 1: score 10 runs
	for _i in range(6):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 2 if _i < 5 else 0
		CricketRulesEngine.apply_delivery(state, ev)
	t.eq(state.phase, MatchState.Phase.SUPER_OVER_2, "Super Over 2 started")
	# Super over 2: hit two sixes to win!
	for _i in range(2):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 6
		ev.boundary_type = DeliveryEvent.BoundaryType.SIX
		CricketRulesEngine.apply_delivery(state, ev)
	t.eq(state.phase, MatchState.Phase.COMPLETED, "Super over chase completes match")
	t.eq(state.winner_team_id, "a", "Team A won Super Over chase")

static func _test_test_match_follow_on_and_declaration(t: TestAssert) -> void:
	var state := MatchState.new()
	state.format = MatchFormat.create_preset(MatchFormat.FormatType.TEST)
	state.team_a = _make_team("a", "IND")
	state.team_b = _make_team("b", "ENG")
	CricketRulesEngine.start_match(state, "a", true)

	# Inn 1: score 300 and declare
	for _i in range(50):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 6
		ev.boundary_type = DeliveryEvent.BoundaryType.SIX
		CricketRulesEngine.apply_delivery(state, ev)
	t.ok(CricketRulesEngine.declare_innings(state), "Test declaration succeeded")
	t.eq(state.phase, MatchState.Phase.INNINGS_BREAK, "Break after declaration")

	# Inn 2: bowled out for 80 (lead = 220 >= 200 -> follow-on available!)
	CricketRulesEngine.start_next_innings(state)
	for i in range(10):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 4 if i < 10 else 0
		if i < 10:
			ev.runs_off_bat = 0
		ev.dismissal_type = DeliveryEvent.DismissalType.BOWLED
		CricketRulesEngine.apply_delivery(state, ev)
	t.ok(CricketRulesEngine.can_enforce_follow_on(state), "Follow-on eligible with 300 lead >= 200")

	CricketRulesEngine.start_next_innings(state, true)
	t.eq(state.phase, MatchState.Phase.INNINGS_3, "Innings 3 started")
	t.eq(state.innings_list[2].batting_team_id, "b", "Team B follows on")

	# Inn 3: bowled out for 120 -> Team A wins by an innings!
	for _i in range(20):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 6
		ev.boundary_type = DeliveryEvent.BoundaryType.SIX
		CricketRulesEngine.apply_delivery(state, ev)
	for _i in range(10):
		var ev := DeliveryEvent.new()
		ev.dismissal_type = DeliveryEvent.DismissalType.LBW
		CricketRulesEngine.apply_delivery(state, ev)
	t.eq(state.phase, MatchState.Phase.COMPLETED, "Innings victory ends Test match after 3 innings")
	t.eq(state.winner_team_id, "a", "Team A wins by innings")
	t.ok(state.result_text.contains("innings"), "Result mentions innings victory")

static func _test_hundred_format_and_icc_nrr(t: TestAssert) -> void:
	var hfmt := MatchFormat.create_preset(MatchFormat.FormatType.HUNDRED)
	t.eq(hfmt.balls_per_over, 5, "Hundred uses 5-ball sets")
	t.eq(hfmt.max_balls_per_innings, 100, "Hundred has 100 balls")
	t.eq(hfmt.format_overs(25), "25/100", "Hundred ball counter format")

	# ICC NRR test: Team A scores 100/4 in 10 overs; Team B bowled out for 60 in 6 overs (full 10 over quota applies!)
	var m := MatchState.new()
	m.format = MatchFormat.create_preset(MatchFormat.FormatType.T10)
	m.team_a = _make_team("a", "TMA")
	m.team_b = _make_team("b", "TMB")
	CricketRulesEngine.start_match(m, "a", true)
	# Team A scores 100 in 60 balls
	for i in range(60):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 2 if i < 40 else 1
		CricketRulesEngine.apply_delivery(m, ev)
		if i % 6 == 5 and m.phase == MatchState.Phase.INNINGS_1:
			CricketRulesEngine.set_next_bowler(m, CricketRulesEngine.get_available_bowlers(m)[0].id)
	CricketRulesEngine.start_next_innings(m)
	# Team B scores 60 then loses 10 wickets in 36 balls (6 overs)
	for _i in range(26):
		var ev := DeliveryEvent.new()
		ev.runs_off_bat = 2 if _i < 22 else 4
		CricketRulesEngine.apply_delivery(m, ev)
	for _i in range(10):
		var ev := DeliveryEvent.new()
		ev.dismissal_type = DeliveryEvent.DismissalType.BOWLED
		CricketRulesEngine.apply_delivery(m, ev)
	# NRR(A) = (100 / 10.0) - (60 / 10.0) = +4.0 (NOT 100/10 - 60/6 = 0!)
	var nrr_a := CricketRulesEngine.calculate_team_nrr([m], "a")
	t.near(nrr_a, 4.0, 0.01, "ICC NRR uses full over quota when opponent all out")
