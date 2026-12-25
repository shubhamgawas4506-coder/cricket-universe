class_name DeliveryEvent
extends RefCounted

enum ExtraType { NONE, WIDE, NO_BALL, BYE, LEG_BYE }
enum BoundaryType { NONE, FOUR, SIX }
enum DismissalType {
	NONE,
	BOWLED,
	CAUGHT,
	LBW,
	RUN_OUT,
	STUMPED,
	HIT_WICKET,
	RETIRED_OUT,
	RETIRED_HURT
}

var extra_type: int = ExtraType.NONE
var no_ball_sub_extra: int = ExtraType.NONE # e.g., BYE or LEG_BYE on a no-ball
var runs_off_bat: int = 0
var extra_runs_completed: int = 0 # e.g. byes/leg-byes or additional runs on wide/no-ball
var overthrow_runs: int = 0
var boundary_type: int = BoundaryType.NONE

var dismissal_type: int = DismissalType.NONE
var dismissed_batter_is_non_striker: bool = false
var fielder_id: String = "" # Catcher or run-out fielder
var assist_fielder_id: String = "" # Relay fielder if applicable
var batters_crossed: bool = false

var ball_speed_kmh: float = 0.0
var pitch_x: float = 0.0
var pitch_z: float = 0.0
var shot_name: String = ""
var commentary_hint: String = ""
var is_dot_ball: bool = false

static func dismissal_name(dtype: int) -> String:
	match dtype:
		DismissalType.BOWLED: return "Bowled"
		DismissalType.CAUGHT: return "Caught"
		DismissalType.LBW: return "LBW"
		DismissalType.RUN_OUT: return "Run Out"
		DismissalType.STUMPED: return "Stumped"
		DismissalType.HIT_WICKET: return "Hit Wicket"
		DismissalType.RETIRED_OUT: return "Retired Out"
		DismissalType.RETIRED_HURT: return "Retired Hurt"
		_: return "Not Out"

func is_legal_delivery() -> bool:
	return extra_type != ExtraType.WIDE and extra_type != ExtraType.NO_BALL

func total_runs() -> int:
	match extra_type:
		ExtraType.NONE:
			return runs_off_bat + overthrow_runs
		ExtraType.WIDE:
			return 1 + extra_runs_completed + overthrow_runs
		ExtraType.NO_BALL:
			return 1 + runs_off_bat + extra_runs_completed + overthrow_runs
		ExtraType.BYE, ExtraType.LEG_BYE:
			return extra_runs_completed + overthrow_runs
	return 0

func runs_debited_to_bowler() -> int:
	match extra_type:
		ExtraType.NONE:
			return runs_off_bat + overthrow_runs
		ExtraType.WIDE:
			return 1 + extra_runs_completed + overthrow_runs
		ExtraType.NO_BALL:
			return 1 + runs_off_bat + overthrow_runs
		ExtraType.BYE, ExtraType.LEG_BYE:
			return 0
	return 0

func short_code() -> String:
	if dismissal_type != DismissalType.NONE and dismissal_type != DismissalType.RETIRED_HURT:
		var r := total_runs()
		if extra_type == ExtraType.WIDE:
			return "%dWd+W" % r if r > 1 else "Wd+W"
		if extra_type == ExtraType.NO_BALL:
			return "%dNb+W" % r if r > 1 else "Nb+W"
		return "W" if r == 0 else "%d+W" % r
	match extra_type:
		ExtraType.WIDE:
			var r := total_runs()
			return "Wd" if r == 1 else "%dWd" % r
		ExtraType.NO_BALL:
			var r := total_runs()
			return "Nb" if r == 1 else "%dNb" % r
		ExtraType.BYE:
			return "%dB" % total_runs()
		ExtraType.LEG_BYE:
			return "%dLb" % total_runs()
		_:
			var r := total_runs()
			if r == 0:
				return "•"
			return str(r)
