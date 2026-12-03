extends "res://tests/integration/scene_apps_connected_child.gd"

func _measure_click(button: Control, action: String) -> void:
	assert_true(button.is_visible_in_tree(), action)
	var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for pressed: bool in [true, false]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion, true)
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		var start := Time.get_ticks_usec()
		get_viewport().push_input(event, true)
		var dispatch := Time.get_ticks_usec() - start
		await RenderingServer.frame_post_draw
		if not pressed:
			print("PANEL_TIME ", action, " ", dispatch, " ", Time.get_ticks_usec() - start)

func test_contacts_mounted() -> void:
	if not _start_services(): return
	var audio: Node = get_node("/root/AudioManager")
	var started: Dictionary = saves.start_scene_new_run("target_a", {
		"route_id": "scene", "content_version": 1, "audio_context": audio.get_semantic_audio_context()})
	assert_eq(started.get("code"), &"scene_activation_pending")
	if started.get("code") != &"scene_activation_pending" or not await _await_ready(): return
	if not await _wait_line("scene.test.a", "line.scene.test.a.one"): return
	var issued: Dictionary = bootstrap._desktop_identity_nonce_issuer.issue(&"transaction_id")
	if not _ok(issued): return
	if not _ok(game.emit_scene_contact_message("TEST.message", issued.value.token, issued.value.issuer_receipt)): return
	var shell := await _open_apps(get_tree().current_scene)
	if shell == null: return
	var before: Dictionary = game.capture_run_snapshot_input()
	assert_false(game.resolve_scene_contact_facts(["TEST.fact.read"]).ok)
	await _measure_click(shell.launcher_buttons[&"contacts"], "first_open")
	assert_eq(shell._active_id, &"contacts")
	var app: Control = shell._cached_app_windows.get(&"contacts")
	assert_not_null(app)
	if app == null: return
	var panel: Control = app.contacts_panel
	var lavinia: Control = panel.rows[panel.FRIENDS.find("lavinia")]
	assert_true(lavinia.unread)
	await _measure_click(lavinia, "first_read")
	assert_eq(panel.selected_friend, "lavinia")
	assert_false(lavinia.unread)
	if not _ok(game.resolve_scene_contact_facts(["TEST.fact.read"])): return
	assert_eq(panel.transcript.accessibility_name, lavinia.accessibility_name)
	var projection: Dictionary = app._presentation_port.get_projection("lavinia")
	assert_eq(projection.value.entries[0].texts.en, "TEST incoming.")
	var other: Control = panel.rows[panel.FRIENDS.find("sylvia")]
	await _measure_click(other, "switch_friend")
	assert_eq(panel.selected_friend, "sylvia")
	assert_eq(panel.transcript.accessibility_name, other.accessibility_name)
	var read_state: Dictionary = game.contacts.duplicate(true)
	await _measure_click(lavinia, "reread")
	assert_eq(panel.selected_friend, "lavinia")
	assert_eq(game.contacts, read_state)
	await _click(shell.home_button)
	await _measure_click(shell.launcher_buttons[&"contacts"], "reopen")
	assert_same(shell._cached_app_windows.get(&"contacts"), app)
	assert_true(app.is_visible_in_tree())
	var after: Dictionary = game.capture_run_snapshot_input()
	assert_eq(after.scene, before.scene)
	assert_eq(after.gameplay, before.gameplay)
	assert_false(saves._storage.exists("autosave.json"))
