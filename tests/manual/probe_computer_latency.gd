extends "res://tests/integration/authored_week_child.gd"

var action := ""
var start := 0
var dispatch := 0
var seen := 0
var host: Control
var caret: Button
var line := ""

func test_computer_round_trip() -> void:
	_phase = "load"
	var parsed := PARSER.parse_object(FileAccess.get_file_as_string("user://authored-week-music-day1.json"))
	if not _ok(parsed): return
	var proof: Dictionary = parsed.value
	if not _setup_authored(): return
	if not await _load_authored(2,proof): return
	host = get_tree().current_scene
	caret = _controls(host,"CheckComputer")
	line = proof.saved_native.line_id
	var audio := get_node("/root/AudioManager")
	var player: AudioStreamPlayer = audio._playback_port._players[audio._music_player]
	var playback := player.get_stream_playback()
	var snapshot: Dictionary = bridge.capture_reading_checkpoint(false)
	var profile_before: Dictionary = profile.get_profile_snapshot().duplicate(true)
	var music_before: Dictionary = audio.get_semantic_audio_context()
	var next_was_disabled: bool = _controls(host,"Next").disabled
	var clock_before := player.get_playback_position()
	RenderingServer.frame_post_draw.connect(_on_draw)
	for step in ["open","close","reopen","reclose"]:
		action = step
		start = 0
		seen = 0
		await _click(caret)
		var opening: bool = step in ["open","reopen"]
		assert_eq(host.is_computer_open(),opening)
		assert_eq(bridge.is_computer_caption_held(),opening)
		assert_false(get_tree().paused)
		assert_gt(seen,0,step)
		assert_true(player.playing)
		assert_same(player.get_stream_playback(),playback)
		assert_eq(audio.get_semantic_audio_context(),music_before)
		assert_eq(bridge.capture_reading_checkpoint(false),snapshot)
		if opening:
			var desktop: Control = host.get_computer_mount().get_node_or_null("SceneComputerDesktop")
			assert_not_null(desktop)
			if desktop == null: return
			assert_false(_caption()._reading_source_admitted())
			assert_true(_controls(host,"Next").disabled)
			var names := []
			for button in desktop.launcher_buttons.values():
				if button.is_visible_in_tree(): names.append(button.accessibility_name)
			assert_false(names.is_empty())
			for item in names: assert_false(str(item).is_empty())
			print("LAUNCHERS ", JSON.stringify(names))
		else:
			assert_eq(get_viewport().gui_get_focus_owner(),caret)
			assert_eq(_controls(host,"Next").disabled,next_was_disabled)
		print("DESKTOP_ACTION ",step," ",dispatch," ",seen)
	RenderingServer.frame_post_draw.disconnect(_on_draw)
	assert_gt(player.get_playback_position(),clock_before)
	assert_eq(profile.get_profile_snapshot(),profile_before)
	assert_eq(FileAccess.get_sha256("user://saves/slot_2.json"),proof.slot_sha256)
	assert_eq(_autosave_sha256(),proof.autosave_sha256)

	action = ""
	await _accept()
	assert_true(await _wait_line(_expected[11].line_id))

	await _click(caret)
	var desktop: Control = host.get_computer_mount().get_node("SceneComputerDesktop")
	action = "minesweeper"
	start = 0
	seen = 0
	RenderingServer.frame_post_draw.connect(_on_draw)
	await _click(desktop.launcher_buttons[&"minesweeper"])
	RenderingServer.frame_post_draw.disconnect(_on_draw)
	assert_gt(seen,0,"First drawn Minesweeper")
	assert_eq(desktop._active_id,&"minesweeper")
	assert_true(player.playing)
	assert_same(player.get_stream_playback(),playback)
	print("MINESWEEPER_FIRST ",dispatch," ",seen)

func _on_draw() -> void:
	if start==0 or seen>0 or not is_instance_valid(host): return
	if action == "minesweeper":
		var surface: Control = host.get_computer_mount().get_node("SceneComputerDesktop")
		var app: Control = surface._cached_app_windows.get(&"minesweeper")
		if surface._active_id == &"minesweeper" and is_instance_valid(app) and app.is_visible_in_tree():
			seen = Time.get_ticks_usec()-start
		return
	var opening := action in ["open","reopen"]
	if host.is_computer_open()!=opening or bridge.is_computer_caption_held()!=opening: return
	var desktop: Control = host.get_computer_mount().get_node_or_null("SceneComputerDesktop")
	if opening:
		if desktop==null or not desktop.is_visible_in_tree(): return
	elif (desktop!=null and desktop.is_visible_in_tree()) or not _caption().caption_text.is_visible_in_tree() or bridge._runtime_adapter.current_line_id()!=line:
		return
	seen = Time.get_ticks_usec()-start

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
		if not action.is_empty() and not pressed: start = Time.get_ticks_usec()
		get_viewport().push_input(event, true)
		if not action.is_empty() and not pressed: dispatch = Time.get_ticks_usec()-start
		await get_tree().process_frame
	for frame: int in 3: await get_tree().process_frame

