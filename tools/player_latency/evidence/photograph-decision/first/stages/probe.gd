extends "res://tests/integration/authored_week_child.gd"
## Shipped Day1, real Title/input, physical Save/Load and the authored Yes/default fork.

func test_production_thought_and_yes_share_panel_and_restore_together() -> void:
	_phase = "create"
	if not _setup_authored(true,"Day1"): return
	get_node("/root/SceneRouter").goto_menu()
	if not await _new_from_title(1): return
	if not await _walk_authored(1, 29): return
	assert_eq(bridge._runtime_adapter.current_line_id(), "line.Day1.030")
	for frame: int in 12: await get_tree().process_frame
	var pane: Control = _caption().self_talk
	var yes: Button = get_tree().current_scene.get_node("SceneControlsLayer/Surface/ThoughtYes")
	assert_true(pane.is_visible_in_tree())
	assert_true(yes.is_visible_in_tree())
	assert_true(pane.get_global_rect().encloses(yes.get_global_rect()))
	var thoughts: Dictionary = bridge.capture_self_talk_presentation()
	if not _ok(thoughts): return
	assert_eq(thoughts.value.rows.size(), 1)
	assert_eq(thoughts.value.rows[0].text, "Ask for another photograph.")
	assert_eq(_caption().caption_text.get_parsed_text(), "Her face in this one, too.")
	assert_false(observed_lines.has("line.Day1.031"), "attached thought is not a second reading step")
	var speech: Dictionary = bridge.capture_current_speech_presentation()
	if not _ok(speech): return
	assert_eq(speech.value.primary_text, "Her face in this one, too.\nAsk for another photograph.")
	await _screenshot("authored-self-talk-offer")
	var before_pause: Dictionary = bridge.capture_reading_checkpoint(false)
	await _click(_caption().transport_rail.get_node("Save"))
	var paused_sheet: Node = get_node("/root/SceneRouter")._production_pause
	assert_false(pane.is_visible_in_tree(), "Save covers the reading panel")
	assert_false(yes.is_visible_in_tree(), "covered choices leave pointer and focus traversal immediately")
	assert_true(get_tree().current_scene.get_thought_controls().is_empty())
	await _click(paused_sheet.surface._sheet_back)
	for frame: int in 12: await get_tree().process_frame
	assert_true(pane.is_visible_in_tree())
	assert_true(yes.is_visible_in_tree(), "returning from Save restores the unresolved offer")
	assert_eq(bridge.capture_reading_checkpoint(false), before_pause)
	var saved: Dictionary = await _save_authored(1, "self-talk-offer")
	if saved.is_empty(): return
	_watch("line.Day1.photo.default.001")
	await _accept()
	if not await _wait_line("line.Day1.photo.default.001"): return
	_finish_probe("pass")
	assert_eq(game.scene_choices.get("Day1.photo"), "pass")
	await _click(_caption().transport_rail.get_node("Load"))
	var sheet: Node = get_node("/root/SceneRouter")._production_pause
	var prepared: Dictionary = sheet._backup_port.prepare_action("load", "slot:1")
	if not _ok(prepared): return
	ready_count = 0
	if not _ok(await sheet._backup_port.commit_action(prepared.value.token)): return
	if not await _await_ready() or not await _wait_line("line.Day1.030"): return
	for frame: int in 12: await get_tree().process_frame
	pane = _caption().self_talk
	yes = get_tree().current_scene.get_node("SceneControlsLayer/Surface/ThoughtYes")
	assert_eq(bridge.capture_self_talk_presentation(), thoughts, "Load restores the same paired thought")
	assert_true(pane.is_visible_in_tree())
	assert_true(yes.is_visible_in_tree())
	assert_true(pane.get_global_rect().encloses(yes.get_global_rect()))
	assert_false(game.scene_choices.has("Day1.photo"), "earlier save restores unresolved choice")
	await _screenshot("authored-self-talk-restored")
	_watch("line.Day1.photo.yes.001")
	await _yes_click(yes)
	if not await _wait_line("line.Day1.photo.yes.001"): return
	_finish_probe("yes")
	assert_eq(game.scene_choices.get("Day1.photo"), "yes")
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), saved.slot_sha256)
	print("AUTHORED_SELF_TALK_CHOICES_COMPLETED")

var _target := ""
var _start := 0
var _dispatch := 0
var _elapsed := 0
var _pixels := ""

func _watch(target: String) -> void:
	var adapter=preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
	var entry:=target.trim_prefix("line.").trim_suffix(".001")
	var strict:=false
	for path:String in adapter._scene_compile_cache:
		for result:Dictionary in adapter._scene_compile_cache[path].results.values():
			if result.value.label_nodes.has(entry): strict=true
	print("CACHE ",JSON.stringify([entry,adapter._scene_runtime_programmes.has(entry),strict]))
	_target=target
	_start=0
	_dispatch=0
	_elapsed=0
	_pixels=""
	RenderingServer.frame_post_draw.connect(_drawn)

func _ending_phase(label: String) -> void:
	if _target.is_empty(): return
	if label=="accept.press.before": _start_measurement()
	if label=="accept.press.return": _dispatch=Time.get_ticks_usec()-_start

func _drawn() -> void:
	if _elapsed!=0 or _start==0 or bridge._runtime_adapter.current_line_id()!=_target: return
	var caption:Control=_caption().caption_text
	if not caption.is_visible_in_tree() or caption.visible_ratio<1.0 or caption.get_parsed_text()!=_texts[_target]: return
	_elapsed=Time.get_ticks_usec()-_start
	print("STAGES ",JSON.stringify([_target,Engine.get_meta(&"story_choice_costs")]))
	Engine.remove_meta(&"story_choice_costs")
	var image:=get_viewport().get_texture().get_image()
	var area:=Rect2i(caption.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,caption.size)).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(image.get_region(area).get_data())
	_pixels=hash.finish().hex_encode()

func _finish_probe(choice: String) -> void:
	RenderingServer.frame_post_draw.disconnect(_drawn)
	assert_gt(_elapsed,0)
	assert_gt(_dispatch,0)
	assert_true(_elapsed>=_dispatch)
	var caption:Control=_caption().caption_text
	print("CHOICE ",JSON.stringify([choice,_target,_dispatch,_elapsed,_pixels,caption.get_parsed_text(),bridge.capture_current_speech_presentation().get("code", ""),str(game.scene_choices.get("Day1.photo"))]))
	_target=""

func _yes_click(control: Control) -> void:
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
		if not pressed: _start_measurement()
		get_viewport().push_input(event, true)
		if not pressed: _dispatch=Time.get_ticks_usec()-_start
		await get_tree().process_frame
	for frame: int in 3: await get_tree().process_frame

func _start_measurement() -> void:
	Engine.set_meta(&"story_choice_costs",{})
	_start=Time.get_ticks_usec()
