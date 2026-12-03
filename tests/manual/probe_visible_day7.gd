extends "res://tests/integration/authored_week_child.gd"

var samples: Array[Dictionary] = []
var measuring := false
var previous_frame := 0
var largest_frame := 0
var sample_started := 0
var presented_us := -1

func observe_frame() -> void:
	var now := Time.get_ticks_usec()
	if measuring: largest_frame = maxi(largest_frame, now - previous_frame)
	previous_frame = now

func begin_sample() -> int:
	largest_frame = 0
	previous_frame = Time.get_ticks_usec()
	measuring = true
	sample_started = previous_frame
	presented_us = -1
	return previous_frame

func end_sample(action: String, started: int, detail: String = "") -> void:
	measuring = false
	var row := {"action": action, "detail": detail, "elapsed_us": Time.get_ticks_usec() - started, "largest_frame_us": largest_frame}
	if presented_us >= 0: row["presentation_ack_us"] = presented_us
	samples.append(row)
	print("PLAYER_LATENCY " + JSON.stringify(row))

func draw_complete() -> void:
	if DisplayServer.get_name() == "headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw

func _click(control: Control) -> void:
	var overlay := get_tree().root.find_child("GutLayer", true, false)
	if overlay is CanvasLayer: overlay.hide()
	var point := control.get_global_transform_with_canvas() * (control.size / 2.0)
	for pressed: bool in [true, false]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		get_viewport().push_input(motion, true)
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event, true)
	await get_tree().process_frame
	await draw_complete()

func test_day7_overwrite() -> void:
	_phase = "load"
	if not _setup_authored(false): return
	get_tree().process_frame.connect(observe_frame)
	get_node("/root/SceneRouter").goto_menu()
	if not await _wait_route(MENU): return
	for frame: int in 3: await get_tree().process_frame
	var menu: Node = get_tree().current_scene
	var started := begin_sample()
	await _click(menu.get_node("%LogInButton"))
	end_sample("load_menu", started)
	var app: Control = menu._backup_app_instance
	await _click(app.drawer_buttons["slot:1"])
	var original_slot := FileAccess.get_sha256("user://saves/slot_1.json")
	assert_false(original_slot.is_empty())
	ready_count = 0
	started = begin_sample()
	await _click(app.action_buttons["load"])
	if is_instance_valid(app) and is_instance_valid(app.confirmation): await _click(app.confirmation.confirm_button)
	if not await _await_ready(): return
	var deadline := Time.get_ticks_msec() + 5000
	var expected_line := "line.Day7.untouched.impulse.004"
	var visible_line := false
	while Time.get_ticks_msec() < deadline:
		var caption: Node = _caption()
		if is_instance_valid(caption) and bridge._runtime_adapter.current_line_id() == expected_line and bridge._reading_session.boundary == "control" and caption.caption_text.visible_ratio == 1.0 and caption.caption_text.is_visible_in_tree() and not caption.caption_text.revealing and caption.caption_text.get_parsed_text() == _texts[expected_line]:
			visible_line = true
			break
		await get_tree().process_frame
	assert_true(visible_line)
	await draw_complete()
	end_sample("load_checkpoint", started, expected_line)
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), original_slot)

	for id: String in ["picture1", "picture3"]:
		var path := "res://art/pictures/" + id + ".png"
		var picture := load(path) as Texture2D
		var pixels := picture.get_image()
		pixels.convert(Image.FORMAT_RGBA8)
		var hash_context := HashingContext.new()
		hash_context.start(HashingContext.HASH_SHA256)
		hash_context.update(pixels.get_data())
		print("ART_PIXELS ", id, " ", pixels.get_size(), " ", hash_context.finish().hex_encode())
