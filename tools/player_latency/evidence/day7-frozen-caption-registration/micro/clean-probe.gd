extends SceneTree

const SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	if not DialogicEntryManifest.scene_contract_tables().ok: quit(6); return
	var session := SESSION.new()
	var start := Time.get_ticks_usec()
	if not session.configure_scene().ok: quit(1); return
	var us := Time.get_ticks_usec()-start
	var registry := session.registry
	var lookup := session._scene_registration
	if not registry.is_read_only() or not registry.beats.is_read_only(): quit(2); return
	for beat: Dictionary in registry.beats:
		if not beat.is_read_only() or not beat.presentation_signature.is_read_only(): quit(3); return
		if not is_same(lookup._registered[beat.beat_id],beat) or not is_same(lookup._by_line[beat.line_id],beat): quit(4); return
		if not lookup._registered_entries.has(beat.owning_entry_id): quit(5); return
	print("REGISTRY ",JSON.stringify([us,registry.beats.size(),JSON.stringify(registry).sha256_text(),session.fingerprint]))
	await boot.request_quit()
