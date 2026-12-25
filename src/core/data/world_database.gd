class_name WorldDatabase
extends RefCounted

var teams: Dictionary = {} # team_id -> TeamData
var stadiums: Dictionary = {} # stadium_id -> Dictionary
var competitions: Array[Dictionary] = []
var user_profile: Dictionary = {}
var initialized: bool = false

static func create_default_database() -> WorldDatabase:
	var db := WorldDatabase.new()
	db.initialize_defaults()
	return db

func initialize_defaults() -> void:
	if initialized:
		return
	teams.clear()
	stadiums.clear()
	competitions.clear()
	_build_stadiums()
	_build_international_teams()
	_build_franchise_leagues()
	_build_competitions()
	user_profile = {
		"manager_name": "Skipper",
		"matches_played": 0,
		"matches_won": 0,
		"total_runs_hit": 0,
		"total_wickets_taken": 0,
		"highest_score": 0,
		"achievements": []
	}
	initialized = true

func _build_stadiums() -> void:
	var list := [
		{"id": "mumbai_marine", "name": "Marine Bay Stadium", "city": "Mumbai", "country": "IND", "boundary_x": 66.0, "boundary_z": 68.0, "pitch_bias": "FLAT", "stand_color": "#1d4ed8", "capacity": 45000},
		{"id": "melbourne_arena", "name": "Yarra Cricket Coliseum", "city": "Melbourne", "country": "AUS", "boundary_x": 74.0, "boundary_z": 76.0, "pitch_bias": "HARD", "stand_color": "#0f766e", "capacity": 85000},
		{"id": "london_pavilion", "name": "St. John's Royal Pavilion", "city": "London", "country": "ENG", "boundary_x": 65.0, "boundary_z": 67.0, "pitch_bias": "GREEN", "stand_color": "#7c2d12", "capacity": 31000},
		{"id": "capetown_peak", "name": "Table Mountain Oval", "city": "Cape Town", "country": "SA", "boundary_x": 67.0, "boundary_z": 69.0, "pitch_bias": "GREEN", "stand_color": "#047857", "capacity": 28000},
		{"id": "kolkata_east", "name": "Hooghly Grand Ground", "city": "Kolkata", "country": "IND", "boundary_x": 68.0, "boundary_z": 70.0, "pitch_bias": "BALANCED", "stand_color": "#4338ca", "capacity": 68000},
		{"id": "lahore_dome", "name": "Ravi Heritage Stadium", "city": "Lahore", "country": "PAK", "boundary_x": 68.0, "boundary_z": 70.0, "pitch_bias": "FLAT", "stand_color": "#15803d", "capacity": 35000},
		{"id": "galle_fort", "name": "Fortress Coast Oval", "city": "Galle", "country": "SL", "boundary_x": 64.0, "boundary_z": 65.0, "pitch_bias": "DUSTY", "stand_color": "#0369a1", "capacity": 22000},
		{"id": "dubai_ring", "name": "Desert Ring Arena", "city": "Dubai", "country": "UAE", "boundary_x": 69.0, "boundary_z": 71.0, "pitch_bias": "DUSTY", "stand_color": "#b45309", "capacity": 25000},
		{"id": "kingston_bay", "name": "Calypso Bay Park", "city": "Bridgetown", "country": "WI", "boundary_x": 66.0, "boundary_z": 67.0, "pitch_bias": "HARD", "stand_color": "#881337", "capacity": 24000},
		{"id": "kathmandu_valley", "name": "Himalayan Valley Ground", "city": "Kathmandu", "country": "NEP", "boundary_x": 64.0, "boundary_z": 65.0, "pitch_bias": "BALANCED", "stand_color": "#be123c", "capacity": 20000}
	]
	for st in list:
		stadiums[st["id"]] = st

func _build_international_teams() -> void:
	# 24 nations (Men's & Women's squads via unified TeamData)
	var nations := [
		{"code": "IND", "name": "India", "tier": 90, "pcol": "#1352b8", "scol": "#ff7a00", "stad": "mumbai_marine", "region": "SOUTH_ASIA"},
		{"code": "AUS", "name": "Australia", "tier": 89, "pcol": "#eab308", "scol": "#14532d", "stad": "melbourne_arena", "region": "OCEANIA"},
		{"code": "ENG", "name": "England", "tier": 87, "pcol": "#1e3a8a", "scol": "#dc2626", "stad": "london_pavilion", "region": "EUROPE"},
		{"code": "NZ", "name": "New Zealand", "tier": 86, "pcol": "#18181b", "scol": "#e4e4e7", "stad": "melbourne_arena", "region": "OCEANIA"},
		{"code": "SA", "name": "South Africa", "tier": 86, "pcol": "#15803d", "scol": "#facc15", "stad": "capetown_peak", "region": "AFRICA"},
		{"code": "PAK", "name": "Pakistan", "tier": 84, "pcol": "#166534", "scol": "#bef264", "stad": "lahore_dome", "region": "SOUTH_ASIA"},
		{"code": "SL", "name": "Sri Lanka", "tier": 81, "pcol": "#1d4ed8", "scol": "#f59e0b", "stad": "galle_fort", "region": "SOUTH_ASIA"},
		{"code": "BAN", "name": "Bangladesh", "tier": 80, "pcol": "#047857", "scol": "#dc2626", "stad": "kolkata_east", "region": "SOUTH_ASIA"},
		{"code": "AFG", "name": "Afghanistan", "tier": 81, "pcol": "#1e40af", "scol": "#dc2626", "stad": "dubai_ring", "region": "CENTRAL_ASIA"},
		{"code": "WI", "name": "West Indies", "tier": 82, "pcol": "#7f1d1d", "scol": "#fbbf24", "stad": "kingston_bay", "region": "CARIBBEAN"},
		{"code": "ZIM", "name": "Zimbabwe", "tier": 75, "pcol": "#b91c1c", "scol": "#facc15", "stad": "capetown_peak", "region": "AFRICA"},
		{"code": "IRE", "name": "Ireland", "tier": 76, "pcol": "#16a34a", "scol": "#f8fafc", "stad": "london_pavilion", "region": "EUROPE"},
		{"code": "NEP", "name": "Nepal", "tier": 74, "pcol": "#1e3a8a", "scol": "#e11d48", "stad": "kathmandu_valley", "region": "SOUTH_ASIA"},
		{"code": "NED", "name": "Netherlands", "tier": 74, "pcol": "#ea580c", "scol": "#1e3a8a", "stad": "london_pavilion", "region": "EUROPE"},
		{"code": "SCO", "name": "Scotland", "tier": 74, "pcol": "#312e81", "scol": "#ec4899", "stad": "london_pavilion", "region": "EUROPE"},
		{"code": "USA", "name": "USA", "tier": 73, "pcol": "#1e3a8a", "scol": "#ef4444", "stad": "kingston_bay", "region": "AMERICAS"},
		{"code": "UAE", "name": "UAE", "tier": 72, "pcol": "#334155", "scol": "#dc2626", "stad": "dubai_ring", "region": "ARABIA"},
		{"code": "OMA", "name": "Oman", "tier": 70, "pcol": "#b91c1c", "scol": "#16a34a", "stad": "dubai_ring", "region": "ARABIA"},
		{"code": "NAM", "name": "Namibia", "tier": 71, "pcol": "#1d4ed8", "scol": "#dc2626", "stad": "capetown_peak", "region": "AFRICA"},
		{"code": "CAN", "name": "Canada", "tier": 69, "pcol": "#dc2626", "scol": "#f8fafc", "stad": "kingston_bay", "region": "AMERICAS"},
		{"code": "HK", "name": "Hong Kong", "tier": 68, "pcol": "#be123c", "scol": "#f1f5f9", "stad": "dubai_ring", "region": "EAST_ASIA"},
		{"code": "PNG", "name": "Papua New Guinea", "tier": 67, "pcol": "#991b1b", "scol": "#facc15", "stad": "melbourne_arena", "region": "OCEANIA"},
		{"code": "KEN", "name": "Kenya", "tier": 66, "pcol": "#15803d", "scol": "#18181b", "stad": "capetown_peak", "region": "AFRICA"},
		{"code": "UGA", "name": "Uganda", "tier": 66, "pcol": "#facc15", "scol": "#991b1b", "stad": "capetown_peak", "region": "AFRICA"}
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225

	for n in nations:
		for gender in ["M", "W"]:
			var suffix := "_M" if gender == "M" else "_W"
			var t := TeamData.new()
			t.id = "int_%s%s" % [n["code"].to_lower(), suffix.to_lower()]
			t.name = "%s%s" % [n["name"], " Women" if gender == "W" else ""]
			t.short_code = n["code"] + ("W" if gender == "W" else "")
			t.country = n["code"]
			t.category = TeamData.TeamCategory.INTERNATIONAL_MEN if gender == "M" else TeamData.TeamCategory.INTERNATIONAL_WOMEN
			t.primary_color = Color.html(n["pcol"])
			t.secondary_color = Color.html(n["scol"])
			t.home_stadium_id = n["stad"]
			t.squad = _generate_squad(rng, n["code"], gender, int(n["tier"]), n["region"], t.id)
			t.ensure_valid_xi()
			teams[t.id] = t

func _build_franchise_leagues() -> void:
	var franchises := [
		# Indian Premier Crown (IPC)
		{"id": "fr_mum", "name": "Mumbai Mariners", "code": "MUM", "league": "IPC", "country": "IND", "tier": 86, "pcol": "#0284c7", "scol": "#facc15", "stad": "mumbai_marine"},
		{"id": "fr_che", "name": "Chennai Royals", "code": "CHE", "league": "IPC", "country": "IND", "tier": 86, "pcol": "#eab308", "scol": "#1d4ed8", "stad": "galle_fort"},
		{"id": "fr_blr", "name": "Bengaluru Titans", "code": "BLR", "league": "IPC", "country": "IND", "tier": 85, "pcol": "#dc2626", "scol": "#18181b", "stad": "mumbai_marine"},
		{"id": "fr_kol", "name": "Kolkata Cavaliers", "code": "KOL", "league": "IPC", "country": "IND", "tier": 85, "pcol": "#581c87", "scol": "#fbbf24", "stad": "kolkata_east"},
		{"id": "fr_del", "name": "Delhi Mavericks", "code": "DEL", "league": "IPC", "country": "IND", "tier": 83, "pcol": "#1d4ed8", "scol": "#ef4444", "stad": "kolkata_east"},
		{"id": "fr_hyd", "name": "Hyderabad Phoenix", "code": "HYD", "league": "IPC", "country": "IND", "tier": 84, "pcol": "#ea580c", "scol": "#18181b", "stad": "mumbai_marine"},
		{"id": "fr_raj", "name": "Jaipur Monarchs", "code": "JAI", "league": "IPC", "country": "IND", "tier": 83, "pcol": "#db2777", "scol": "#1e3a8a", "stad": "mumbai_marine"},
		{"id": "fr_pun", "name": "Punjab Lions", "code": "PUN", "league": "IPC", "country": "IND", "tier": 82, "pcol": "#b91c1c", "scol": "#cbd5e1", "stad": "lahore_dome"},
		# Southern Big Slam (SBS - Australia)
		{"id": "fr_syd", "name": "Sydney Harbour", "code": "SYD", "league": "SBS", "country": "AUS", "tier": 84, "pcol": "#ec4899", "scol": "#0f172a", "stad": "melbourne_arena"},
		{"id": "fr_mel", "name": "Melbourne Meteors", "code": "MEL", "league": "SBS", "country": "AUS", "tier": 84, "pcol": "#16a34a", "scol": "#f8fafc", "stad": "melbourne_arena"},
		{"id": "fr_per", "name": "Perth Blazers", "code": "PER", "league": "SBS", "country": "AUS", "tier": 85, "pcol": "#ea580c", "scol": "#18181b", "stad": "melbourne_arena"},
		{"id": "fr_bri", "name": "Brisbane Thunder", "code": "BRI", "league": "SBS", "country": "AUS", "tier": 82, "pcol": "#0ea5e9", "scol": "#0c4a6e", "stad": "melbourne_arena"},
		# Northern Super League (NSL - Pakistan)
		{"id": "fr_lah", "name": "Lahore Falcons", "code": "LAH", "league": "NSL", "country": "PAK", "tier": 83, "pcol": "#16a34a", "scol": "#facc15", "stad": "lahore_dome"},
		{"id": "fr_kar", "name": "Karachi Comets", "code": "KAR", "league": "NSL", "country": "PAK", "tier": 82, "pcol": "#1d4ed8", "scol": "#ef4444", "stad": "lahore_dome"},
		{"id": "fr_isl", "name": "Islamabad Eagles", "code": "ISL", "league": "NSL", "country": "PAK", "tier": 83, "pcol": "#b91c1c", "scol": "#fbbf24", "stad": "lahore_dome"},
		{"id": "fr_mul", "name": "Multan Sultans-X", "code": "MUL", "league": "NSL", "country": "PAK", "tier": 82, "pcol": "#065f46", "scol": "#0ea5e9", "stad": "lahore_dome"},
		# Cape T20 (SA), Island Bash (WI), Albion Hundred (ENG), Desert League (UAE), Bengal Cup (BAN)
		{"id": "fr_cpt", "name": "Cape Town Surge", "code": "CPT", "league": "CT20", "country": "SA", "tier": 83, "pcol": "#0284c7", "scol": "#f59e0b", "stad": "capetown_peak"},
		{"id": "fr_jhb", "name": "Jo'burg Royals", "code": "JHB", "league": "CT20", "country": "SA", "tier": 82, "pcol": "#eab308", "scol": "#18181b", "stad": "capetown_peak"},
		{"id": "fr_trn", "name": "Trinidad Riders", "code": "TRN", "league": "ICB", "country": "WI", "tier": 82, "pcol": "#991b1b", "scol": "#18181b", "stad": "kingston_bay"},
		{"id": "fr_bar", "name": "Barbados Tridents-X", "code": "BAR", "league": "ICB", "country": "WI", "tier": 81, "pcol": "#db2777", "scol": "#0f172a", "stad": "kingston_bay"},
		{"id": "fr_lon", "name": "London Knights", "code": "LON", "league": "AHC", "country": "ENG", "tier": 83, "pcol": "#1e3a8a", "scol": "#38bdf8", "stad": "london_pavilion"},
		{"id": "fr_man", "name": "Manchester Sparks", "code": "MAN", "league": "AHC", "country": "ENG", "tier": 82, "pcol": "#18181b", "scol": "#f43f5e", "stad": "london_pavilion"},
		{"id": "fr_dub", "name": "Dubai Monarchs", "code": "DUB", "league": "EDL", "country": "UAE", "tier": 81, "pcol": "#b45309", "scol": "#fef08a", "stad": "dubai_ring"},
		{"id": "fr_dha", "name": "Dhaka Vikings", "code": "DHA", "league": "BPC", "country": "BAN", "tier": 80, "pcol": "#047857", "scol": "#f43f5e", "stad": "kolkata_east"}
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 9876543
	for f in franchises:
		var t := TeamData.new()
		t.id = f["id"]
		t.name = f["name"]
		t.short_code = f["code"]
		t.country = f["country"]
		t.league_id = f["league"]
		t.category = TeamData.TeamCategory.FRANCHISE
		t.primary_color = Color.html(f["pcol"])
		t.secondary_color = Color.html(f["scol"])
		t.home_stadium_id = f["stad"]
		t.budget_remaining = 12000000
		var region := _region_for_country(f["country"])
		t.squad = _generate_squad(rng, f["country"], "M", int(f["tier"]), region, t.id, true)
		t.ensure_valid_xi()
		teams[t.id] = t

func _build_competitions() -> void:
	competitions = [
		{
			"id": "comp_world_t20",
			"name": "World Cricket T20 Cup",
			"format": MatchFormat.FormatType.T20,
			"type": "KNOCKOUT_LEAGUE",
			"team_ids": ["int_ind_m", "int_aus_m", "int_eng_m", "int_nz_m", "int_sa_m", "int_pak_m", "int_sl_m", "int_wi_m"]
		},
		{
			"id": "comp_odi_champ",
			"name": "Champions ODI Series",
			"format": MatchFormat.FormatType.ODI,
			"type": "ROUND_ROBIN",
			"team_ids": ["int_ind_m", "int_aus_m", "int_eng_m", "int_nz_m", "int_sa_m", "int_pak_m"]
		},
		{
			"id": "comp_womens_cup",
			"name": "Women's World T20 Trophy",
			"format": MatchFormat.FormatType.T20,
			"type": "ROUND_ROBIN",
			"team_ids": ["int_ind_w", "int_aus_w", "int_eng_w", "int_nz_w", "int_sa_w", "int_wi_w"]
		},
		{
			"id": "comp_ipc_league",
			"name": "Indian Premier Crown (IPC)",
			"format": MatchFormat.FormatType.T20,
			"type": "FRANCHISE_LEAGUE",
			"team_ids": ["fr_mum", "fr_che", "fr_blr", "fr_kol", "fr_del", "fr_hyd", "fr_raj", "fr_pun"]
		},
		{
			"id": "comp_sbs_league",
			"name": "Southern Big Slam (SBS)",
			"format": MatchFormat.FormatType.T20,
			"type": "FRANCHISE_LEAGUE",
			"team_ids": ["fr_syd", "fr_mel", "fr_per", "fr_bri"]
		},
		{
			"id": "comp_hundred_cup",
			"name": "Albion 100-Ball Cup",
			"format": MatchFormat.FormatType.HUNDRED,
			"type": "ROUND_ROBIN",
			"team_ids": ["fr_lon", "fr_man", "int_eng_m", "int_ire_m"]
		},
		{
			"id": "comp_test_shield",
			"name": "World Test Championship",
			"format": MatchFormat.FormatType.TEST,
			"type": "ROUND_ROBIN",
			"team_ids": ["int_ind_m", "int_aus_m", "int_eng_m", "int_sa_m"]
		}
	]

func get_teams_by_category(cat: int) -> Array[TeamData]:
	var res: Array[TeamData] = []
	for tid in teams:
		var t: TeamData = teams[tid]
		if t.category == cat:
			res.append(t)
	res.sort_custom(func(a: TeamData, b: TeamData) -> bool: return a.name < b.name)
	return res

func get_all_teams() -> Array[TeamData]:
	var res: Array[TeamData] = []
	for tid in teams:
		res.append(teams[tid])
	res.sort_custom(func(a: TeamData, b: TeamData) -> bool: return a.name < b.name)
	return res

func _region_for_country(code: String) -> String:
	match code:
		"IND", "PAK", "SL", "BAN", "NEP": return "SOUTH_ASIA"
		"AUS", "NZ", "PNG": return "OCEANIA"
		"ENG", "IRE", "NED", "SCO": return "EUROPE"
		"SA", "ZIM", "NAM", "KEN", "UGA": return "AFRICA"
		"WI": return "CARIBBEAN"
		"AFG", "UAE", "OMA": return "ARABIA"
		_: return "AMERICAS"

func _generate_squad(rng: RandomNumberGenerator, country: String, gender: String, tier: int, region: String, team_id: String, include_overseas: bool = false) -> Array[PlayerData]:
	var squad: Array[PlayerData] = []
	# 15-player balanced squad:
	# 0-4: Top/Middle Batters (1 opener LHB, 1 opener RHB, 3 middle)
	# 5: Wicketkeeper-Batter
	# 6-7: All-Rounders (1 pace AR, 1 spin AR)
	# 8-10: Frontline Bowlers (2 pace, 1 spinner)
	# 11-14: Bench (backup batter, backup wk, backup pacer, backup spinner)
	var roles := [
		PlayerData.Role.BATTER, PlayerData.Role.BATTER, PlayerData.Role.BATTER, PlayerData.Role.BATTER, PlayerData.Role.BATTER,
		PlayerData.Role.WICKETKEEPER,
		PlayerData.Role.ALL_ROUNDER, PlayerData.Role.ALL_ROUNDER,
		PlayerData.Role.BOWLER, PlayerData.Role.BOWLER, PlayerData.Role.BOWLER,
		PlayerData.Role.BATTER, PlayerData.Role.WICKETKEEPER, PlayerData.Role.BOWLER, PlayerData.Role.BOWLER
	]
	var used_names := {}

	for idx in range(15):
		var p := PlayerData.new()
		p.id = "%s_p%02d" % [team_id, idx + 1]
		p.gender = gender
		p.nationality = country
		p.is_overseas = include_overseas and (idx in [2, 6, 9, 13])
		var ov_regions: Array[String] = ["OCEANIA", "CARIBBEAN", "AFRICA", "EUROPE"]
		var name_region: String = region if not p.is_overseas else ov_regions[idx % 4]
		var full := _pick_unique_name(rng, name_region, gender, used_names)
		p.full_name = full
		var parts := full.split(" ")
		p.short_name = ("%s. %s" % [parts[0].substr(0, 1), parts[1]]) if parts.size() >= 2 else full
		p.age = rng.randi_range(20, 34)
		p.role = roles[idx]
		p.batting_hand = PlayerData.Hand.LEFT if (idx in [0, 4, 7, 11]) else PlayerData.Hand.RIGHT
		p.jersey_number = ((idx * 7 + rng.randi_range(1, 9)) % 98) + 1
		p.height_m = rng.randf_range(1.66, 1.92) if gender == "M" else rng.randf_range(1.58, 1.79)
		p.skin_tone = _skin_for_region(name_region, rng)

		var base := clampi(tier + rng.randi_range(-6, 5) - (3 if idx >= 11 else 0), 50, 96)
		var spd_scale := 0 if gender == "M" else -10

		match p.role:
			PlayerData.Role.BATTER:
				p.batting_technique = clampi(base + rng.randi_range(0, 6), 45, 98)
				p.shot_timing = clampi(base + rng.randi_range(-2, 7), 45, 98)
				p.power = clampi(base + rng.randi_range(-5, 8), 40, 98)
				p.footwork = clampi(base + rng.randi_range(-2, 6), 45, 97)
				p.aggression = rng.randi_range(55, 90)
				p.composure = clampi(base + rng.randi_range(-4, 6), 45, 96)
				p.bowling_style = PlayerData.BowlingStyle.NONE if idx < 4 else PlayerData.BowlingStyle.RIGHT_ARM_OFF_SPIN
				p.bowling_speed = 42
				p.bowling_accuracy = 45
			PlayerData.Role.WICKETKEEPER:
				p.batting_technique = clampi(base - 2, 45, 95)
				p.shot_timing = clampi(base, 45, 96)
				p.power = clampi(base + rng.randi_range(-3, 7), 45, 95)
				p.footwork = clampi(base, 45, 95)
				p.wicketkeeping = clampi(base + rng.randi_range(4, 10), 65, 98)
				p.catching = clampi(base + 8, 65, 98)
				p.bowling_style = PlayerData.BowlingStyle.NONE
			PlayerData.Role.ALL_ROUNDER:
				p.batting_technique = clampi(base - 4, 45, 92)
				p.shot_timing = clampi(base - 2, 45, 93)
				p.power = clampi(base + rng.randi_range(0, 10), 50, 97)
				p.bowling_style = PlayerData.BowlingStyle.RIGHT_ARM_MEDIUM if idx == 6 else PlayerData.BowlingStyle.LEFT_ARM_ORTHODOX
				p.bowling_speed = clampi(base - 3 + spd_scale, 45, 90)
				p.bowling_accuracy = clampi(base - 2, 48, 94)
				p.swing = clampi(base, 45, 92) if idx == 6 else 35
				p.spin = clampi(base, 45, 93) if idx == 7 else 30
				p.variations = clampi(base, 45, 92)
			PlayerData.Role.BOWLER:
				p.batting_technique = rng.randi_range(24, 52)
				p.shot_timing = rng.randi_range(25, 55)
				p.power = rng.randi_range(35, 72)
				if idx in [8, 9, 13]:
					p.bowling_style = PlayerData.BowlingStyle.LEFT_ARM_FAST if idx == 9 else PlayerData.BowlingStyle.RIGHT_ARM_FAST
					p.bowling_speed = clampi(base + rng.randi_range(2, 10) + spd_scale, 55, 98)
					p.swing = clampi(base + rng.randi_range(-2, 8), 50, 97)
					p.spin = 20
				else:
					p.bowling_style = PlayerData.BowlingStyle.RIGHT_ARM_LEG_SPIN if idx == 10 else PlayerData.BowlingStyle.RIGHT_ARM_OFF_SPIN
					p.bowling_speed = clampi(62 + spd_scale, 40, 82)
					p.spin = clampi(base + rng.randi_range(2, 9), 55, 98)
					p.swing = 25
				p.bowling_accuracy = clampi(base + rng.randi_range(-2, 7), 50, 97)
				p.variations = clampi(base + rng.randi_range(-2, 8), 50, 96)

		p.fielding = clampi(base + rng.randi_range(-6, 6), 45, 96)
		p.catching = clampi(maxi(p.catching, base + rng.randi_range(-5, 6)), 45, 97)
		p.throwing = clampi(base + rng.randi_range(-5, 7), 45, 96)
		p.stamina = rng.randi_range(68, 95)
		p.fitness = rng.randi_range(72, 96)
		p.form = rng.randi_range(58, 92)
		p.potential = clampi(base + rng.randi_range(2, 10), 60, 99)
		p.leadership = rng.randi_range(70, 95) if idx == 0 else rng.randi_range(35, 82)
		p.contract_value = clampi((p.get_overall_rating() - 40) * 35000, 100000, 2200000)
		squad.append(p)
	return squad

func _skin_for_region(region: String, rng: RandomNumberGenerator) -> Color:
	match region:
		"SOUTH_ASIA":
			return [Color("#a46e48"), Color("#8e5b3a"), Color("#b8825a")][rng.randi() % 3]
		"OCEANIA", "EUROPE", "AMERICAS":
			return [Color("#e0b193"), Color("#d29e7d"), Color("#c48b69")][rng.randi() % 3]
		"AFRICA", "CARIBBEAN":
			return [Color("#68412b"), Color("#543320"), Color("#7c4f35")][rng.randi() % 3]
		_:
			return [Color("#bc8863"), Color("#a5724e")][rng.randi() % 2]

func _pick_unique_name(rng: RandomNumberGenerator, region: String, gender: String, used: Dictionary) -> String:
	var first_m := {
		"SOUTH_ASIA": ["Aarav", "Vihaan", "Rohan", "Kabir", "Ishaan", "Arjun", "Dev", "Zaid", "Hamza", "Bilal", "Kusal", "Tariq", "Sohan", "Pranav", "Nikhil", "Siddharth"],
		"OCEANIA": ["Liam", "Mitchell", "Cooper", "Lachlan", "Jack", "Noah", "Callum", "Trent", "Kane", "Marcus", "Cameron", "Nathan", "Ethan", "Riley", "Brodie", "Harrison"],
		"EUROPE": ["Oliver", "Harry", "George", "Charlie", "Alfie", "Max", "Lorcan", "Bas", "Kyle", "Scott", "Theo", "Seb", "Freddie", "Toby", "Oscar", "Jude"],
		"AFRICA": ["Kagiso", "Aiden", "Lungi", "Temba", "Rassie", "Sikandar", "Ryan", "Sean", "Marco", "Gerhard", "Tristan", "David", "Brian", "Collins", "Blessing", "Craig"],
		"CARIBBEAN": ["Shai", "Nicholas", "Jason", "Andre", "Rovman", "Alzarri", "Brandon", "Shimron", "Akeal", "Kyle", "Romario", "Gudakesh", "Sherfane", "Evyn", "Kieran", "Obed"],
		"ARABIA": ["Rashid", "Noor", "Tariq", "Fazal", "Azmat", "Ibrahim", "Rahman", "Mujeeb", "Zeeshan", "Bilal", "Waseem", "Ayan", "Junaid", "Karim", "Hashmat", "Riaz"],
		"AMERICAS": ["Aaron", "Steven", "Corey", "Saurabh", "Monank", "Nosthush", "Nitish", "Harmeet", "Navneet", "Saad", "Dillon", "Jeremy", "Shayan", "Milind", "Jasdeep", "Rayyan"]
	}
	var first_w := {
		"SOUTH_ASIA": ["Smriti", "Harman", "Shafali", "Jemimah", "Deepti", "Nida", "Fatima", "Chamari", "Nigar", "Rubina", "Sita", "Pooja", "Radha", "Ananya", "Meera", "Kavya"],
		"OCEANIA": ["Alyssa", "Ellyse", "Beth", "Tahlia", "Ashleigh", "Megan", "Sophie", "Amelia", "Suzie", "Lea", "Georgia", "Phoebe", "Annabel", "Alana", "Jess", "Grace"],
		"EUROPE": ["Heather", "Nat", "Sophie", "Alice", "Danni", "Amy", "Gaby", "Orla", "Babette", "Iris", "Kathryn", "Sarah", "Maia", "Freya", "Lauren", "Kate"],
		"AFRICA": ["Laura", "Marizanne", "Tazmin", "Chloe", "Nadine", "Ayabonga", "Nonkululeko", "Mary", "Josephine", "Precious", "Kelis", "Sune", "Anneke", "Sinalo", "Janet", "Queentor"],
		"CARIBBEAN": ["Hayley", "Stafanie", "Deandra", "Shemaine", "Chinelle", "Afy", "Qiana", "Rashada", "Zaida", "Karishma", "Shabika", "Shamilia", "Cherry", "Aaliyah", "Mandy", "Nerissa"],
		"ARABIA": ["Esha", "Theertha", "Kavisha", "Khushi", "Samaira", "Lavanya", "Vaishnavi", "Priyanka", "Sakshi", "Fiza", "Hina", "Nadia", "Sana", "Amina", "Zara", "Maya"],
		"AMERICAS": ["Sindhu", "Gargi", "Anika", "Dishani", "Ritu", "Lisa", "Aditi", "Jessica", "Sania", "Tara", "Maya", "Kiran", "Chloe", "Nadia", "Priya", "Elena"]
	}
	var lasts := {
		"SOUTH_ASIA": ["Sharma", "Verma", "Patel", "Nair", "Kulkarni", "Gill", "Khan", "Afridi", "Raza", "Mendis", "Perera", "Hasan", "Rahman", "Malla", "Karki", "Iyer"],
		"OCEANIA": ["Marsh", "Head", "Cummins", "Starc", "Zampa", "Inglis", "Williamson", "Conway", "Santner", "Boult", "Phillips", "Henry", "Carey", "Green", "Abbott", "Maxwell"],
		"EUROPE": ["Brook", "Root", "Stokes", "Buttler", "Archer", "Wood", "Tector", "Stirling", "Adair", "Edwards", "Ackermann", "Berrington", "Watt", "Currie", "Duckett", "Livingstone"],
		"AFRICA": ["Markram", "Rabada", "Ngidi", "Bavuma", "Miller", "Klaasen", "Jansen", "Williams", "Raza", "Muzarabani", "Erasmus", "Smit", "Trumpelmann", "Wiese", "Nortje", "Maharaj"],
		"CARIBBEAN": ["Hope", "Pooran", "Holder", "Russell", "Powell", "Joseph", "Hetmyer", "King", "Hosein", "Mayers", "Shepherd", "Motie", "Rutherford", "Lewis", "Thomas", "Chase"],
		"ARABIA": ["Khan", "Zadran", "Gurbaz", "Omarzai", "Farooqi", "Nabi", "Ahmad", "Waseem", "Kaleem", "Ilyas", "Maqsood", "Bilal", "Shah", "Al-Harthi", "Ali", "Siddiqui"],
		"AMERICAS": ["Jones", "Taylor", "Patel", "Netravalkar", "Kumar", "Kenjige", "Zafar", "Dhaliwal", "Kirton", "Heyliger", "Sana", "Movva", "Singh", "Bhatia", "Gordon", "Johnson"]
	}
	var pool_f: Array = (first_m.get(region, first_m["EUROPE"]) if gender == "M" else first_w.get(region, first_w["EUROPE"]))
	var pool_l: Array = lasts.get(region, lasts["EUROPE"])
	for _attempt in range(30):
		var candidate := "%s %s" % [pool_f[rng.randi() % pool_f.size()], pool_l[rng.randi() % pool_l.size()]]
		if not used.has(candidate):
			used[candidate] = true
			return candidate
	var fallback := "%s %s %d" % [pool_f[0], pool_l[0], used.size() + 1]
	used[fallback] = true
	return fallback
