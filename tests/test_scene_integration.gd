class_name TestSceneIntegration
extends RefCounted

static func run(t: TestAssert, tree: SceneTree) -> void:
	_test_audio_and_commentary(t)
	_test_3d_match_world_and_ui_boot(t, tree)

static func _test_audio_and_commentary(t: TestAssert) -> void:
	var w1 := SoundAndCommentary.generate_bat_crack_wav(1.0)
	var w2 := SoundAndCommentary.generate_stump_rattle_wav()
	var w3 := SoundAndCommentary.generate_crowd_cheer_wav(true)
	var w4 := SoundAndCommentary.generate_ui_click_wav()
	t.ok(w1.data.size() > 1000, "Procedural bat crack WAV generated")
	t.ok(w2.data.size() > 1000, "Procedural stump rattle WAV generated")
	t.ok(w3.data.size() > 5000, "Procedural crowd cheer WAV generated")
	t.ok(w4.data.size() > 200, "Procedural UI click WAV generated")

	var ev := DeliveryEvent.new()
	ev.runs_off_bat = 6
	ev.boundary_type = DeliveryEvent.BoundaryType.SIX
	ev.shot_name = "LOFTED_COVER"
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var line := SoundAndCommentary.generate_commentary_line("Cummins", "Sharma", "Outswinger", 142.0, ev, 52, rng)
	t.ok(line.contains("SIX") and line.contains("FIFTY"), "Commentary reports SIX and milestone FIFTY")

static func _test_3d_match_world_and_ui_boot(t: TestAssert, tree: SceneTree) -> void:
	var db := WorldDatabase.create_default_database()
	var m := MatchState.new()
	m.format = MatchFormat.create_preset(MatchFormat.FormatType.FIVE_OVER)
	m.team_a = db.teams["int_ind_m"]
	m.team_b = db.teams["int_aus_m"]
	m.stadium_id = "mumbai_marine"
	m.time_of_day = "NIGHT"
	CricketRulesEngine.start_match(m, "int_ind_m", true)

	var world := Match3DWorld.new()
	tree.root.add_child(world)
	var hud := MatchHUD.new()
	tree.root.add_child(hud)

	world.start_match_view(m, db.stadiums["mumbai_marine"], "int_ind_m", 2, false, "BATTING")
	hud.bind_world(world, "HYBRID")

	t.ok(world.stadium != null and world.ball_3d != null and world.cam_rig != null, "3D stadium, ball & camera rig instantiated")
	t.eq(world.fielder_3ds.size(), 9, "All 9 outfielder 3D rigs created")
	t.ok(world.live_phase == Match3DWorld.LivePhase.BOWLER_RUNUP, "AI bowler starts runup when user batting")

	# Simulate 1.5 seconds of frames to verify release & flight without script errors
	for _i in range(90):
		world._process(1.0 / 60.0)
	t.ok(world.live_phase in [Match3DWorld.LivePhase.BALL_IN_FLIGHT, Match3DWorld.LivePhase.BALL_IN_OUTFIELD, Match3DWorld.LivePhase.POST_DELIVERY], "Ball progressed cleanly into flight/resolution")

	# Test MenuShell instantiation (all 9 tabs)
	var shell := MenuShell.new()
	tree.root.add_child(shell)
	shell.setup(db, LocalStorageManager.default_settings(), [], null)
	t.eq(shell.all_panels.size(), 9, "All 9 MenuShell tabs mounted")
	for tab_i in range(9):
		shell.show_tab(tab_i)
		t.ok(shell.all_panels[tab_i].visible, "Menu tab %d displays cleanly" % tab_i)

	shell.free()
	hud.free()
	world.free()
