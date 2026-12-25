class_name MatchFormat
extends RefCounted

enum FormatType { FIVE_OVER, T10, T20, ODI, TEST, HUNDRED, CUSTOM }
enum BallColor { RED, WHITE, PINK }

var format_type: int = FormatType.FIVE_OVER
var display_name: String = "5-Over Blitz"
var max_innings_per_team: int = 1
var max_overs_per_innings: int = 5 # 0 means unlimited (Test)
var max_balls_per_innings: int = 30 # Used primarily for Hundred (100) or exact limit
var balls_per_over: int = 6 # 5 for Hundred sets, 6 otherwise
var max_overs_per_bowler: int = 1 # 0 means unlimited (Test); for Hundred, max_balls_per_bowler
var max_balls_per_bowler: int = 6
var wide_extra_runs: int = 1
var no_ball_extra_runs: int = 1
var free_hit_on_no_ball: bool = true
var allow_super_over: bool = true
var allow_declaration: bool = false
var follow_on_lead: int = 200
var max_days: int = 1
var ball_color: int = BallColor.WHITE
var powerplay_phases: Array[Dictionary] = [] # [{start_over, end_over, max_outside_circle}]
var default_max_outside_circle: int = 5

static func create_preset(ftype: int, custom_overs: int = 10) -> MatchFormat:
	var f := MatchFormat.new()
	f.format_type = ftype
	match ftype:
		FormatType.FIVE_OVER:
			f.display_name = "5-Over Match"
			f.max_innings_per_team = 1
			f.max_overs_per_innings = 5
			f.balls_per_over = 6
			f.max_balls_per_innings = 30
			f.max_overs_per_bowler = 2
			f.max_balls_per_bowler = 12
			f.free_hit_on_no_ball = true
			f.allow_super_over = true
			f.ball_color = BallColor.WHITE
			f.powerplay_phases = [{"start_ball": 1, "end_ball": 12, "max_outside": 2, "label": "P1"}]
			f.default_max_outside_circle = 5
		FormatType.T10:
			f.display_name = "T10"
			f.max_innings_per_team = 1
			f.max_overs_per_innings = 10
			f.balls_per_over = 6
			f.max_balls_per_innings = 60
			f.max_overs_per_bowler = 2
			f.max_balls_per_bowler = 12
			f.free_hit_on_no_ball = true
			f.allow_super_over = true
			f.ball_color = BallColor.WHITE
			f.powerplay_phases = [{"start_ball": 1, "end_ball": 18, "max_outside": 2, "label": "P1"}]
			f.default_max_outside_circle = 5
		FormatType.T20:
			f.display_name = "T20"
			f.max_innings_per_team = 1
			f.max_overs_per_innings = 20
			f.balls_per_over = 6
			f.max_balls_per_innings = 120
			f.max_overs_per_bowler = 4
			f.max_balls_per_bowler = 24
			f.free_hit_on_no_ball = true
			f.allow_super_over = true
			f.ball_color = BallColor.WHITE
			f.powerplay_phases = [{"start_ball": 1, "end_ball": 36, "max_outside": 2, "label": "P1"}]
			f.default_max_outside_circle = 5
		FormatType.ODI:
			f.display_name = "ODI (50 Overs)"
			f.max_innings_per_team = 1
			f.max_overs_per_innings = 50
			f.balls_per_over = 6
			f.max_balls_per_innings = 300
			f.max_overs_per_bowler = 10
			f.max_balls_per_bowler = 60
			f.free_hit_on_no_ball = true
			f.allow_super_over = true
			f.ball_color = BallColor.WHITE
			f.powerplay_phases = [
				{"start_ball": 1, "end_ball": 60, "max_outside": 2, "label": "P1"},
				{"start_ball": 61, "end_ball": 240, "max_outside": 4, "label": "P2"},
				{"start_ball": 241, "end_ball": 300, "max_outside": 5, "label": "P3"}
			]
			f.default_max_outside_circle = 5
		FormatType.TEST:
			f.display_name = "Test Match"
			f.max_innings_per_team = 2
			f.max_overs_per_innings = 0
			f.balls_per_over = 6
			f.max_balls_per_innings = 450 * 6
			f.max_overs_per_bowler = 0
			f.max_balls_per_bowler = 0
			f.free_hit_on_no_ball = false
			f.allow_super_over = false
			f.allow_declaration = true
			f.follow_on_lead = 200
			f.max_days = 5
			f.ball_color = BallColor.RED
			f.powerplay_phases = []
			f.default_max_outside_circle = 9
		FormatType.HUNDRED:
			f.display_name = "100-Ball"
			f.max_innings_per_team = 1
			f.max_overs_per_innings = 20 # 20 five-ball sets
			f.balls_per_over = 5
			f.max_balls_per_innings = 100
			f.max_overs_per_bowler = 4
			f.max_balls_per_bowler = 20
			f.free_hit_on_no_ball = true
			f.allow_super_over = true
			f.ball_color = BallColor.WHITE
			f.powerplay_phases = [{"start_ball": 1, "end_ball": 25, "max_outside": 2, "label": "P1"}]
			f.default_max_outside_circle = 5
		FormatType.CUSTOM:
			var ov := clampi(custom_overs, 1, 50)
			f.display_name = "%d-Over Match" % ov
			f.max_innings_per_team = 1
			f.max_overs_per_innings = ov
			f.balls_per_over = 6
			f.max_balls_per_innings = ov * 6
			f.max_overs_per_bowler = maxi(1, ceili(float(ov) / 5.0))
			f.max_balls_per_bowler = f.max_overs_per_bowler * 6
			f.free_hit_on_no_ball = true
			f.allow_super_over = true
			f.ball_color = BallColor.WHITE
			var pp_overs := maxi(1, roundi(float(ov) * 0.3))
			f.powerplay_phases = [{"start_ball": 1, "end_ball": pp_overs * 6, "max_outside": 2, "label": "P1"}]
			f.default_max_outside_circle = 5
	return f

func get_max_outside_circle(legal_ball_number: int) -> int:
	for pp in powerplay_phases:
		if legal_ball_number >= int(pp["start_ball"]) and legal_ball_number <= int(pp["end_ball"]):
			return int(pp["max_outside"])
	return default_max_outside_circle

func get_active_powerplay_label(legal_ball_number: int) -> String:
	for pp in powerplay_phases:
		if legal_ball_number >= int(pp["start_ball"]) and legal_ball_number <= int(pp["end_ball"]):
			return str(pp["label"])
	return ""

func format_overs(legal_balls: int) -> String:
	if format_type == FormatType.HUNDRED:
		return "%d/100" % legal_balls
	var ov := legal_balls / balls_per_over
	var rem := legal_balls % balls_per_over
	return "%d.%d" % [ov, rem]

func to_dict() -> Dictionary:
	return {
		"format_type": format_type,
		"display_name": display_name,
		"max_innings_per_team": max_innings_per_team,
		"max_overs_per_innings": max_overs_per_innings,
		"max_balls_per_innings": max_balls_per_innings,
		"balls_per_over": balls_per_over,
		"max_overs_per_bowler": max_overs_per_bowler,
		"max_balls_per_bowler": max_balls_per_bowler,
		"free_hit_on_no_ball": free_hit_on_no_ball,
		"allow_super_over": allow_super_over,
		"allow_declaration": allow_declaration,
		"follow_on_lead": follow_on_lead,
		"ball_color": ball_color,
		"powerplay_phases": powerplay_phases.duplicate(true),
		"default_max_outside_circle": default_max_outside_circle
	}
