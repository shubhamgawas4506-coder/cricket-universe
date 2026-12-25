class_name MatchState
extends RefCounted

enum Phase {
	PRE_TOSS,
	INNINGS_1,
	INNINGS_BREAK,
	INNINGS_2,
	INNINGS_3,
	INNINGS_4,
	SUPER_OVER_1,
	SUPER_OVER_2,
	COMPLETED
}

var match_id: String = ""
var format: MatchFormat = MatchFormat.create_preset(MatchFormat.FormatType.FIVE_OVER)
var team_a: TeamData = null
var team_b: TeamData = null
var stadium_id: String = "mumbai_marine"
var pitch_type: String = "BALANCED" # FLAT, GREEN, DUSTY, HARD, DAMP, BALANCED
var time_of_day: String = "DAY" # DAY, EVENING, NIGHT
var weather: String = "CLEAR" # CLEAR, OVERCAST, HUMID, WINDY, LIGHT_RAIN
var difficulty: int = 2 # 0=Beginner, 1=Amateur, 2=Pro, 3=Expert, 4=Legendary

var phase: int = Phase.PRE_TOSS
var toss_winner_id: String = ""
var toss_elected_bat: bool = true
var follow_on_enforced: bool = false

var innings_list: Array[InningsState] = []
var current_innings_index: int = -1

var super_over_innings: Array[InningsState] = []
var is_super_over: bool = false

var winner_team_id: String = ""
var result_text: String = ""
var is_tie: bool = false
var is_draw: bool = false
var player_of_match_id: String = ""

var pitch_wear: float = 0.1 # 0.0 fresh -> 1.0 crumbling
var ball_age_overs: float = 0.0
var wind_vector: Vector2 = Vector2(1.2, 0.4) # m/s (cross-pitch X, along-pitch Z)
var dew_factor: float = 0.0 # 0.0 -> 1.0

func get_current_innings() -> InningsState:
	if is_super_over:
		if super_over_innings.is_empty():
			return null
		return super_over_innings[super_over_innings.size() - 1]
	if current_innings_index >= 0 and current_innings_index < innings_list.size():
		return innings_list[current_innings_index]
	return null

func get_team(team_id: String) -> TeamData:
	if team_a != null and team_a.id == team_id:
		return team_a
	if team_b != null and team_b.id == team_id:
		return team_b
	return null

func get_batting_team() -> TeamData:
	var inn := get_current_innings()
	if inn == null:
		return null
	return get_team(inn.batting_team_id)

func get_bowling_team() -> TeamData:
	var inn := get_current_innings()
	if inn == null:
		return null
	return get_team(inn.bowling_team_id)

func get_team_total_runs(team_id: String) -> int:
	var total := 0
	for inn in innings_list:
		if inn.batting_team_id == team_id:
			total += inn.total_runs
	return total

func get_team_innings_count(team_id: String) -> int:
	var cnt := 0
	for inn in innings_list:
		if inn.batting_team_id == team_id:
			cnt += 1
	return cnt

func get_team_completed_innings_runs_and_overs(team_id: String) -> Dictionary:
	# Exact ICC NRR accounting: if bowled all out, full quota of overs counts!
	var runs_scored := 0
	var overs_faced := 0.0
	var runs_conceded := 0
	var overs_bowled := 0.0
	for inn in innings_list:
		var quota := float(format.max_overs_per_innings) if format.max_overs_per_innings > 0 else inn.get_overs_decimal(format.balls_per_over)
		var inn_overs := inn.get_overs_decimal(format.balls_per_over)
		if inn.is_all_out() and format.max_overs_per_innings > 0:
			inn_overs = quota
		if inn.batting_team_id == team_id:
			runs_scored += inn.total_runs
			overs_faced += inn_overs
		else:
			runs_conceded += inn.total_runs
			overs_bowled += inn_overs
	return {
		"runs_scored": runs_scored,
		"overs_faced": overs_faced,
		"runs_conceded": runs_conceded,
		"overs_bowled": overs_bowled
	}
