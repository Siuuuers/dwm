extends SceneTree

const VALIDATION_SCRIPTS := [
	"res://scripts/narrative/SoloReadingSession.gd",
	"res://scripts/domain/contact/ContactInvitationState.gd",
	"res://scripts/domain/desktop/DesktopConsequenceState.gd",
	"res://scripts/domain/narrative/SceneEventContract.gd",
]

func _cached_validation_scripts() -> Array[String]:
	var cached: Array[String] = []
	for path: String in VALIDATION_SCRIPTS:
		if ResourceLoader.has_cached(path): cached.append(path)
	return cached

var _draws := 0

func _count_draw() -> void:
	_draws += 1

func _initialize() -> void:
	observe.call_deferred()

func observe() -> void:
	if OS.get_environment("DWM_STARTUP_AUDIT") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var title_tick := 0
	var loader := root.get_node("StartupLoader")
	var prefetched_us := {}
	var last_tick := 0
	var longest_gap := 0
	var at_title: Array[String] = []
	var deadline := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < deadline:
		if title_tick != 0:
			var tick := Time.get_ticks_usec()
			longest_gap = maxi(longest_gap, tick - last_tick)
			last_tick = tick
		var bootstrap: Node = root.get_node_or_null("ApplicationBootstrap")
		var state: Dictionary = bootstrap.get_startup_state() if bootstrap != null else {}
		if state.get("title_ready", state.get("ready", false)) and is_instance_valid(current_scene) and current_scene.is_node_ready():
			var button: Button = current_scene.get_node_or_null("%NewAccButton")
			if button != null and button.is_visible_in_tree() and not button.disabled:
				if title_tick == 0:
					if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
					title_tick = Time.get_ticks_usec()
					RenderingServer.frame_post_draw.connect(_count_draw)
					last_tick = title_tick
					at_title = _cached_validation_scripts()
					print("PLAYER_TITLE " + JSON.stringify({"engine_ticks_us": title_tick}))
					state = bootstrap.get_startup_state()
				var destinations: Dictionary = current_scene.TITLE_DESTINATIONS
				for destination: String in destinations:
					if not prefetched_us.has(destination) and loader.resources_ready(destinations[destination]):
						prefetched_us[destination] = Time.get_ticks_usec() - title_tick
				if not state.get("ready", false):
					await process_frame
					continue
				print("PLAYER_STARTUP " + JSON.stringify({"engine_ticks_us": Time.get_ticks_usec(), "title_ticks_us": title_tick,
					"display": DisplayServer.get_name(), "revision": OS.get_environment("DWM_BENCHMARK_REVISION"),
					"draws_after_title": _draws, "prefetched_us": prefetched_us, "longest_gap_us": longest_gap, "validation_at_title": at_title,
					"validation_at_ready": _cached_validation_scripts()}))
				bootstrap.request_quit()
				return
		await process_frame
	quit(1)
