class_name PlayerData
extends RefCounted

enum Hand { RIGHT, LEFT }
enum Role { BATTER, BOWLER, ALL_ROUNDER, WICKETKEEPER }
enum BowlingStyle {
	NONE,
	RIGHT_ARM_FAST,
	RIGHT_ARM_MEDIUM,
	LEFT_ARM_FAST,
	LEFT_ARM_MEDIUM,
	RIGHT_ARM_OFF_SPIN,
	RIGHT_ARM_LEG_SPIN,
	LEFT_ARM_ORTHODOX,
	LEFT_ARM_WRIST_SPIN
}

var id: String = ""
var full_name: String = ""
var short_name: String = ""
var age: int = 24
var nationality: String = "IND"
var gender: String = "M" # "M" or "W"
var role: int = Role.BATTER
var batting_hand: int = Hand.RIGHT
var bowling_style: int = BowlingStyle.NONE
var jersey_number: int = 1
var is_overseas: bool = false
var skin_tone: Color = Color(0.76, 0.56, 0.42)
var hair_color: Color = Color(0.10, 0.08, 0.07)
var height_m: float = 1.78

# Batting attributes (1 - 99)
var batting_technique: int = 65
var shot_timing: int = 65
var power: int = 65
var footwork: int = 65
var aggression: int = 60
var composure: int = 65

# Bowling attributes (1 - 99)
var bowling_speed: int = 50 # Maps to ~110 - 154 km/h for pace, ~78 - 96 km/h for spin
var bowling_accuracy: int = 50
var swing: int = 45
var spin: int = 45
var variations: int = 45

# Fielding & physical attributes (1 - 99)
var fielding: int = 65
var catching: int = 65
var throwing: int = 65
var wicketkeeping: int = 25
var stamina: int = 75
var fitness: int = 80
var form: int = 70
var potential: int = 75
var leadership: int = 50

# Dynamic match/career state
var current_fatigue: float = 0.0 # 0.0 (fresh) to 1.0 (exhausted)
var current_confidence: float = 0.65 # 0.0 to 1.0
var is_injured: bool = false
var injury_matches_remaining: int = 0
var contract_value: int = 100000

# Career statistics per format ("TEST", "ODI", "T20", "DOMESTIC")
var career_stats: Dictionary = {}

func _init(data: Dictionary = {}) -> void:
	if not data.is_empty():
		from_dict(data)
	_ensure_career_stats()

func _ensure_career_stats() -> void:
	for fmt in ["TEST", "ODI", "T20", "OTHER"]:
		if not career_stats.has(fmt):
			career_stats[fmt] = {
				"matches": 0,
				"innings": 0,
				"runs": 0,
				"balls": 0,
				"not_outs": 0,
				"high_score": 0,
				"fours": 0,
				"sixes": 0,
				"fifties": 0,
				"hundreds": 0,
				"wickets": 0,
				"balls_bowled": 0,
				"runs_conceded": 0,
				"maidens": 0,
				"best_wickets": 0,
				"best_runs": 999,
				"catches": 0,
				"stumpings": 0,
				"run_outs": 0
			}

func is_pace_bowler() -> bool:
	return bowling_style in [
		BowlingStyle.RIGHT_ARM_FAST,
		BowlingStyle.RIGHT_ARM_MEDIUM,
		BowlingStyle.LEFT_ARM_FAST,
		BowlingStyle.LEFT_ARM_MEDIUM
	]

func is_spin_bowler() -> bool:
	return bowling_style in [
		BowlingStyle.RIGHT_ARM_OFF_SPIN,
		BowlingStyle.RIGHT_ARM_LEG_SPIN,
		BowlingStyle.LEFT_ARM_ORTHODOX,
		BowlingStyle.LEFT_ARM_WRIST_SPIN
	]

func is_left_arm_bowler() -> bool:
	return bowling_style in [
		BowlingStyle.LEFT_ARM_FAST,
		BowlingStyle.LEFT_ARM_MEDIUM,
		BowlingStyle.LEFT_ARM_ORTHODOX,
		BowlingStyle.LEFT_ARM_WRIST_SPIN
	]

func get_nominal_release_speed_mps() -> float:
	if is_pace_bowler():
		var is_fast := bowling_style in [BowlingStyle.RIGHT_ARM_FAST, BowlingStyle.LEFT_ARM_FAST]
		var min_kmh := 124.0 if is_fast else 114.0
		var max_kmh := 152.0 if is_fast else 135.0
		var kmh := lerpf(min_kmh, max_kmh, clampf(float(bowling_speed) / 99.0, 0.0, 1.0))
		return kmh / 3.6
	elif is_spin_bowler():
		var kmh := lerpf(76.0, 96.0, clampf(float(bowling_speed) / 99.0, 0.0, 1.0))
		return kmh / 3.6
	return 110.0 / 3.6

func get_batting_overall() -> int:
	return int(round((batting_technique * 0.30 + shot_timing * 0.25 + power * 0.18 + footwork * 0.15 + composure * 0.12)))

func get_bowling_overall() -> int:
	if bowling_style == BowlingStyle.NONE:
		return 20
	if is_pace_bowler():
		return int(round((bowling_speed * 0.28 + bowling_accuracy * 0.30 + swing * 0.24 + variations * 0.18)))
	return int(round((spin * 0.34 + bowling_accuracy * 0.30 + variations * 0.24 + composure * 0.12)))

func get_overall_rating() -> int:
	var bat := get_batting_overall()
	var bowl := get_bowling_overall()
	var fld := int(round((fielding + catching + throwing) / 3.0))
	match role:
		Role.BATTER:
			return int(round(bat * 0.78 + fld * 0.15 + bowl * 0.07))
		Role.BOWLER:
			return int(round(bowl * 0.76 + fld * 0.14 + bat * 0.10))
		Role.WICKETKEEPER:
			return int(round(bat * 0.56 + wicketkeeping * 0.34 + fld * 0.10))
		_:
			return int(round(bat * 0.44 + bowl * 0.44 + fld * 0.12))

func to_dict() -> Dictionary:
	return {
		"id": id,
		"full_name": full_name,
		"short_name": short_name,
		"age": age,
		"nationality": nationality,
		"gender": gender,
		"role": role,
		"batting_hand": batting_hand,
		"bowling_style": bowling_style,
		"jersey_number": jersey_number,
		"is_overseas": is_overseas,
		"skin_tone": skin_tone.to_html(),
		"hair_color": hair_color.to_html(),
		"height_m": height_m,
		"batting_technique": batting_technique,
		"shot_timing": shot_timing,
		"power": power,
		"footwork": footwork,
		"aggression": aggression,
		"composure": composure,
		"bowling_speed": bowling_speed,
		"bowling_accuracy": bowling_accuracy,
		"swing": swing,
		"spin": spin,
		"variations": variations,
		"fielding": fielding,
		"catching": catching,
		"throwing": throwing,
		"wicketkeeping": wicketkeeping,
		"stamina": stamina,
		"fitness": fitness,
		"form": form,
		"potential": potential,
		"leadership": leadership,
		"contract_value": contract_value,
		"is_injured": is_injured,
		"injury_matches_remaining": injury_matches_remaining,
		"career_stats": career_stats.duplicate(true)
	}

func from_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	full_name = str(d.get("full_name", "Player"))
	short_name = str(d.get("short_name", full_name))
	age = int(d.get("age", 24))
	nationality = str(d.get("nationality", "IND"))
	gender = str(d.get("gender", "M"))
	role = int(d.get("role", Role.BATTER))
	batting_hand = int(d.get("batting_hand", Hand.RIGHT))
	bowling_style = int(d.get("bowling_style", BowlingStyle.NONE))
	jersey_number = int(d.get("jersey_number", 1))
	is_overseas = bool(d.get("is_overseas", false))
	skin_tone = Color.html(str(d.get("skin_tone", "#c28f6b")))
	hair_color = Color.html(str(d.get("hair_color", "#1a1412")))
	height_m = float(d.get("height_m", 1.78))
	batting_technique = int(d.get("batting_technique", 65))
	shot_timing = int(d.get("shot_timing", 65))
	power = int(d.get("power", 65))
	footwork = int(d.get("footwork", 65))
	aggression = int(d.get("aggression", 60))
	composure = int(d.get("composure", 65))
	bowling_speed = int(d.get("bowling_speed", 50))
	bowling_accuracy = int(d.get("bowling_accuracy", 50))
	swing = int(d.get("swing", 45))
	spin = int(d.get("spin", 45))
	variations = int(d.get("variations", 45))
	fielding = int(d.get("fielding", 65))
	catching = int(d.get("catching", 65))
	throwing = int(d.get("throwing", 65))
	wicketkeeping = int(d.get("wicketkeeping", 25))
	stamina = int(d.get("stamina", 75))
	fitness = int(d.get("fitness", 80))
	form = int(d.get("form", 70))
	potential = int(d.get("potential", 75))
	leadership = int(d.get("leadership", 50))
	contract_value = int(d.get("contract_value", 100000))
	is_injured = bool(d.get("is_injured", false))
	injury_matches_remaining = int(d.get("injury_matches_remaining", 0))
	if d.has("career_stats") and d["career_stats"] is Dictionary:
		career_stats = d["career_stats"].duplicate(true)
	_ensure_career_stats()
