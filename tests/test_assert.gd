class_name TestAssert
extends RefCounted

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []

func eq(actual, expected, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		var msg := "FAIL [%s]: expected <%s> got <%s>" % [label, str(expected), str(actual)]
		failures.append(msg)
		push_error(msg)

func near(actual: float, expected: float, tol: float, label: String) -> void:
	if absf(actual - expected) <= tol:
		passed += 1
	else:
		failed += 1
		var msg := "FAIL [%s]: expected %.4f (±%.4f) got %.4f" % [label, expected, tol, actual]
		failures.append(msg)
		push_error(msg)

func ok(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		var msg := "FAIL [%s]: condition was false" % label
		failures.append(msg)
		push_error(msg)
