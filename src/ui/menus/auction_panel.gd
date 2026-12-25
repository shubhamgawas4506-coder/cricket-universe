class_name AuctionPanel
extends Control

signal auction_completed_saved()

var db: WorldDatabase
var auction: AuctionEngine
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var user_team_opt: OptionButton
var lot_card_lbl: RichTextLabel
var purse_lbl: RichTextLabel
var log_lbl: RichTextLabel
var bid_btn: Button
var pass_btn: Button
var auto_btn: Button

func setup(p_db: WorldDatabase) -> void:
	db = p_db
	rng.randomize()
	_build_ui()
	_start_new_auction()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)

	var hdr := Label.new()
	hdr.text = "FRANCHISE MEGA AUCTION"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	top.add_child(hdr)

	user_team_opt = OptionButton.new()
	for t in db.get_teams_by_category(TeamData.TeamCategory.FRANCHISE):
		if t.league_id == "IPC":
			user_team_opt.add_item(t.name)
	top.add_child(user_team_opt)

	var reset_btn := Button.new()
	reset_btn.text = "Start New Auction"
	UITheme.style_primary_btn(reset_btn, UITheme.ACCENT_SKY)
	reset_btn.pressed.connect(_start_new_auction)
	top.add_child(reset_btn)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	var lot_card := UITheme.make_card()
	lot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(lot_card)
	lot_card_lbl = RichTextLabel.new()
	lot_card_lbl.bbcode_enabled = true
	lot_card.add_child(lot_card_lbl)

	var purse_card := UITheme.make_card()
	purse_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(purse_card)
	purse_lbl = RichTextLabel.new()
	purse_lbl.bbcode_enabled = true
	purse_card.add_child(purse_lbl)

	var log_card := UITheme.make_card()
	log_card.custom_minimum_size = Vector2(0, 115)
	root.add_child(log_card)
	log_lbl = RichTextLabel.new()
	log_lbl.bbcode_enabled = true
	log_card.add_child(log_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	root.add_child(btns)

	bid_btn = Button.new()
	bid_btn.text = "PLACE BID"
	bid_btn.custom_minimum_size = Vector2(200, 48)
	UITheme.style_primary_btn(bid_btn, UITheme.ACCENT_EMERALD)
	bid_btn.pressed.connect(_on_bid)
	btns.add_child(bid_btn)

	pass_btn = Button.new()
	pass_btn.text = "Pass / Hammer Lot"
	pass_btn.custom_minimum_size = Vector2(180, 48)
	pass_btn.pressed.connect(_on_pass)
	btns.add_child(pass_btn)

	auto_btn = Button.new()
	auto_btn.text = "Auto-Complete Auction"
	auto_btn.custom_minimum_size = Vector2(210, 48)
	UITheme.style_primary_btn(auto_btn, UITheme.ACCENT_GOLD)
	auto_btn.pressed.connect(_on_auto_complete)
	btns.add_child(auto_btn)

func _ipc_teams() -> Array[TeamData]:
	var arr: Array[TeamData] = []
	for t in db.get_teams_by_category(TeamData.TeamCategory.FRANCHISE):
		if t.league_id == "IPC":
			arr.append(t)
	return arr

func _start_new_auction() -> void:
	var fteams := _ipc_teams()
	var uid: String = fteams[clampi(user_team_opt.selected, 0, fteams.size() - 1)].id
	auction = AuctionEngine.new()
	auction.setup_auction(fteams, uid, [], rng)
	_refresh_view()

func _on_bid() -> void:
	if auction == null or auction.is_finished:
		return
	if auction.place_user_bid():
		auction.step_ai_bidding(rng)
	if auction.is_finished:
		_finish_and_save()
	_refresh_view()

func _on_pass() -> void:
	if auction == null or auction.is_finished:
		return
	auction.user_pass_lot()
	if auction.is_finished:
		_finish_and_save()
	_refresh_view()

func _on_auto_complete() -> void:
	if auction == null:
		return
	auction.auto_complete_remaining(rng)
	_finish_and_save()
	_refresh_view()

func _finish_and_save() -> void:
	var fteams := _ipc_teams()
	auction.apply_results_to_teams(fteams)
	LocalStorageManager.save_atomic("auction_last", {"log": auction.auction_log})
	auction_completed_saved.emit()

func _refresh_view() -> void:
	if auction == null:
		return
	var lot := auction.get_current_lot()
	if auction.is_finished or lot.is_empty():
		lot_card_lbl.text = "[b][color=#10b981]AUCTION COMPLETED![/color][/b]\nAll franchise squads & budgets have been updated offline."
		bid_btn.disabled = true
		pass_btn.disabled = true
		auto_btn.disabled = true
	else:
		var p: PlayerData = lot["player"]
		var leader := "Opening Base"
		if auction.highest_bidder_id != "":
			var lt: TeamData = db.teams.get(auction.highest_bidder_id, null)
			leader = lt.name if lt else auction.highest_bidder_id
		lot_card_lbl.text = "[b][color=#f59e0b]ON THE BLOCK (Lot %d / %d)[/color][/b]\n" % [auction.current_lot_index + 1, auction.auction_pool.size()]
		lot_card_lbl.text += "[b]%s[/b] (%s | %s%s)\n" % [p.full_name, lot["category"], p.nationality, " | OVERSEAS" if p.is_overseas else ""]
		lot_card_lbl.text += "OVR: [b]%d[/b] | BAT %d | BOWL %d | FLD %d\n\n" % [p.get_overall_rating(), p.get_batting_overall(), p.get_bowling_overall(), p.fielding]
		lot_card_lbl.text += "Base Price: $%.2fM\n" % (float(lot["base_price"]) / 1000000.0)
		lot_card_lbl.text += "Current Bid: [b][color=#10b981]$%.2fM[/color][/b] (%s)" % [float(auction.current_bid) / 1000000.0, leader]
		var next_amt := auction.current_bid if auction.highest_bidder_id == "" else auction.current_bid + auction.get_next_bid_increment()
		bid_btn.text = "BID $%.2fM" % (float(next_amt) / 1000000.0)
		bid_btn.disabled = not auction.can_team_bid(auction.user_team_id, next_amt)
		pass_btn.disabled = false
		auto_btn.disabled = false

	var plines: Array[String] = ["[b][color=#38bdf8]FRANCHISE PURSES & SQUADS[/color][/b]"]
	for tid in auction.franchises:
		var f: Dictionary = auction.franchises[tid]
		var you := " (YOU)" if tid == auction.user_team_id else ""
		plines.append("%-20s%s  $%5.2fM  Sq:%2d/18  OS:%d/%d" % [
			str(f["name"]), you, float(f["budget"]) / 1000000.0, f["squad"].size(), int(f["overseas_count"]), AuctionEngine.MAX_OVERSEAS
		])
	purse_lbl.text = "\n".join(plines)

	var rev := auction.auction_log.duplicate()
	rev.reverse()
	log_lbl.text = "[b]Gavel Feed:[/b]\n" + "\n".join(rev.slice(0, 5))
