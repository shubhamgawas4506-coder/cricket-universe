class_name CareerEngine
extends RefCounted

enum Tier { DOMESTIC = 0, FRANCHISE = 1, INTERNATIONAL = 2, RETIRED = 3 }

var slot_index: int = 0
var player: PlayerData = null
var tier: int = Tier.DOMESTIC
var current_team_id: String = ""
var domestic_team_name: String = "Mumbai Strikers"
var franchise_team_id: String = "fr_mum"
var international_team_id: String = "int_ind_m"
var season: int = 1
var match_in_season: int = 0
var matches_per_season: int = 10
var training_points: int = 5
var skill_points: int = 4
var ranking_points: int = 120
var world_rank: int = 98
var is_captain: bool = false
var awards: Array[String] = []
var milestones: Array[String] = []
var career_log: Array[String] = []

static func create_new_career(
	p_slot: int,
	p_name: String,
	p_country: String,
	p_role: int,
	p_hand: int,
	p_bowl_style: int
) -> CareerEngine:
	var c := CareerEngine.new()
	c.slot_index = p_slot
	var p := PlayerData.new()
	p.id = "career_user_%d" % p_slot
	p.full_name = p_name
	var parts := p_name.split(" ")
	p.short_name = ("%s. %s" % [parts[0].substr(0, 1), parts[1]]) if parts.size() >= 2 else p_name
	p.age = 19
	p.nationality = p_country
	p.role = p_role
	p.batting_hand = p_hand
	p.bowling_style = p_bowl_style
	p.jersey_number = 77
	p.batting_technique = 64 if p_role != PlayerData.Role.BOWLER else 42
	p.shot_timing = 65 if p_role != PlayerData.Role.BOWLER else 40
	p.power = 63
	p.footwork = 64
	p.bowling_speed = 68 if p_role != PlayerData.Role.BATTER else 40
	p.bowling_accuracy = 64 if p_role != PlayerData.Role.BATTER else 40
	p.swing = 62
	p.spin = 62
	p.variations = 60
	p.wicketkeeping = 72 if p_role == PlayerData.Role.WICKETKEEPER else 25
	p.potential = 96
	p.contract_value = 60000
	c.player = p
	c.international_team_id = "int_%s_m" % p_country.to_lower()
	c.current_team_id = "fr_mum"
	c.career_log.append("Season 1: Signed rookie domestic contract for %s." % c.domestic_team_name)
	return c

func train_attribute(attr_name: String) -> bool:
	if skill_points <= 0 or tier == Tier.RETIRED:
		return false
	var val := int(player.get(attr_name))
	if val >= 99:
		return false
	player.set(attr_name, mini(99, val + 2))
	skill_points -= 1
	player.form = mini(99, player.form + 2)
	return true

func record_match_performance(runs: int, balls: int, fours: int, sixes: int, was_out: bool, wickets: int, balls_bowled: int, runs_conceded: int) -> Dictionary:
	if tier == Tier.RETIRED:
		return {"retired": true}

	var fmt_key := "T20" if tier == Tier.FRANCHISE else ("ODI" if tier == Tier.INTERNATIONAL else "OTHER")
	var st: Dictionary = player.career_stats[fmt_key]
	st["matches"] = int(st["matches"]) + 1
	if balls > 0 or runs > 0 or was_out:
		st["innings"] = int(st["innings"]) + 1
	st["runs"] = int(st["runs"]) + runs
	st["balls"] = int(st["balls"]) + balls
	st["fours"] = int(st["fours"]) + fours
	st["sixes"] = int(st["sixes"]) + sixes
	if not was_out and balls > 0:
		st["not_outs"] = int(st["not_outs"]) + 1
	if runs > int(st["high_score"]):
		st["high_score"] = runs
	if runs >= 100:
		st["hundreds"] = int(st["hundreds"]) + 1
		_unlock_milestone("Scored Century (%d)" % runs)
	elif runs >= 50:
		st["fifties"] = int(st["fifties"]) + 1
		_unlock_milestone("Scored Half-Century (%d)" % runs)

	st["wickets"] = int(st["wickets"]) + wickets
	st["balls_bowled"] = int(st["balls_bowled"]) + balls_bowled
	st["runs_conceded"] = int(st["runs_conceded"]) + runs_conceded
	if wickets > int(st["best_wickets"]) or (wickets == int(st["best_wickets"]) and runs_conceded < int(st["best_runs"])):
		st["best_wickets"] = wickets
		st["best_runs"] = runs_conceded
	if wickets >= 5:
		_unlock_milestone("Five-Wicket Haul (%d/%d)" % [wickets, runs_conceded])

	# Update ranking, skill points, form
	var perf_score := runs + wickets * 22
	ranking_points += maxi(4, int(perf_score * 0.45))
	world_rank = maxi(1, 120 - int(ranking_points / 15))
	skill_points += 2 if perf_score >= 45 else 1
	player.form = clampi(player.form + (4 if perf_score >= 40 else -1), 35, 99)

	match_in_season += 1
	var events: Array[String] = []

	# Promotion checks
	var ovr := player.get_overall_rating()
	if tier == Tier.DOMESTIC and (ovr >= 71 or ranking_points >= 280):
		tier = Tier.FRANCHISE
		player.contract_value = 450000
		events.append("FRANCHISE_CALLUP")
		career_log.append("Season %d: Drafted into Franchise T20 League ($450k contract)!" % season)
	elif tier == Tier.FRANCHISE and (ovr >= 78 or ranking_points >= 520):
		tier = Tier.INTERNATIONAL
		player.contract_value = 1200000
		events.append("INTERNATIONAL_DEBUT")
		career_log.append("Season %d: Selected for National International Squad!" % season)

	if tier == Tier.INTERNATIONAL and not is_captain and ovr >= 84 and get_total_matches() >= 15:
		is_captain = true
		awards.append("Appointed National Captain (Season %d)" % season)
		events.append("APPOINTED_CAPTAIN")

	if match_in_season >= matches_per_season:
		_advance_season(events)

	return {"events": events, "world_rank": world_rank, "ovr": ovr}

func _advance_season(events: Array[String]) -> void:
	match_in_season = 0
	season += 1
	player.age += 1
	if player.form >= 82:
		awards.append("Season %d Player of the Year" % (season - 1))
	if player.age >= 38:
		tier = Tier.RETIRED
		events.append("RETIRED")
		career_log.append("Retired as a cricket legend at age %d." % player.age)
	else:
		events.append("NEW_SEASON")

func _unlock_milestone(label: String) -> void:
	if not milestones.has(label):
		milestones.append(label)

func get_total_matches() -> int:
	var total := 0
	for k in player.career_stats:
		total += int(player.career_stats[k]["matches"])
	return total

func get_total_runs() -> int:
	var total := 0
	for k in player.career_stats:
		total += int(player.career_stats[k]["runs"])
	return total

func get_total_wickets() -> int:
	var total := 0
	for k in player.career_stats:
		total += int(player.career_stats[k]["wickets"])
	return total

static func tier_label(t: int) -> String:
	match t:
		Tier.DOMESTIC: return "Domestic Circuit"
		Tier.FRANCHISE: return "Franchise Pro"
		Tier.INTERNATIONAL: return "International Star"
		Tier.RETIRED: return "Hall of Fame (Retired)"
	return "Rookie"

func to_dict() -> Dictionary:
	return {
		"slot_index": slot_index,
		"player": player.to_dict(),
		"tier": tier,
		"current_team_id": current_team_id,
		"domestic_team_name": domestic_team_name,
		"franchise_team_id": franchise_team_id,
		"international_team_id": international_team_id,
		"season": season,
		"match_in_season": match_in_season,
		"skill_points": skill_points,
		"ranking_points": ranking_points,
		"world_rank": world_rank,
		"is_captain": is_captain,
		"awards": awards.duplicate(),
		"milestones": milestones.duplicate(),
		"career_log": career_log.duplicate()
	}

static func from_dict(d: Dictionary) -> CareerEngine:
	var c := CareerEngine.new()
	c.slot_index = int(d.get("slot_index", 0))
	c.player = PlayerData.new(d.get("player", {}))
	c.tier = int(d.get("tier", Tier.DOMESTIC))
	c.current_team_id = str(d.get("current_team_id", ""))
	c.domestic_team_name = str(d.get("domestic_team_name", "Mumbai Strikers"))
	c.franchise_team_id = str(d.get("franchise_team_id", "fr_mum"))
	c.international_team_id = str(d.get("international_team_id", "int_ind_m"))
	c.season = int(d.get("season", 1))
	c.match_in_season = int(d.get("match_in_season", 0))
	c.skill_points = int(d.get("skill_points", 0))
	c.ranking_points = int(d.get("ranking_points", 100))
	c.world_rank = int(d.get("world_rank", 100))
	c.is_captain = bool(d.get("is_captain", false))
	for a in d.get("awards", []):
		c.awards.append(str(a))
	for m in d.get("milestones", []):
		c.milestones.append(str(m))
	for l in d.get("career_log", []):
		c.career_log.append(str(l))
	return c
