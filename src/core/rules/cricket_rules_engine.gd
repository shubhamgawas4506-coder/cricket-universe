class_name CricketRulesEngine
extends RefCounted

static func start_match(state: MatchState, toss_winner_id: String, elected_bat: bool) -> void:
	state.toss_winner_id = toss_winner_id
	state.toss_elected_bat = elected_bat
	state.innings_list.clear()
	state.super_over_innings.clear()
	state.is_super_over = false
	state.winner_team_id = ""
	state.result_text = ""
	state.is_tie = false
	state.is_draw = false

	var bat_first := state.team_a if ((toss_winner_id == state.team_a.id and elected_bat) or (toss_winner_id == state.team_b.id and not elected_bat)) else state.team_b
	var bowl_first := state.team_b if bat_first.id == state.team_a.id else state.team_a

	var inn1 := InningsState.new()
	inn1.setup(1, bat_first, bowl_first, -1)
	state.innings_list.append(inn1)
	state.current_innings_index = 0
	state.phase = MatchState.Phase.INNINGS_1
	state.ball_age_overs = 0.0

static func can_bowler_bowl(state: MatchState, bowler_id: String) -> bool:
	var inn := state.get_current_innings()
	if inn == null or bowler_id == "":
		return false
	if bowler_id == inn.last_over_bowler_id and inn.current_over_events.is_empty():
		return false
	if state.is_super_over:
		return true
	if state.format.max_balls_per_bowler > 0:
		var card: Dictionary = inn.bowling_card.get(bowler_id, {})
		if int(card.get("balls", 0)) >= state.format.max_balls_per_bowler:
			return false
	var bowl_team := state.get_bowling_team()
	if bowl_team != null and bowler_id == bowl_team.wicketkeeper_id:
		return false
	return true

static func get_available_bowlers(state: MatchState) -> Array[PlayerData]:
	var bowl_team := state.get_bowling_team()
	var result: Array[PlayerData] = []
	if bowl_team == null:
		return result
	for p in bowl_team.get_bowling_options():
		if can_bowler_bowl(state, p.id):
			result.append(p)
	if result.is_empty():
		for p in bowl_team.get_playing_xi():
			if can_bowler_bowl(state, p.id):
				result.append(p)
	return result

static func set_next_bowler(state: MatchState, bowler_id: String) -> bool:
	var inn := state.get_current_innings()
	if inn == null or not can_bowler_bowl(state, bowler_id):
		return false
	inn.current_bowler_id = bowler_id
	return true

static func apply_delivery(state: MatchState, event: DeliveryEvent) -> Dictionary:
	var inn := state.get_current_innings()
	if inn == null or inn.is_completed or state.phase == MatchState.Phase.COMPLETED:
		return {"error": "Innings or match already completed"}

	var striker_id := inn.get_striker_id()
	var non_striker_id := inn.get_non_striker_id()
	var bowler_id := inn.current_bowler_id
	var was_free_hit := inn.is_free_hit
	var legal := event.is_legal_delivery()

	# Enforce Laws of Cricket dismissal validity on Free Hit & No-Ball / Wide
	var effective_dismissal := event.dismissal_type
	if event.extra_type == DeliveryEvent.ExtraType.NO_BALL or was_free_hit:
		if effective_dismissal in [
			DeliveryEvent.DismissalType.BOWLED,
			DeliveryEvent.DismissalType.CAUGHT,
			DeliveryEvent.DismissalType.LBW,
			DeliveryEvent.DismissalType.STUMPED,
			DeliveryEvent.DismissalType.HIT_WICKET
		]:
			effective_dismissal = DeliveryEvent.DismissalType.NONE
	elif event.extra_type == DeliveryEvent.ExtraType.WIDE:
		if effective_dismissal in [
			DeliveryEvent.DismissalType.BOWLED,
			DeliveryEvent.DismissalType.CAUGHT,
			DeliveryEvent.DismissalType.LBW
		]:
			effective_dismissal = DeliveryEvent.DismissalType.NONE

	var total_runs := event.total_runs()
	var bowler_runs := event.runs_debited_to_bowler()

	inn.total_runs += total_runs
	inn.current_over_runs += total_runs

	match event.extra_type:
		DeliveryEvent.ExtraType.WIDE:
			inn.wides += 1 + event.extra_runs_completed + event.overthrow_runs
		DeliveryEvent.ExtraType.NO_BALL:
			inn.no_balls += 1
			if event.no_ball_sub_extra == DeliveryEvent.ExtraType.BYE:
				inn.byes += event.extra_runs_completed
			elif event.no_ball_sub_extra == DeliveryEvent.ExtraType.LEG_BYE:
				inn.leg_byes += event.extra_runs_completed
		DeliveryEvent.ExtraType.BYE:
			inn.byes += event.extra_runs_completed + event.overthrow_runs
		DeliveryEvent.ExtraType.LEG_BYE:
			inn.leg_byes += event.extra_runs_completed + event.overthrow_runs

	# Update Striker card
	if inn.batting_card.has(striker_id):
		var bat_card: Dictionary = inn.batting_card[striker_id]
		if event.extra_type != DeliveryEvent.ExtraType.WIDE:
			bat_card["balls"] = int(bat_card["balls"]) + 1
		if event.extra_type in [DeliveryEvent.ExtraType.NONE, DeliveryEvent.ExtraType.NO_BALL]:
			var bat_runs := event.runs_off_bat + (event.overthrow_runs if event.extra_type == DeliveryEvent.ExtraType.NONE else 0)
			bat_card["runs"] = int(bat_card["runs"]) + bat_runs
			if event.boundary_type == DeliveryEvent.BoundaryType.FOUR:
				bat_card["fours"] = int(bat_card["fours"]) + 1
			elif event.boundary_type == DeliveryEvent.BoundaryType.SIX:
				bat_card["sixes"] = int(bat_card["sixes"]) + 1

	# Update Bowler card
	if inn.bowling_card.has(bowler_id):
		var bowl_card: Dictionary = inn.bowling_card[bowler_id]
		if legal:
			bowl_card["balls"] = int(bowl_card["balls"]) + 1
		bowl_card["runs"] = int(bowl_card["runs"]) + bowler_runs
		if event.extra_type == DeliveryEvent.ExtraType.WIDE:
			bowl_card["wides"] = int(bowl_card["wides"]) + 1
		elif event.extra_type == DeliveryEvent.ExtraType.NO_BALL:
			bowl_card["no_balls"] = int(bowl_card["no_balls"]) + 1
		elif legal and total_runs == 0:
			bowl_card["dots"] = int(bowl_card["dots"]) + 1

	# Update Free Hit status for NEXT delivery
	if event.extra_type == DeliveryEvent.ExtraType.NO_BALL and state.format.free_hit_on_no_ball:
		inn.is_free_hit = true
	elif legal:
		inn.is_free_hit = false

	if legal:
		inn.legal_balls += 1
		state.ball_age_overs += 1.0 / float(state.format.balls_per_over)
		state.pitch_wear = minf(1.0, state.pitch_wear + 0.0012)

	# Determine physical run swaps BEFORE dismissal replacement
	var runs_for_strike_swap := total_runs
	if event.extra_type == DeliveryEvent.ExtraType.WIDE or event.extra_type == DeliveryEvent.ExtraType.NO_BALL:
		runs_for_strike_swap = event.runs_off_bat + event.extra_runs_completed + event.overthrow_runs
	if event.boundary_type == DeliveryEvent.BoundaryType.NONE and (runs_for_strike_swap % 2 == 1):
		inn.swap_strike()

	# Process Dismissal
	var wicket_fell := false
	if effective_dismissal != DeliveryEvent.DismissalType.NONE:
		wicket_fell = _process_dismissal(state, inn, event, effective_dismissal, striker_id, non_striker_id, bowler_id)

	var code := event.short_code()
	if effective_dismissal == DeliveryEvent.DismissalType.NONE and event.dismissal_type != DeliveryEvent.DismissalType.NONE:
		# Free-hit saved!
		code = "•" if total_runs == 0 else str(total_runs)
	inn.current_over_events.append(code)

	# Check Over Completion
	var over_completed := false
	var balls_per_ov := 6 if state.is_super_over else state.format.balls_per_over
	if legal and (inn.legal_balls % balls_per_ov == 0):
		over_completed = true
		var ov_num := inn.legal_balls / balls_per_ov
		if inn.current_over_runs == 0 and inn.bowling_card.has(bowler_id):
			inn.bowling_card[bowler_id]["maidens"] = int(inn.bowling_card[bowler_id]["maidens"]) + 1
		inn.over_history.append({
			"over_num": ov_num,
			"bowler_id": bowler_id,
			"runs": inn.current_over_runs,
			"wickets": inn.current_over_wickets,
			"balls": inn.current_over_events.duplicate()
		})
		inn.current_over_events.clear()
		inn.current_over_runs = 0
		inn.current_over_wickets = 0
		inn.last_over_bowler_id = bowler_id
		inn.swap_strike()

	# Check Innings & Match Completion
	var innings_ended := _check_innings_end(state, inn)
	if innings_ended:
		_advance_match_after_innings(state)

	return {
		"total_runs": total_runs,
		"wicket_fell": wicket_fell,
		"over_completed": over_completed,
		"innings_ended": innings_ended,
		"match_ended": state.phase == MatchState.Phase.COMPLETED,
		"short_code": code,
		"was_free_hit": was_free_hit
	}

static func _process_dismissal(state: MatchState, inn: InningsState, event: DeliveryEvent, dtype: int, striker_id: String, non_striker_id: String, bowler_id: String) -> bool:
	var out_is_non_striker := (dtype == DeliveryEvent.DismissalType.RUN_OUT and event.dismissed_batter_is_non_striker)
	var out_id := non_striker_id if out_is_non_striker else striker_id
	var out_slot_is_striker := (out_id == inn.get_striker_id())

	var bowl_team := state.get_bowling_team()
	var bowler_name := ""
	var fielder_name := ""
	if bowl_team != null:
		var bp := bowl_team.get_player(bowler_id)
		if bp != null:
			bowler_name = bp.short_name
		var fp := bowl_team.get_player(event.fielder_id)
		if fp != null:
			fielder_name = fp.short_name

	var d_text := ""
	match dtype:
		DeliveryEvent.DismissalType.BOWLED:
			d_text = "b %s" % bowler_name
		DeliveryEvent.DismissalType.CAUGHT:
			if event.fielder_id == bowler_id:
				d_text = "c & b %s" % bowler_name
			else:
				d_text = "c %s b %s" % [fielder_name, bowler_name]
		DeliveryEvent.DismissalType.LBW:
			d_text = "lbw b %s" % bowler_name
		DeliveryEvent.DismissalType.STUMPED:
			d_text = "st %s b %s" % [fielder_name if fielder_name != "" else "WK", bowler_name]
		DeliveryEvent.DismissalType.HIT_WICKET:
			d_text = "hit wicket b %s" % bowler_name
		DeliveryEvent.DismissalType.RUN_OUT:
			d_text = "run out (%s)" % (fielder_name if fielder_name != "" else "Fielder")
		DeliveryEvent.DismissalType.RETIRED_OUT:
			d_text = "retired out"
		DeliveryEvent.DismissalType.RETIRED_HURT:
			d_text = "retired hurt"

	if inn.batting_card.has(out_id):
		var card: Dictionary = inn.batting_card[out_id]
		if dtype == DeliveryEvent.DismissalType.RETIRED_HURT:
			card["retired_hurt"] = true
			card["dismissal_text"] = d_text
		else:
			card["out"] = true
			card["dismissal_text"] = d_text
			card["bowler_id"] = bowler_id
			card["fielder_id"] = event.fielder_id

	if dtype == DeliveryEvent.DismissalType.RETIRED_HURT:
		return false

	inn.wickets += 1
	inn.current_over_wickets += 1

	# Bowler credit (not for Run Out or Retired Out)
	if dtype in [
		DeliveryEvent.DismissalType.BOWLED,
		DeliveryEvent.DismissalType.CAUGHT,
		DeliveryEvent.DismissalType.LBW,
		DeliveryEvent.DismissalType.STUMPED,
		DeliveryEvent.DismissalType.HIT_WICKET
	]:
		if inn.bowling_card.has(bowler_id):
			inn.bowling_card[bowler_id]["wickets"] = int(inn.bowling_card[bowler_id]["wickets"]) + 1

	var overs_str := state.format.format_overs(inn.legal_balls)
	inn.fall_of_wickets.append({
		"wicket_num": inn.wickets,
		"runs": inn.total_runs,
		"overs": overs_str,
		"batter_id": out_id,
		"dismissal": d_text
	})

	var max_wickets := 2 if state.is_super_over else maxi(1, inn.batting_order_ids.size() - 1)
	if inn.wickets < max_wickets and inn.next_batter_index < inn.batting_order_ids.size():
		var new_idx := inn.next_batter_index
		inn.next_batter_index += 1
		var new_id := inn.batting_order_ids[new_idx]
		if inn.batting_card.has(new_id):
			inn.batting_card[new_id]["batted"] = true
		# MCC Law 18.11: On Caught, incoming batter always takes strike (before end-of-over swap)
		if dtype == DeliveryEvent.DismissalType.CAUGHT:
			if out_slot_is_striker:
				inn.striker_index = new_idx
			else:
				# Non-striker was caught? Impossible, striker is caught, but just in case:
				inn.non_striker_index = inn.striker_index
				inn.striker_index = new_idx
		else:
			if out_slot_is_striker:
				inn.striker_index = new_idx
			else:
				inn.non_striker_index = new_idx

	return true

static func declare_innings(state: MatchState) -> bool:
	var inn := state.get_current_innings()
	if inn == null or inn.is_completed or not state.format.allow_declaration:
		return false
	inn.is_declared = true
	inn.is_completed = true
	_advance_match_after_innings(state)
	return true

static func can_enforce_follow_on(state: MatchState) -> bool:
	if state.format.max_innings_per_team != 2 or state.innings_list.size() != 2:
		return false
	var inn1 := state.innings_list[0]
	var inn2 := state.innings_list[1]
	if not inn1.is_completed or not inn2.is_completed:
		return false
	return (inn1.total_runs - inn2.total_runs) >= state.format.follow_on_lead

static func start_next_innings(state: MatchState, enforce_follow_on: bool = false) -> void:
	if state.is_super_over:
		if state.super_over_innings.size() == 1:
			var so1 := state.super_over_innings[0]
			var bat_team := state.get_team(so1.bowling_team_id)
			var bowl_team := state.get_team(so1.batting_team_id)
			var so2 := InningsState.new()
			so2.setup(2, bat_team, bowl_team, so1.total_runs + 1)
			state.super_over_innings.append(so2)
			state.phase = MatchState.Phase.SUPER_OVER_2
		return

	var n := state.innings_list.size()
	if state.format.max_innings_per_team == 1 and n == 1:
		var inn1 := state.innings_list[0]
		var bat2 := state.get_team(inn1.bowling_team_id)
		var bowl2 := state.get_team(inn1.batting_team_id)
		var inn2 := InningsState.new()
		inn2.setup(2, bat2, bowl2, inn1.total_runs + 1)
		state.innings_list.append(inn2)
		state.current_innings_index = 1
		state.phase = MatchState.Phase.INNINGS_2
		state.ball_age_overs = 0.0
	elif state.format.max_innings_per_team == 2:
		if n == 1:
			var inn1 := state.innings_list[0]
			var bat2 := state.get_team(inn1.bowling_team_id)
			var bowl2 := state.get_team(inn1.batting_team_id)
			var inn2 := InningsState.new()
			inn2.setup(2, bat2, bowl2, -1)
			state.innings_list.append(inn2)
			state.current_innings_index = 1
			state.phase = MatchState.Phase.INNINGS_2
			state.ball_age_overs = 0.0
		elif n == 2:
			var inn1 := state.innings_list[0]
			var inn2 := state.innings_list[1]
			var bat3: TeamData
			var bowl3: TeamData
			if enforce_follow_on and can_enforce_follow_on(state):
				state.follow_on_enforced = true
				bat3 = state.get_team(inn2.batting_team_id)
				bowl3 = state.get_team(inn1.batting_team_id)
			else:
				bat3 = state.get_team(inn1.batting_team_id)
				bowl3 = state.get_team(inn2.batting_team_id)
			var inn3 := InningsState.new()
			inn3.setup(3, bat3, bowl3, -1)
			state.innings_list.append(inn3)
			state.current_innings_index = 2
			state.phase = MatchState.Phase.INNINGS_3
			state.ball_age_overs = 0.0
		elif n == 3:
			var inn3 := state.innings_list[2]
			var bat4 := state.get_team(inn3.bowling_team_id)
			var bowl4 := state.get_team(inn3.batting_team_id)
			var bat4_total := state.get_team_total_runs(bat4.id)
			var bowl4_total := state.get_team_total_runs(bowl4.id)
			var target := (bowl4_total - bat4_total) + 1
			var inn4 := InningsState.new()
			inn4.setup(4, bat4, bowl4, target)
			state.innings_list.append(inn4)
			state.current_innings_index = 3
			state.phase = MatchState.Phase.INNINGS_4
			state.ball_age_overs = 0.0

static func _check_innings_end(state: MatchState, inn: InningsState) -> bool:
	var max_wickets := 2 if state.is_super_over else maxi(1, inn.batting_order_ids.size() - 1)
	if inn.wickets >= max_wickets:
		inn.is_completed = true
		return true
	if inn.target_runs > 0 and inn.total_runs >= inn.target_runs:
		inn.is_completed = true
		return true
	var max_balls := 6 if state.is_super_over else state.format.max_balls_per_innings
	if max_balls > 0 and inn.legal_balls >= max_balls:
		inn.is_completed = true
		return true
	return false

static func _advance_match_after_innings(state: MatchState) -> void:
	if state.is_super_over:
		if state.super_over_innings.size() == 1:
			start_next_innings(state, false)
			return
		var so1 := state.super_over_innings[0]
		var so2 := state.super_over_innings[1]
		if so2.total_runs > so1.total_runs:
			state.winner_team_id = so2.batting_team_id
			var w_team := state.get_team(state.winner_team_id)
			state.result_text = "%s won via Super Over" % (w_team.name if w_team else state.winner_team_id)
		elif so1.total_runs > so2.total_runs:
			state.winner_team_id = so1.batting_team_id
			var w_team := state.get_team(state.winner_team_id)
			state.result_text = "%s won via Super Over" % (w_team.name if w_team else state.winner_team_id)
		else:
			# Tied Super Over -> start another Super Over or declare tie
			state.is_tie = true
			state.result_text = "Match Tied (Super Over Tied)"
		state.phase = MatchState.Phase.COMPLETED
		_assign_player_of_match(state)
		return

	if state.format.max_innings_per_team == 1:
		if state.innings_list.size() == 1:
			state.phase = MatchState.Phase.INNINGS_BREAK
		else:
			var inn1 := state.innings_list[0]
			var inn2 := state.innings_list[1]
			if inn2.total_runs >= inn2.target_runs:
				state.winner_team_id = inn2.batting_team_id
				var wkts_left := (inn2.batting_order_ids.size() - 1) - inn2.wickets
				var w_team := state.get_team(state.winner_team_id)
				state.result_text = "%s won by %d wicket%s" % [w_team.name if w_team else "Team", wkts_left, "" if wkts_left == 1 else "s"]
				state.phase = MatchState.Phase.COMPLETED
				_assign_player_of_match(state)
			elif inn1.total_runs > inn2.total_runs:
				state.winner_team_id = inn1.batting_team_id
				var margin := inn1.total_runs - inn2.total_runs
				var w_team := state.get_team(state.winner_team_id)
				state.result_text = "%s won by %d run%s" % [w_team.name if w_team else "Team", margin, "" if margin == 1 else "s"]
				state.phase = MatchState.Phase.COMPLETED
				_assign_player_of_match(state)
			else:
				if state.format.allow_super_over:
					state.is_super_over = true
					var so1 := InningsState.new()
					# In Super Over, team batting second in main match bats first
					var bat_so1 := state.get_team(inn2.batting_team_id)
					var bowl_so1 := state.get_team(inn2.bowling_team_id)
					so1.setup(1, bat_so1, bowl_so1, -1)
					state.super_over_innings.append(so1)
					state.phase = MatchState.Phase.SUPER_OVER_1
				else:
					state.is_tie = true
					state.result_text = "Match Tied"
					state.phase = MatchState.Phase.COMPLETED
					_assign_player_of_match(state)
	else:
		# Test Match (2 innings per side)
		var n := state.innings_list.size()
		if n < 3:
			state.phase = MatchState.Phase.INNINGS_BREAK
		elif n == 3:
			var inn3 := state.innings_list[2]
			var t_bat3 := state.get_team_total_runs(inn3.batting_team_id)
			var t_bowl3 := state.get_team_total_runs(inn3.bowling_team_id)
			if state.get_team_innings_count(inn3.batting_team_id) == 2 and t_bat3 < t_bowl3:
				# Innings defeat!
				state.winner_team_id = inn3.bowling_team_id
				var w_team := state.get_team(state.winner_team_id)
				var margin := t_bowl3 - t_bat3
				state.result_text = "%s won by an innings and %d run%s" % [w_team.name if w_team else "Team", margin, "" if margin == 1 else "s"]
				state.phase = MatchState.Phase.COMPLETED
				_assign_player_of_match(state)
			else:
				state.phase = MatchState.Phase.INNINGS_BREAK
		elif n == 4:
			var inn4 := state.innings_list[3]
			var t_bat4 := state.get_team_total_runs(inn4.batting_team_id)
			var t_bowl4 := state.get_team_total_runs(inn4.bowling_team_id)
			if t_bat4 > t_bowl4:
				state.winner_team_id = inn4.batting_team_id
				var wkts_left := (inn4.batting_order_ids.size() - 1) - inn4.wickets
				var w_team := state.get_team(state.winner_team_id)
				state.result_text = "%s won by %d wicket%s" % [w_team.name if w_team else "Team", wkts_left, "" if wkts_left == 1 else "s"]
			elif t_bowl4 > t_bat4:
				if inn4.is_all_out():
					state.winner_team_id = inn4.bowling_team_id
					var margin := t_bowl4 - t_bat4
					var w_team := state.get_team(state.winner_team_id)
					state.result_text = "%s won by %d run%s" % [w_team.name if w_team else "Team", margin, "" if margin == 1 else "s"]
				else:
					state.is_draw = true
					state.result_text = "Match Drawn"
			else:
				if inn4.is_all_out():
					state.is_tie = true
					state.result_text = "Test Match Tied"
				else:
					state.is_draw = true
					state.result_text = "Match Drawn"
			state.phase = MatchState.Phase.COMPLETED
			_assign_player_of_match(state)

static func end_test_match_as_draw(state: MatchState) -> void:
	state.is_draw = true
	state.result_text = "Match Drawn (Time Expired)"
	state.phase = MatchState.Phase.COMPLETED
	_assign_player_of_match(state)

static func _assign_player_of_match(state: MatchState) -> void:
	var scores: Dictionary = {}
	for inn in state.innings_list:
		var win_bonus := 1.25 if inn.batting_team_id == state.winner_team_id else 1.0
		for pid in inn.batting_card:
			var bc: Dictionary = inn.batting_card[pid]
			var val := float(bc.get("runs", 0)) * 1.1 + (15.0 if int(bc.get("runs", 0)) >= 50 else 0.0)
			scores[pid] = float(scores.get(pid, 0.0)) + val * win_bonus
		var bowl_bonus := 1.25 if inn.bowling_team_id == state.winner_team_id else 1.0
		for pid in inn.bowling_card:
			var bwc: Dictionary = inn.bowling_card[pid]
			var w := int(bwc.get("wickets", 0))
			var val := float(w) * 24.0 + float(bwc.get("maidens", 0)) * 6.0
			scores[pid] = float(scores.get(pid, 0.0)) + val * bowl_bonus
	var best_id := ""
	var best_score := -1.0
	for pid in scores:
		if float(scores[pid]) > best_score:
			best_score = float(scores[pid])
			best_id = str(pid)
	state.player_of_match_id = best_id

static func calculate_team_nrr(matches: Array[MatchState], team_id: String) -> float:
	var total_runs_for := 0
	var total_overs_for := 0.0
	var total_runs_against := 0
	var total_overs_against := 0.0
	for m in matches:
		if m.team_a.id != team_id and m.team_b.id != team_id:
			continue
		var stats := m.get_team_completed_innings_runs_and_overs(team_id)
		total_runs_for += int(stats["runs_scored"])
		total_overs_for += float(stats["overs_faced"])
		total_runs_against += int(stats["runs_conceded"])
		total_overs_against += float(stats["overs_bowled"])
	if total_overs_for <= 0.0 or total_overs_against <= 0.0:
		return 0.0
	return (float(total_runs_for) / total_overs_for) - (float(total_runs_against) / total_overs_against)
