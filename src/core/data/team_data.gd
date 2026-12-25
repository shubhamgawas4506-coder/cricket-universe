class_name TeamData
extends RefCounted

enum TeamCategory { INTERNATIONAL_MEN, INTERNATIONAL_WOMEN, FRANCHISE, DOMESTIC, CUSTOM }

var id: String = ""
var name: String = ""
var short_code: String = ""
var country: String = ""
var category: int = TeamCategory.INTERNATIONAL_MEN
var primary_color: Color = Color(0.08, 0.28, 0.65)
var secondary_color: Color = Color(0.95, 0.72, 0.15)
var accent_color: Color = Color(1.0, 1.0, 1.0)
var home_stadium_id: String = "mumbai_marine"
var league_id: String = ""
var budget_remaining: int = 10000000

var squad: Array[PlayerData] = []
var playing_xi_ids: Array[String] = []
var captain_id: String = ""
var vice_captain_id: String = ""
var wicketkeeper_id: String = ""

var team_stats: Dictionary = {
	"matches": 0,
	"wins": 0,
	"losses": 0,
	"ties": 0,
	"draws": 0
}

func _init(data: Dictionary = {}) -> void:
	if not data.is_empty():
		from_dict(data)

func get_player(player_id: String) -> PlayerData:
	for p in squad:
		if p.id == player_id:
			return p
	return null

func get_playing_xi() -> Array[PlayerData]:
	var result: Array[PlayerData] = []
	for pid in playing_xi_ids:
		var p := get_player(pid)
		if p != null:
			result.append(p)
	if result.size() < 11:
		for p in squad:
			if not playing_xi_ids.has(p.id):
				result.append(p)
			if result.size() == 11:
				break
	return result

func get_bowling_options() -> Array[PlayerData]:
	var bowlers: Array[PlayerData] = []
	for p in get_playing_xi():
		if p.bowling_style != PlayerData.BowlingStyle.NONE and p.id != wicketkeeper_id:
			bowlers.append(p)
	bowlers.sort_custom(func(a: PlayerData, b: PlayerData) -> bool:
		return a.get_bowling_overall() > b.get_bowling_overall()
	)
	if bowlers.is_empty():
		for p in get_playing_xi():
			if p.id != wicketkeeper_id:
				bowlers.append(p)
	return bowlers

func get_team_rating() -> int:
	var xi := get_playing_xi()
	if xi.is_empty():
		return 50
	var total := 0
	for p in xi:
		total += p.get_overall_rating()
	return int(round(float(total) / float(xi.size())))

func get_batting_rating() -> int:
	var xi := get_playing_xi()
	if xi.is_empty():
		return 50
	var total := 0
	for i in range(mini(7, xi.size())):
		total += xi[i].get_batting_overall()
	return int(round(float(total) / float(mini(7, xi.size()))))

func get_bowling_rating() -> int:
	var bowlers := get_bowling_options()
	if bowlers.is_empty():
		return 50
	var total := 0
	var cnt := mini(5, bowlers.size())
	for i in range(cnt):
		total += bowlers[i].get_bowling_overall()
	return int(round(float(total) / float(cnt)))

func ensure_valid_xi() -> void:
	var valid_ids: Array[String] = []
	for pid in playing_xi_ids:
		var p := get_player(pid)
		if p != null and not valid_ids.has(pid):
			valid_ids.append(pid)
	for p in squad:
		if valid_ids.size() >= 11:
			break
		if not valid_ids.has(p.id):
			valid_ids.append(p.id)
	playing_xi_ids = valid_ids
	if captain_id == "" or not playing_xi_ids.has(captain_id):
		if not playing_xi_ids.is_empty():
			captain_id = playing_xi_ids[0]
	if wicketkeeper_id == "" or not playing_xi_ids.has(wicketkeeper_id):
		var best_wk := ""
		var best_score := -1
		for pid in playing_xi_ids:
			var p := get_player(pid)
			if p != null and p.wicketkeeping > best_score:
				best_score = p.wicketkeeping
				best_wk = pid
		wicketkeeper_id = best_wk

func to_dict() -> Dictionary:
	var squad_arr: Array = []
	for p in squad:
		squad_arr.append(p.to_dict())
	return {
		"id": id,
		"name": name,
		"short_code": short_code,
		"country": country,
		"category": category,
		"primary_color": primary_color.to_html(),
		"secondary_color": secondary_color.to_html(),
		"accent_color": accent_color.to_html(),
		"home_stadium_id": home_stadium_id,
		"league_id": league_id,
		"budget_remaining": budget_remaining,
		"squad": squad_arr,
		"playing_xi_ids": playing_xi_ids.duplicate(),
		"captain_id": captain_id,
		"vice_captain_id": vice_captain_id,
		"wicketkeeper_id": wicketkeeper_id,
		"team_stats": team_stats.duplicate(true)
	}

func from_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	name = str(d.get("name", "Team"))
	short_code = str(d.get("short_code", "TEM"))
	country = str(d.get("country", "INT"))
	category = int(d.get("category", TeamCategory.INTERNATIONAL_MEN))
	primary_color = Color.html(str(d.get("primary_color", "#1447a6")))
	secondary_color = Color.html(str(d.get("secondary_color", "#f2b826")))
	accent_color = Color.html(str(d.get("accent_color", "#ffffff")))
	home_stadium_id = str(d.get("home_stadium_id", "mumbai_marine"))
	league_id = str(d.get("league_id", ""))
	budget_remaining = int(d.get("budget_remaining", 10000000))
	squad.clear()
	if d.has("squad") and d["squad"] is Array:
		for item in d["squad"]:
			if item is Dictionary:
				squad.append(PlayerData.new(item))
	playing_xi_ids.clear()
	if d.has("playing_xi_ids") and d["playing_xi_ids"] is Array:
		for pid in d["playing_xi_ids"]:
			playing_xi_ids.append(str(pid))
	captain_id = str(d.get("captain_id", ""))
	vice_captain_id = str(d.get("vice_captain_id", ""))
	wicketkeeper_id = str(d.get("wicketkeeper_id", ""))
	if d.has("team_stats") and d["team_stats"] is Dictionary:
		team_stats = d["team_stats"].duplicate(true)
	ensure_valid_xi()
