extends "res://tests/integration/authored_week_child.gd"

func test_caption_controls() -> void:
	_phase = "create"
	if not _setup_authored(false): return
	get_node("/root/SceneRouter").goto_menu()
	if not await _new_from_title(1, _expected[0].line_id): return
	var caption: Node = _caption()
	var rail: Node = caption.transport_rail
	for sample: int in 5:
		var start := Time.get_ticks_usec()
		for index: int in 2000:
			caption._sync_transport()
		print("CAPTION_CONTROLS ", Time.get_ticks_usec() - start)
		assert_eq(rail._can_skip, caption._transport_admitted(), "skip")
		assert_eq(rail._can_auto, caption._auto_button_admitted(), "auto")
		assert_eq(rail._can_next, caption._next_admitted(), "next")
		assert_eq(rail._can_save, caption._save_admitted(), "save")
		assert_eq(rail._can_load, caption._load_admitted(), "load")
		assert_eq(rail._can_history, caption._history_admitted(), "history")
		assert_eq(rail._can_settings, caption._settings_admitted(), "settings")
	assert_true(rail._can_save)
