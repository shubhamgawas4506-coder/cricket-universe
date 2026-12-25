class_name TournamentEngine
extends RefCounted

enum TournamentType { ROUND_ROBIN, FRANCHISE_LEAGUE, KNOCKOUT }

var tournament_id: String = ""
var name: String = "Cricket Championship"
var format_type: int = MatchFormat.FormatType.T20
var tournament_type: int = TournamentType.FRANCHISE_LEAGUE
var user_team_id: String = ""
var team_ids: Array[String] = []
var fixtures: Array[Dictionary] = [] # {id, round, stage, home_id, away_id, played, winner_id, result_text, match_summary}
var standings: Dictionary = {} # team_id -> {played, won, lost, tied, nr, pts, runs_for, overs_for, runs_against, overs_against, nrr}
var champion_team_id: String = ""
var season_number: int = 1
var season_history: Array[Dictionary] = []

static func create_tournament(p_id: String, p_name: String, p_format: int, p_type: int, p_team_ids: Array[String], p_user_team: String) -> TournamentEngine:
	var t := TournamentEngine.new()
	t.tournament_id = p_id
	t.name = p_name
	t.format_type = p_format
	t.tournament_type = p_type
	t.team_ids = p_team_ids.duplicate()
	t.user_team_id = p_user_team
	t.reset_standings()
	t.generate_schedule()
	return t

func reset_standings() -> void:
	standings.clear()
	for tid in team_ids:
		standings[tid] = {
			"team_id": tid,
			"played": 0,
			"won": 0,
			"lost": 0,
			"tied": 0,
			"pts": 0,
			"runs_for": 0,
			"overs_for": 0.0,
			"runs_against": 0,
			"overs_against": 0.0,
			"nrr": 0.0
		}

func generate_schedule() -> void:
	fixtures.clear()
	champion_team_id = ""
	var n := team_ids.size()
	if n < 2:
		return

	if tournament_type == TournamentType.KNOCKOUT:
		var round_idx := 1
		for i in range(0, n - 1, 2):
			fixtures.append(_make_fixture(round_idx, "QUARTERFINAL" if n > 4 else "SEMIFINAL", team_ids[i], team_ids[i + 1]))
		return

	# Round-robin circle algorithm
	var list: Array[String] = team_ids.duplicate()
	if list.size() % 2 == 1:
		list.append("BYE")
	var m := list.size()
	var num_rounds := m - 1
	var cycles := 2 if tournament_type == TournamentType.FRANCHISE_LEAGUE and n <= 8 else 1
	var round_counter := 1

	for _cycle in range(cycles):
		for r in range(num_rounds):
			for i in range(m / 2):
				var a: String = list[i]
				var b: String = list[m - 1 - i]
				if a != "BYE" and b != "BYE":
					var home: String = a if (_cycle == 0) else b
					var away: String = b if (_cycle == 0) else a
					fixtures.append(_make_fixture(round_counter, "LEAGUE", home, away))
			round_counter += 1
			var last: String = list.pop_back()
			list.insert(1, last)

func _make_fixture(p_round: int, p_stage: String, p_home: String, p_away: String) -> Dictionary:
	return {
		"id": "fx_%d_%s_%s_%d" % [p_round, p_home, p_away, fixtures.size() + 1],
		"round": p_round,
		"stage": p_stage,
		"home_id": p_home,
		"away_id": p_away,
		"played": false,
		"winner_id": "",
		"result_text": ""
	}

func get_next_unplayed_fixture() -> Dictionary:
	for f in fixtures:
		if not bool(f["played"]):
			return f
	return {}

func record_match_result(fixture_id: String, match_state: MatchState) -> void:
	var target_fx: Dictionary = {}
	for f in fixtures:
		if f["id"] == fixture_id:
			target_fx = f
			break
	if target_fx.is_empty() or bool(target_fx["played"]):
		return

	target_fx["played"] = true
	target_fx["winner_id"] = match_state.winner_team_id
	target_fx["result_text"] = match_state.result_text

	if target_fx["stage"] == "LEAGUE":
		for tid in [target_fx["home_id"], target_fx["away_id"]]:
			var st: Dictionary = standings[tid]
			st["played"] = int(st["played"]) + 1
			if match_state.winner_team_id == tid:
				st["won"] = int(st["won"]) + 1
				st["pts"] = int(st["pts"]) + 2
			elif match_state.is_tie or match_state.is_draw or match_state.winner_team_id == "":
				st["tied"] = int(st["tied"]) + 1
				st["pts"] = int(st["pts"]) + 1
			else:
				st["lost"] = int(st["lost"]) + 1

			var nrr_parts := match_state.get_team_completed_innings_runs_and_overs(tid)
			st["runs_for"] = int(st["runs_for"]) + int(nrr_parts["runs_scored"])
			st["overs_for"] = float(st["overs_for"]) + float(nrr_parts["overs_faced"])
			st["runs_against"] = int(st["runs_against"]) + int(nrr_parts["runs_conceded"])
			st["overs_against"] = float(st["overs_against"]) + float(nrr_parts["overs_bowled"])
			if float(st["overs_for"]) > 0.0 and float(st["overs_against"]) > 0.0:
				st["nrr"] = (float(st["runs_for"]) / float(st["overs_for"])) - (float(st["runs_against"]) / float(st["overs_against"]))

	_check_playoff_progression(target_fx)

func _check_playoff_progression(last_fx: Dictionary) -> void:
	# Check if all current unplayed fixtures are done
	for f in fixtures:
		if not bool(f["played"]):
			return

	var stage := str(last_fx["stage"])
	if stage == "LEAGUE":
		var table := get_sorted_table()
		if tournament_type == TournamentType.FRANCHISE_LEAGUE and table.size() >= 4:
			# IPL-style Playoffs: Q1 (#1 vs #2) & Eliminator (#3 vs #4)
			var r_next := int(last_fx["round"]) + 1
			fixtures.append(_make_fixture(r_next, "QUALIFIER_1", table[0]["team_id"], table[1]["team_id"]))
			fixtures.append(_make_fixture(r_next, "ELIMINATOR", table[2]["team_id"], table[3]["team_id"]))
		elif table.size() >= 2:
			if tournament_type == TournamentType.ROUND_ROBIN and table.size() >= 4:
				var r_next := int(last_fx["round"]) + 1
				fixtures.append(_make_fixture(r_next, "SEMIFINAL", table[0]["team_id"], table[3]["team_id"]))
				fixtures.append(_make_fixture(r_next, "SEMIFINAL", table[1]["team_id"], table[2]["team_id"]))
			else:
				_finalize_champion(table[0]["team_id"])
	elif stage == "ELIMINATOR" or stage == "QUALIFIER_1":
		var q1 := _find_stage_fixture("QUALIFIER_1")
		var elim := _find_stage_fixture("ELIMINATOR")
		if not q1.is_empty() and not elim.is_empty() and bool(q1["played"]) and bool(elim["played"]):
			var q1_loser: String = q1["away_id"] if q1["winner_id"] == q1["home_id"] else q1["home_id"]
			var elim_winner: String = elim["winner_id"]
			var r_next := int(last_fx["round"]) + 1
			fixtures.append(_make_fixture(r_next, "QUALIFIER_2", q1_loser, elim_winner))
	elif stage == "QUALIFIER_2":
		var q1 := _find_stage_fixture("QUALIFIER_1")
		var q2 := _find_stage_fixture("QUALIFIER_2")
		if not q1.is_empty() and not q2.is_empty() and bool(q2["played"]):
			var r_next := int(last_fx["round"]) + 1
			fixtures.append(_make_fixture(r_next, "FINAL", q1["winner_id"], q2["winner_id"]))
	elif stage == "QUARTERFINAL":
		var qfs := _find_all_stage("QUARTERFINAL")
		if qfs.size() >= 4:
			var r_next := int(last_fx["round"]) + 1
			fixtures.append(_make_fixture(r_next, "SEMIFINAL", qfs[0]["winner_id"], qfs[1]["winner_id"]))
			fixtures.append(_make_fixture(r_next, "SEMIFINAL", qfs[2]["winner_id"], qfs[3]["winner_id"]))
	elif stage == "SEMIFINAL":
		var sfs := _find_all_stage("SEMIFINAL")
		if sfs.size() >= 2:
			var r_next := int(last_fx["round"]) + 1
			fixtures.append(_make_fixture(r_next, "FINAL", sfs[0]["winner_id"], sfs[1]["winner_id"]))
	elif stage == "FINAL":
		_finalize_champion(last_fx["winner_id"])

func _finalize_champion(champ_id: String) -> void:
	champion_team_id = champ_id
	season_history.append({
		"season": season_number,
		"champion_id": champ_id,
		"tournament_name": name
	})

func _find_stage_fixture(stage_name: String) -> Dictionary:
	for f in fixtures:
		if f["stage"] == stage_name:
			return f
	return {}

func _find_all_stage(stage_name: String) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for f in fixtures:
		if f["stage"] == stage_name:
			res.append(f)
	return res

func get_sorted_table() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for tid in standings:
		arr.append(standings[tid])
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["pts"]) != int(b["pts"]):
			return int(a["pts"]) > int(b["pts"])
		if int(a["won"]) != int(b["won"]):
			return int(a["won"]) > int(b["won"])
		return float(a["nrr"]) > float(b["nrr"])
	)
	return arr

func to_dict() -> Dictionary:
	return {
		"tournament_id": tournament_id,
		"name": name,
		"format_type": format_type,
		"tournament_type": tournament_type,
		"user_team_id": user_team_id,
		"team_ids": team_ids.duplicate(),
		"fixtures": fixtures.duplicate(true),
		"standings": standings.duplicate(true),
		"champion_team_id": champion_team_id,
		"season_number": season_number,
		"season_history": season_history.duplicate(true)
	}

static func from_dict(d: Dictionary) -> TournamentEngine:
	var t := TournamentEngine.new()
	t.tournament_id = str(d.get("tournament_id", ""))
	t.name = str(d.get("name", "Tournament"))
	t.format_type = int(d.get("format_type", MatchFormat.FormatType.T20))
	t.tournament_type = int(d.get("tournament_type", TournamentType.FRANCHISE_LEAGUE))
	t.user_team_id = str(d.get("user_team_id", ""))
	for tid in d.get("team_ids", []):
		t.team_ids.append(str(tid))
	for f in d.get("fixtures", []):
		t.fixtures.append(f.duplicate(true))
	t.standings = d.get("standings", {}).duplicate(true)
	t.champion_team_id = str(d.get("champion_team_id", ""))
	t.season_number = int(d.get("season_number", 1))
	for sh in d.get("season_history", []):
		t.season_history.append(sh.duplicate(true))
	return t
