extends SceneTree

func _initialize() -> void:
	observe.call_deferred()

func observe() -> void:
	if OS.get_environment("DWM_STARTUP_AUDIT") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var title_tick := 0
	var deadline := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < deadline:
		var bootstrap: Node = root.get_node_or_null("ApplicationBootstrap")
		var state: Dictionary = bootstrap.get_startup_state() if bootstrap != null else {}
		if state.get("title_ready", state.get("ready", false)) and is_instance_valid(current_scene) and current_scene.is_node_ready():
			var button: Button = current_scene.get_node_or_null("%NewAccButton")
			if button != null and button.is_visible_in_tree() and not button.disabled:
				if title_tick == 0:
					if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
					title_tick = Time.get_ticks_usec()
					print("LARGE_FACES_TITLE ", cached_faces())
					print("PLAYER_TITLE " + JSON.stringify({"engine_ticks_us": title_tick}))
					state = bootstrap.get_startup_state()
				if not state.get("ready", false):
					await process_frame
					continue
				print("LARGE_FACES_READY ", cached_faces())
				print("PLAYER_STARTUP " + JSON.stringify({"engine_ticks_us": Time.get_ticks_usec(), "title_ticks_us": title_tick, "display": DisplayServer.get_name(), "revision": OS.get_environment("DWM_BENCHMARK_REVISION")}))
				var profile: Dictionary = root.get_node("ProfileManager").get_profile_snapshot()
				if profile.preferences.accessibility.text_size != 150 or profile.visited_line_ids.size() != 836 or profile.witnessed_caption_variants.size() != 836:
					quit(3)
					return
				print("STARTUP_HISTORY ", profile.witnessed_caption_variants.size(), " ", profile.preferences.accessibility.text_size, " ", button.text, " ", button.accessibility_name)
				bootstrap.request_quit()
				return
		await process_frame
	quit(1)

func cached_faces() -> Array:
	var result := []
	for language in ["latin","zh_hans","zh_hant","ja","ko"]:
		var stem := "res://assets/ui/gallery/fonts/fusion-pixel-12px-proportional-" + str(language)
		for ext in [".res",".otf.woff2"]:
			if ResourceLoader.has_cached(stem+ext): result.append(stem+ext)
	return result
