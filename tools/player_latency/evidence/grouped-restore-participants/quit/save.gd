extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var loader = root.get_node("StartupLoader")
	var boot = root.get_node("ApplicationBootstrap")
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var active: String = loader._active
		if not active.begins_with("res://scripts/application/restore/"): continue
		var status := ResourceLoader.load_threaded_get_status(active)
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		print("QUIT_IN_FLIGHT ", JSON.stringify([active,status,boot.runtime_ready]))
		await boot.request_quit()
		if loader._phase != &"closing" or not loader._active.is_empty() or not loader._pending.is_empty():
			quit(31)
			return
		print("QUIT_DRAINED")
		return
	print("MISSED_REQUEST")
	await boot.request_quit()
	quit(32)
