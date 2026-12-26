extends SceneTree

var prompt_drawn := false

func _observe_prompt_draw() -> void:
	if current_scene == null: return
	var prompt: Label = current_scene.get_node_or_null("Prompt")
	if prompt != null and prompt.text.begins_with("> "):
		prompt_drawn = true

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	for path in ["res://addons/dialogic/Resources/character.gd", "res://addons/dialogic/Resources/timeline.gd",
			"res://scripts/narrative/DialogicRuntimeAdapter.gd", "res://scripts/domain/minesweeper/DesktopBoardState.gd"]:
		if ResourceLoader.has_cached(path):
			push_error("Unexpected runtime dependency before title: " + path)
			await root.get_node("StartupLoader").shutdown()
			quit(1)
			return
	var initial_mode := OS.low_processor_usage_mode
	var rendered := DisplayServer.get_name() != "headless"
	if rendered: RenderingServer.frame_post_draw.connect(_observe_prompt_draw)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var saw_prompt := false
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene == null: continue
		var prompt: Label = current_scene.get_node_or_null("Prompt")
		if prompt != null and prompt.text.begins_with("> "): saw_prompt = true
		if current_scene.get_node_or_null("%NewAccButton") != null: break
	if rendered: RenderingServer.frame_post_draw.disconnect(_observe_prompt_draw)
	if not saw_prompt or (rendered and not prompt_drawn) or current_scene == null or current_scene.get_node_or_null("%NewAccButton") == null:
		push_error("Expected the startup prompt followed by the title")
		quit(1)
		return
	for frame in 3: await process_frame
	if OS.low_processor_usage_mode != (rendered or initial_mode):
		push_error("Unexpected redraw mode after title handoff")
		await root.get_node("StartupLoader").shutdown()
		quit(1)
		return
	var style = root.get_node("ProfileManager").get_preference("preferences.accessibility.font_style", "pixel")
	if style == "pixel" and ResourceLoader.has_cached("res://assets/ui/contacts/fonts/source-sans-3-regular.ttf.woff2"):
		push_error("Pixel title loaded the English readable font")
		await root.get_node("StartupLoader").shutdown()
		quit(1)
		return
	# Exercise a full cycle without holding the actual title handoff open.
	var preview := preload("res://scenes/startup/StartupScene.tscn").instantiate()
	root.add_child(preview)
	await process_frame
	var line: Label = preview.get_node("Prompt")
	var timer: Timer = line.get_node("Dots")
	var initial := line.text
	var seen: Dictionary = root.get_node("ProfileManager").get_profile_snapshot().get("witnessed_caption_variants", {})
	var expected: String = root.get_node("LocalizationManager").t(line.PHRASES[seen.size() % line.PHRASES.size()])
	var ok := initial == "> " + expected and not initial.ends_with(".")
	if root.get_node("AccessibilityManager").should_reduce_motion():
		ok = ok and timer.is_stopped()
	else:
		for suffix in [".", "..", "...", ""]:
			if timer.is_stopped():
				ok = false
				break
			await timer.timeout
			ok = ok and line.text == initial + suffix
	preview.queue_free()
	if not ok:
		push_error("Startup prompt animation or reduced-motion check failed")
		quit(1)
		return
	print("PASS startup prompt and title handoff: ", initial)
	root.get_node("ApplicationBootstrap").request_quit()
