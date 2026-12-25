extends SceneTree

func _initialize() -> void:
	var t := TestAssert.new()
	print("=== Running Cricket Universe Full Automated Test Suite ===")
	TestCricketRules.run(t)
	TestBallPhysics.run(t)
	TestModesAndStorage.run(t)
	TestSceneIntegration.run(t, self)
	print("Assertions: %d passed, %d failed" % [t.passed, t.failed])
	if t.failed > 0:
		for f in t.failures:
			print("  " + f)
		quit(1)
	else:
		print("ALL TESTS PASSED")
		quit(0)
