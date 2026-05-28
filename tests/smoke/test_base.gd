extends Node

var _failures: Array[String] = []

func _record_assertion(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish_test(test_name: String) -> void:
	if _failures.is_empty():
		print("[%s] PASS" % test_name)
		call_deferred("_shutdown", 0)
		return

	for failure in _failures:
		push_error("[%s] %s" % [test_name, failure])
	call_deferred("_shutdown", 1)

func _shutdown(exit_code: int) -> void:
	for child in get_children():
		child.queue_free()
	await get_tree().process_frame
	get_tree().quit(exit_code)
