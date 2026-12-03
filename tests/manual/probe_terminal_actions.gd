extends "res://tests/integration/authored_week_child.gd"

var bodies: Array[String] = []
var ids: Array[String] = []
var wanted := 0

func test_terminal_actions() -> void:
	_phase = "replay"
	var parsed: Dictionary = PARSER.parse_object(FileAccess.get_file_as_string("user://authored-week-last-caption.json"))
	if not _ok(parsed): return
	var proof: Dictionary = parsed.value
	if not _setup_authored(): return
	if not await _load_authored(2, proof): return
	assert_eq(bridge._runtime_adapter.current_line_id(), _expected[-1].line_id)
	assert_false("passage.umbrella" in profile.get_profile_snapshot().gallery_unlocks)
	RenderingServer.frame_post_draw.connect(_after_frame)
	var finished: Dictionary = await _complete_authored()
	if finished.is_empty(): return
	assert_true(measured.has("finish"))
	var profile_before: Dictionary = profile.get_profile_snapshot()
	var receipt_id := "passage:%s:gallery:passage.umbrella" % str(proof.snapshot.lifecycle.run_id)
	assert_eq(profile_before.gallery_transaction_receipts[receipt_id], {"ending_id":"passage.umbrella","unlocked":true})
	assert_eq(profile_before.gallery_transaction_receipts.size(), proof.profile.gallery_transaction_receipts.size()+1)
	var profile_hash := FileAccess.get_sha256("user://profile.json")
	var run_before: Dictionary = game.capture_run_snapshot_input().duplicate(true)
	var entry: Dictionary = PARSER.parse_object(FileAccess.get_file_as_string("res://data/manifests/scene_passages.json")).value.records["passage.umbrella"]
	for row: Dictionary in entry.captions:
		ids.append(row.line_id)
		var text: String = _texts.get(row.line_id, row.text)
		if row.has("self_talk"): text += "\n\n" + str(_texts.get(row.self_talk.line_id, row.self_talk.text))
		bodies.append(text)
	var menu: Node = get_tree().current_scene
	action = "gallery"
	await _click(menu._gallery_button)
	var gallery: Node = menu._gallery_instance
	assert_not_null(gallery)
	if gallery == null: return
	var tile: Button
	for row: Button in gallery._ending_tile_grid.get_children():
		if row.get_meta(&"gallery_record_id") == "passage.umbrella": tile = row
	assert_not_null(tile)
	if tile == null: return
	print("END_PRESELECT ",gallery._selected_id)
	action = "select"
	await _click(tile)
	assert_false(gallery._replay_button.disabled)
	var finishes: Array = []
	gallery._replay_owner.playback_finished.connect(func(result: Dictionary): finishes.append(result))
	action = "replay"
	await _click(gallery._replay_button)
	for i in range(ids.size()):
		var replay: Dictionary = bridge._reached_replay
		assert_false(replay.is_empty())
		if replay.is_empty(): return
		var surface: Node = replay.surface
		assert_eq(replay.card.receipt.line_id, ids[i])
		assert_eq(surface._current_body.text,bodies[i])
		assert_true(surface.has_drawn_card(replay.card))
		assert_true(surface._next.is_visible_in_tree())
		wanted = i+1
		action = "close" if wanted == ids.size() else "advance"
		await _click(surface._next)
	assert_eq(finishes.size(), 1)
	assert_true(bridge._reached_replay.is_empty())
	assert_eq(profile.get_profile_snapshot(), profile_before)
	assert_eq(game.capture_run_snapshot_input(),run_before)
	assert_eq(FileAccess.get_sha256("user://saves/slot_2.json"), proof.slot_sha256)
	assert_eq(FileAccess.get_sha256("user://profile.json"),profile_hash)
	assert_eq(_autosave_sha256(),proof.autosave_sha256)
	for milestone in ["finish","gallery","select","replay","advance","close"]: assert_true(measured.has(milestone),milestone)
	RenderingServer.frame_post_draw.disconnect(_after_frame)

var action := ""
var start_us := 0
var dispatch_us := 0
var measured := {}
var previous_draw_us := 0
var draw_count := 0
var start_draw := 0
var start_process := 0
var tail_frames := 0

func _ending_phase(label: String) -> void:
	if label == "accept.press.before":
		action = "finish"
		start_us = Time.get_ticks_usec()
	elif label == "accept.press.return" and start_us > 0:
		dispatch_us = Time.get_ticks_usec() - start_us

func _after_frame() -> void:
	var now := Time.get_ticks_usec()
	var interval := now - previous_draw_us
	previous_draw_us = now
	draw_count += 1
	if tail_frames > 0:
		print("CLOSE_TAIL ", interval)
		tail_frames -= 1
	if action == "close" and start_us > 0:
		print("CLOSE_DRAW ", draw_count-start_draw, " ", Engine.get_process_frames()-start_process, " ", interval, " ", now-start_us)
	if start_us == 0 or action.is_empty(): return
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path != MENU or not scene.is_node_ready(): return
	var gallery: Node = scene._gallery_instance
	var ready := false
	match action:
		"finish": ready = scene._gallery_button.is_visible_in_tree()
		"gallery": ready = is_instance_valid(gallery) and gallery.is_visible_in_tree()
		"select": ready = is_instance_valid(gallery) and gallery._selected_id == "passage.umbrella" and not gallery._replay_button.disabled
		"replay", "advance":
			if not bridge._reached_replay.is_empty():
				var surface: Node = bridge._reached_replay.surface
				ready = wanted < bodies.size() and is_instance_valid(surface) and surface._current_body.is_visible_in_tree() and surface._current_body.text == bodies[wanted] and bridge._reached_replay.card.receipt.line_id == ids[wanted]
		"close": ready = bridge._reached_replay.is_empty() and is_instance_valid(gallery) and gallery.is_visible_in_tree()
	if ready:
		var elapsed := Time.get_ticks_usec() - start_us
		measured[action] = elapsed
		print("END_ACTION ", action, " ", dispatch_us, " ", elapsed)
		if action == "close": tail_frames = 3
		start_us = 0

func _click(control: Control) -> void:
	# GUT's layer 128 otherwise intercepts the production board's mouse packets.
	var test_overlay := get_tree().root.find_child("GutLayer", true, false)
	if test_overlay is CanvasLayer: test_overlay.hide()
	var point := control.get_global_transform_with_canvas() * (control.size / 2.0)
	for pressed: bool in [true, false]:
		# BaseButton admits mouse-down only after hover. Keep this synthetic
		# pointer at the target even if native window events arrive between frames.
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
		if not pressed and not action.is_empty():
			if action == "close":
				start_draw = draw_count
				start_process = Engine.get_process_frames()
				print("CLOSE_PRE ", Time.get_ticks_usec()-previous_draw_us, " ",Engine.max_fps," ",DisplayServer.window_get_vsync_mode())
			start_us = Time.get_ticks_usec()
		get_viewport().push_input(event, true)
		if not pressed:
			dispatch_us = Time.get_ticks_usec() - start_us
			if action == "close":
				var gallery: Node = get_tree().current_scene._gallery_instance
				print("CLOSE_DISPATCH ", dispatch_us, " ", bridge._reached_replay.is_empty(), " ", gallery.is_visible_in_tree())
		await get_tree().process_frame
	for frame: int in 3: await get_tree().process_frame

