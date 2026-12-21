extends SceneTree

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var loader := root.get_node("StartupLoader")
	var path: String = loader.RUNTIME_SCRIPTS
	loader.set_process(false)
	if ResourceLoader.load_threaded_request(path, "", true) != OK:
		push_error("Cannot start runtime script load")
		quit(1)
		return
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame
	var bundle := ResourceLoader.load_threaded_get(path)
	if bundle == null or root.has_node("Dialogic"):
		push_error("Expected the script bundle before Dialogic attaches")
		quit(1)
		return
	var events := {}
	for script: Script in bundle.get_meta("scripts"):
		if script.resource_path.get_file() != "index.gd": continue
		for event: String in script.new()._get_events():
			if not ResourceLoader.has_cached(event):
				push_error("Event missing from runtime preload: " + event)
				quit(1)
				return
			events[event] = true
	if events.is_empty():
		push_error("No registered Dialogic events checked")
		quit(1)
		return
	print("PASS runtime preload: ", events.size(), " registered events")
	await root.get_node("ApplicationBootstrap").request_quit()
