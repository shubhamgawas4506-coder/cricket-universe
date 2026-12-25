class_name InningsState
extends RefCounted

var innings_number: int = 1
var batting_team_id: String = ""
var bowling_team_id: String = ""
var batting_order_ids: Array[String] = []
var bowling_squad_ids: Array[String] = []

var total_runs: int = 0
var wickets: int = 0
var legal_balls: int = 0
var wides: int = 0
var no_balls: int = 0
var byes: int = 0
var leg_byes: int = 0
var penalty_runs: int = 0

var striker_index: int = 0
var non_striker_index: int = 1
var next_batter_index: int = 2
var current_bowler_id: String = ""
var last_over_bowler_id: String = ""
var is_free_hit: bool = false
var is_completed: bool = false
var is_declared: bool = false
var target_runs: int = -1 # -1 if setting a target

# Batting card keyed by player_id
var batting_card: Dictionary = {}
# Bowling card keyed by player_id
var bowling_card: Dictionary = {}
# Fall of wickets: [{wicket_num, runs, overs_str, batter_id, dismissal_str}]
var fall_of_wickets: Array[Dictionary] = []
# Current over ball log (short codes)
var current_over_events: Array[String] = []
var over_history: Array[Dictionary] = [] # [{over_num, bowler_id, runs, wickets, balls: [String]}]
var current_over_runs: int = 0
var current_over_wickets: int = 0

func setup(p_innings_num: int, p_bat_team: TeamData, p_bowl_team: TeamData, p_target: int = -1) -> void:
	innings_number = p_innings_num
	batting_team_id = p_bat_team.id
	bowling_team_id = p_bowl_team.id
	target_runs = p_target
	batting_order_ids.clear()
	bowling_squad_ids.clear()
	batting_card.clear()
	bowling_card.clear()
	fall_of_wickets.clear()
	current_over_events.clear()
	over_history.clear()

	var bat_xi := p_bat_team.get_playing_xi()
	for p in bat_xi:
		batting_order_ids.append(p.id)
		batting_card[p.id] = {
			"player_id": p.id,
			"name": p.short_name,
			"runs": 0,
			"balls": 0,
			"fours": 0,
			"sixes": 0,
			"out": false,
			"retired_hurt": false,
			"dismissal_text": "not out",
			"bowler_id": "",
			"fielder_id": "",
			"batted": false
		}

	var bowl_xi := p_bowl_team.get_playing_xi()
	for p in bowl_xi:
		bowling_squad_ids.append(p.id)
		bowling_card[p.id] = {
			"player_id": p.id,
			"name": p.short_name,
			"balls": 0,
			"maidens": 0,
			"runs": 0,
			"wickets": 0,
			"wides": 0,
			"no_balls": 0,
			"dots": 0
		}

	striker_index = 0
	non_striker_index = 1
	next_batter_index = 2
	if batting_order_ids.size() >= 2:
		batting_card[batting_order_ids[0]]["batted"] = true
		batting_card[batting_order_ids[1]]["batted"] = true

	var bowlers := p_bowl_team.get_bowling_options()
	if not bowlers.is_empty():
		current_bowler_id = bowlers[0].id
	elif not bowling_squad_ids.is_empty():
		current_bowler_id = bowling_squad_ids[0]

func get_striker_id() -> String:
	if striker_index >= 0 and striker_index < batting_order_ids.size():
		return batting_order_ids[striker_index]
	return ""

func get_non_striker_id() -> String:
	if non_striker_index >= 0 and non_striker_index < batting_order_ids.size():
		return batting_order_ids[non_striker_index]
	return ""

func swap_strike() -> void:
	var tmp := striker_index
	striker_index = non_striker_index
	non_striker_index = tmp

func total_extras() -> int:
	return wides + no_balls + byes + leg_byes + penalty_runs

func get_run_rate(balls_per_over: int = 6) -> float:
	if legal_balls <= 0:
		return 0.0
	return float(total_runs) * float(balls_per_over) / float(legal_balls)

func get_required_run_rate(format: MatchFormat) -> float:
	if target_runs < 0 or format.max_balls_per_innings <= 0:
		return 0.0
	var rem_runs := maxi(0, target_runs - total_runs)
	var rem_balls := maxi(0, format.max_balls_per_innings - legal_balls)
	if rem_balls <= 0:
		return 99.99 if rem_runs > 0 else 0.0
	return float(rem_runs) * float(format.balls_per_over) / float(rem_balls)

func get_overs_decimal(balls_per_over: int = 6) -> float:
	return float(legal_balls) / float(balls_per_over)

func is_all_out() -> bool:
	return wickets >= maxi(1, batting_order_ids.size() - 1)

func to_dict() -> Dictionary:
	return {
		"innings_number": innings_number,
		"batting_team_id": batting_team_id,
		"bowling_team_id": bowling_team_id,
		"batting_order_ids": batting_order_ids.duplicate(),
		"bowling_squad_ids": bowling_squad_ids.duplicate(),
		"total_runs": total_runs,
		"wickets": wickets,
		"legal_balls": legal_balls,
		"wides": wides,
		"no_balls": no_balls,
		"byes": byes,
		"leg_byes": leg_byes,
		"penalty_runs": penalty_runs,
		"striker_index": striker_index,
		"non_striker_index": non_striker_index,
		"next_batter_index": next_batter_index,
		"current_bowler_id": current_bowler_id,
		"last_over_bowler_id": last_over_bowler_id,
		"is_free_hit": is_free_hit,
		"is_completed": is_completed,
		"is_declared": is_declared,
		"target_runs": target_runs,
		"batting_card": batting_card.duplicate(true),
		"bowling_card": bowling_card.duplicate(true),
		"fall_of_wickets": fall_of_wickets.duplicate(true),
		"current_over_events": current_over_events.duplicate(),
		"over_history": over_history.duplicate(true),
		"current_over_runs": current_over_runs,
		"current_over_wickets": current_over_wickets
	}

func from_dict(d: Dictionary) -> void:
	innings_number = int(d.get("innings_number", 1))
	batting_team_id = str(d.get("batting_team_id", ""))
	bowling_team_id = str(d.get("bowling_team_id", ""))
	batting_order_ids.clear()
	for id_val in d.get("batting_order_ids", []):
		batting_order_ids.append(str(id_val))
	bowling_squad_ids.clear()
	for id_val in d.get("bowling_squad_ids", []):
		bowling_squad_ids.append(str(id_val))
	total_runs = int(d.get("total_runs", 0))
	wickets = int(d.get("wickets", 0))
	legal_balls = int(d.get("legal_balls", 0))
	wides = int(d.get("wides", 0))
	no_balls = int(d.get("no_balls", 0))
	byes = int(d.get("byes", 0))
	leg_byes = int(d.get("leg_byes", 0))
	penalty_runs = int(d.get("penalty_runs", 0))
	striker_index = int(d.get("striker_index", 0))
	non_striker_index = int(d.get("non_striker_index", 1))
	next_batter_index = int(d.get("next_batter_index", 2))
	current_bowler_id = str(d.get("current_bowler_id", ""))
	last_over_bowler_id = str(d.get("last_over_bowler_id", ""))
	is_free_hit = bool(d.get("is_free_hit", false))
	is_completed = bool(d.get("is_completed", false))
	is_declared = bool(d.get("is_declared", false))
	target_runs = int(d.get("target_runs", -1))
	batting_card = d.get("batting_card", {}).duplicate(true)
	bowling_card = d.get("bowling_card", {}).duplicate(true)
	fall_of_wickets.clear()
	for fow in d.get("fall_of_wickets", []):
		fall_of_wickets.append(fow.duplicate(true))
	current_over_events.clear()
	for ev in d.get("current_over_events", []):
		current_over_events.append(str(ev))
	over_history.clear()
	for ov in d.get("over_history", []):
		over_history.append(ov.duplicate(true))
	current_over_runs = int(d.get("current_over_runs", 0))
	current_over_wickets = int(d.get("current_over_wickets", 0))
