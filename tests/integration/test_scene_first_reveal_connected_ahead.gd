extends "res://tests/integration/scene_first_reveal_connected_child.gd"
func test_first_reveal_remains_live_after_refused_save() -> void:
	await create_refused_save()
