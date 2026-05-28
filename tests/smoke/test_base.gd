extends Node

var _failures: Array[String] = []

func _record_assertion(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish_test(test_name: String) -> void:
	if _failures.is_empty():
		print("[%s] PASS" % test_name)
		get_tree().quit(0)
		return

	for failure in _failures:
		push_error("[%s] %s" % [test_name, failure])
	get_tree().quit(1)
