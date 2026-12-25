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
	var w_edge := SoundAndCommentary.generate_bat_impact_wav("EDGE", 1.0)
	var w_def := SoundAndCommentary.generate_bat_impact_wav("DEFEND", 0.9)
	var w_glove := SoundAndCommentary.generate_catch_glove_wav()
	var w_music := SoundAndCommentary.generate_menu_music_loop_wav()
	var w_bed := SoundAndCommentary.generate_crowd_bed_loop_wav()
	t.ok(w1.data.size() > 1000 and w_edge.data.size() > 1000 and w_def.data.size() > 1000, "All bat impact WAV profiles generated")
	t.ok(w2.data.size() > 1000 and w_glove.data.size() > 500, "Stump rattle and glove catch WAVs generated")
	t.ok(w3.data.size() > 5000 and w_music.data.size() > 10000 and w_bed.data.size() > 10000, "Crowd cheer, bed loop, and menu music loops generated")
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
	hud.bind_world(world, "HYBRID", LocalStorageManager.default_settings())

	t.ok(world.stadium != null and world.ball_3d != null and world.cam_rig != null, "3D stadium, ball & camera rig instantiated")
	t.eq(world.fielder_3ds.size(), 9, "All 9 outfielder 3D rigs created")
	t.ok(world.live_phase == Match3DWorld.LivePhase.BOWLER_RUNUP, "AI bowler starts runup when user batting")
	t.eq(world.cam_rig.mode, CricketCameraRig.CamMode.BAT_FRONT_FACING, "Default batting camera is Front-Facing Batter")
	t.eq(CricketJoystick.dir_shot_label(Vector2(0.8, -0.6)), "COVER DRIVE", "CricketJoystick classifies cover drive aim")

	world.set_camera_mode(CricketCameraRig.CamMode.SIDE_LEFT)
	t.eq(world.cam_rig.mode, CricketCameraRig.CamMode.SIDE_LEFT, "Left-Side camera switches cleanly")
	world.set_camera_mode(CricketCameraRig.CamMode.SIDE_RIGHT)
	t.eq(world.cam_rig.mode, CricketCameraRig.CamMode.SIDE_RIGHT, "Right-Side camera switches cleanly")
	world.set_camera_adjustments(0.2, 0.5, -2.0)
	t.eq(CricketCameraRig.mode_label(CricketCameraRig.CamMode.BAT_FRONT_FACING), "Front-Facing Batter", "Front batter label matches")
	world.set_camera_mode(CricketCameraRig.CamMode.BAT_FRONT_FACING)

	t.ok(CharacterMeshBuilder.get_torso_mesh().get_surface_count() > 0, "Sculpted torso mesh generated")
	t.ok(CharacterMeshBuilder.get_head_mesh().get_surface_count() > 0, "Sculpted head mesh generated")
	t.ok(CharacterMeshBuilder.get_bat_blade_mesh().get_surface_count() > 0, "Sculpted bat blade mesh generated")

	# Simulate 1.5 seconds of frames to verify release & flight without script errors
	for _i in range(90):
		world._process(1.0 / 60.0)
	t.ok(world.live_phase in [Match3DWorld.LivePhase.BALL_IN_FLIGHT, Match3DWorld.LivePhase.BALL_IN_OUTFIELD, Match3DWorld.LivePhase.POST_DELIVERY], "Ball progressed cleanly into flight/resolution")

	# Test MenuShell instantiation (Home Hub + all 9 tabs)
	var shell := MenuShell.new()
	tree.root.add_child(shell)
	shell.setup(db, LocalStorageManager.default_settings(), [], null)
	t.ok(shell.home_hub.visible, "Commercial Home Hub visible by default")
	t.eq(shell.all_panels.size(), 9, "All 9 MenuShell tabs mounted")
	for tab_i in range(9):
		shell.show_tab(tab_i)
		t.ok(shell.all_panels[tab_i].visible, "Menu tab %d displays cleanly" % tab_i)

	# Test ShowcaseDirector 8 chapters boot & transition cleanly
	var sc := ShowcaseDirector.new()
	tree.root.add_child(sc)
	sc.start(db, LocalStorageManager.default_settings())
	sc._process(0.5)
	sc._enter_chapter(4)
	t.eq(sc.chapter_idx, 4, "ShowcaseDirector switches to live physics chapter cleanly")

	sc.free()
	shell.free()
	hud.free()
	world.free()
