extends SceneTree

func _init() -> void:
	print("PHASE2R_USER_DIR=" + ProjectSettings.globalize_path("user://"))
	var storage := preload("res://tests/support/TemporaryStorage.gd").create("save_manager_consequence_checkpoint")
	if not storage.ok and storage.code == &"test_root_missing":
		print("TEMPORARY_STORAGE_REFUSED test_root_missing")
		quit(0)
	else:
		push_error("Expected the temporary storage root to be refused: " + str(storage))
		quit(1)
