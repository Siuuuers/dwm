extends "res://tests/integration/compact_history_restore_child.gd"

func test_fresh_load_keeps_global_discovery_and_restores_local_blocks() -> void:
	await load_older_save_preserves_later_global_discoveries()

func _click(control: Control) -> void:
	if control.name != "LogInButton":
		await super._click(control)
		return
	# Keep the real request pending until the mouse helper has finished.
	var loader := get_node("/root/StartupLoader")
	var prior := loader.process_mode
	loader.process_mode = Node.PROCESS_MODE_DISABLED
	await super._click(control)
	loader.process_mode = prior
	assert_true(get_tree().current_scene._title_transition, "Log In still awaits its resources")
