class_name AuctionEngine
extends RefCounted

const TOTAL_PURSE := 12000000 # 12.0M purse per franchise
const MIN_SQUAD_SIZE := 15
const MAX_SQUAD_SIZE := 18
const MAX_OVERSEAS := 6
const RETENTION_COSTS := [1800000, 1400000, 1000000] # Up to 3 retentions

var franchises: Dictionary = {} # team_id -> {team_id, name, budget, squad: [PlayerData], overseas_count}
var user_team_id: String = ""
var auction_pool: Array[Dictionary] = [] # {player: PlayerData, base_price: int, valuation: int, category: String, status: String, sold_to: String, sold_price: int}
var current_lot_index: int = 0
var current_bid: int = 0
var highest_bidder_id: String = ""
var pass_teams: Dictionary = {} # team_id -> bool
var is_finished: bool = false
var auction_log: Array[String] = []

func setup_auction(teams: Array[TeamData], p_user_team_id: String, extra_players: Array[PlayerData], rng: RandomNumberGenerator) -> void:
	franchises.clear()
	auction_pool.clear()
	auction_log.clear()
	user_team_id = p_user_team_id
	current_lot_index = 0
	is_finished = false

	var pool_players: Array[PlayerData] = []
	for t in teams:
		var retained: Array[PlayerData] = []
		var budget := TOTAL_PURSE
		var ov_count := 0
		# Retain top 2 franchise stars automatically; release rest into auction pool!
		var sorted_squad := t.squad.duplicate()
		sorted_squad.sort_custom(func(a: PlayerData, b: PlayerData) -> bool: return a.get_overall_rating() > b.get_overall_rating())
		for i in range(sorted_squad.size()):
			var p: PlayerData = sorted_squad[i]
			if i < 2:
				retained.append(p)
				budget -= RETENTION_COSTS[i]
				if p.is_overseas:
					ov_count += 1
			else:
				pool_players.append(p)

		franchises[t.id] = {
			"team_id": t.id,
			"name": t.name,
			"budget": budget,
			"squad": retained,
			"overseas_count": ov_count
		}

	for ep in extra_players:
		pool_players.append(ep)

	# Build sorted marquee + role sets
	pool_players.sort_custom(func(a: PlayerData, b: PlayerData) -> bool: return a.get_overall_rating() > b.get_overall_rating())
	for p in pool_players:
		var ovr := p.get_overall_rating()
		var base := 200000
		if ovr >= 86: base = 1000000
		elif ovr >= 80: base = 500000
		elif ovr >= 74: base = 300000
		var val := clampi(base + (ovr - 65) * 85000 + rng.randi_range(-150000, 250000), base, 3400000)
		var cat := "BAT"
		match p.role:
			PlayerData.Role.BOWLER: cat = "BOWL"
			PlayerData.Role.ALL_ROUNDER: cat = "AR"
			PlayerData.Role.WICKETKEEPER: cat = "WK"
		auction_pool.append({
			"player": p,
			"base_price": base,
			"valuation": val,
			"category": cat,
			"status": "PENDING",
			"sold_to": "",
			"sold_price": 0
		})

	_prepare_current_lot()

func get_current_lot() -> Dictionary:
	if current_lot_index >= 0 and current_lot_index < auction_pool.size():
		return auction_pool[current_lot_index]
	return {}

func _prepare_current_lot() -> void:
	pass_teams.clear()
	highest_bidder_id = ""
	if current_lot_index >= auction_pool.size():
		is_finished = true
		return
	var lot := auction_pool[current_lot_index]
	current_bid = int(lot["base_price"])

func get_next_bid_increment() -> int:
	if current_bid < 500000:
		return 50000
	if current_bid < 1500000:
		return 100000
	return 200000

func can_team_bid(team_id: String, amount: int) -> bool:
	if not franchises.has(team_id):
		return false
	var f: Dictionary = franchises[team_id]
	var sq: Array = f["squad"]
	if sq.size() >= MAX_SQUAD_SIZE:
		return false
	var lot := get_current_lot()
	if lot.is_empty():
		return false
	var p: PlayerData = lot["player"]
	if p.is_overseas and int(f["overseas_count"]) >= MAX_OVERSEAS:
		return false
	# Reserve minimum 200k per remaining required squad slot
	var slots_still_needed := maxi(0, MIN_SQUAD_SIZE - sq.size() - 1)
	var min_reserve := slots_still_needed * 200000
	return int(f["budget"]) - amount >= min_reserve

func place_user_bid() -> bool:
	if is_finished:
		return false
	var bid_amt := current_bid if highest_bidder_id == "" else current_bid + get_next_bid_increment()
	if not can_team_bid(user_team_id, bid_amt):
		return false
	current_bid = bid_amt
	highest_bidder_id = user_team_id
	pass_teams.erase(user_team_id)
	return true

func step_ai_bidding(rng: RandomNumberGenerator) -> Dictionary:
	if is_finished:
		return {"action": "FINISHED"}
	var lot := get_current_lot()
	if lot.is_empty():
		is_finished = true
		return {"action": "FINISHED"}

	var next_amt := current_bid if highest_bidder_id == "" else current_bid + get_next_bid_increment()
	var val := int(lot["valuation"])
	var candidates: Array[String] = []
	for tid in franchises:
		if tid == user_team_id or tid == highest_bidder_id or pass_teams.has(tid):
			continue
		if can_team_bid(tid, next_amt):
			var f: Dictionary = franchises[tid]
			var need_bonus := 1.20 if f["squad"].size() < 11 else 1.0
			if float(next_amt) <= float(val) * need_bonus * rng.randf_range(0.88, 1.15):
				candidates.append(tid)

	if candidates.is_empty():
		# No AI willing to outbid -> gavel if someone holds highest bid (or user passed)
		if highest_bidder_id != "" and (highest_bidder_id == user_team_id or pass_teams.has(user_team_id)):
			return resolve_current_lot()
		elif highest_bidder_id == "" and pass_teams.has(user_team_id):
			return resolve_current_lot()
		return {"action": "WAITING_USER"}

	var chosen: String = candidates[rng.randi() % candidates.size()]
	current_bid = next_amt
	highest_bidder_id = chosen
	return {"action": "AI_BID", "team_id": chosen, "bid": current_bid}

func user_pass_lot() -> Dictionary:
	pass_teams[user_team_id] = true
	# Let AI resolve remaining bids on this lot automatically
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(current_lot_index) + current_bid
	for _i in range(20):
		var r := step_ai_bidding(rng)
		if r["action"] in ["SOLD", "UNSOLD", "FINISHED"]:
			return r
	return resolve_current_lot()

func resolve_current_lot() -> Dictionary:
	if is_finished or current_lot_index >= auction_pool.size():
		is_finished = true
		return {"action": "FINISHED"}
	var lot := auction_pool[current_lot_index]
	var p: PlayerData = lot["player"]
	var res := {}

	if highest_bidder_id != "" and can_team_bid(highest_bidder_id, current_bid):
		var f: Dictionary = franchises[highest_bidder_id]
		f["budget"] = int(f["budget"]) - current_bid
		f["squad"].append(p)
		if p.is_overseas:
			f["overseas_count"] = int(f["overseas_count"]) + 1
		lot["status"] = "SOLD"
		lot["sold_to"] = highest_bidder_id
		lot["sold_price"] = current_bid
		auction_log.append("SOLD: %s to %s for $%.2fM" % [p.full_name, f["name"], float(current_bid) / 1000000.0])
		res = {"action": "SOLD", "player": p.full_name, "team_id": highest_bidder_id, "price": current_bid}
	else:
		lot["status"] = "UNSOLD"
		auction_log.append("UNSOLD: %s" % p.full_name)
		res = {"action": "UNSOLD", "player": p.full_name}

	current_lot_index += 1
	_prepare_current_lot()
	return res

func auto_complete_remaining(rng: RandomNumberGenerator) -> void:
	var guard := 0
	while not is_finished and guard < 2000:
		user_pass_lot()
		guard += 1

func apply_results_to_teams(teams: Array[TeamData]) -> void:
	for t in teams:
		if franchises.has(t.id):
			var f: Dictionary = franchises[t.id]
			var new_sq: Array[PlayerData] = []
			for p in f["squad"]:
				new_sq.append(p)
			t.squad = new_sq
			t.budget_remaining = int(f["budget"])
			t.playing_xi_ids.clear()
			t.ensure_valid_xi()
