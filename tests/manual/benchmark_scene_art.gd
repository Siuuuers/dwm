extends SceneTree

const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const ADAPTER := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
const ART := preload("res://scripts/data/ArtManifest.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _measure():
		push_error("Presentation replay failed")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure() -> bool:
	var selected := MANIFEST.scene_contract_tables()
	if not selected.ok: return false
	var steps := []
	var kinds := {}
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	for entry: Dictionary in selected.bundle.entry_manifest.entries:
		var id: String = entry.entry_id
		var compiled := ADAPTER.compile_runtime_scene_programme(entry.locators.en.path, id, selected.value.entries[id].markers)
		if not compiled.ok: return false
		var state := {}
		for node: Dictionary in compiled.value.nodes:
			var commands: Array = node.get("presentation_commands", [])
			if commands.is_empty(): continue
			steps.append([commands, state, id])
			for command: Dictionary in commands:
				kinds[command.kind] = kinds.get(command.kind, 0) + 1
			var result := ART.apply_presentation_commands(commands, state, id)
			if not result.ok or not ART.validate_presentation_commands(commands).ok: return false
			hash.update(var_to_bytes([result, is_same(state, result.value.state)]))
			state = result.value.state
	if steps.is_empty(): return false
	var previous := {}
	for step: Array in steps:
		var transition := ART.apply_presentation_commands(step[0], previous, step[2])
		if not transition.ok: return false
		hash.update(var_to_bytes([transition, is_same(previous, transition.value.state)]))
		previous = transition.value.state
	print("steps=%d kinds=%s sha256=%s" % [steps.size(), kinds, hash.finish().hex_encode()])
	for sample in 12:
		var start := Time.get_ticks_usec()
		for i in 20:
			for step: Array in steps:
				if not ART.validate_presentation_commands(step[0]).ok: return false
		var middle := Time.get_ticks_usec()
		for i in 20:
			for step: Array in steps:
				if not ART.apply_presentation_commands(step[0], step[1], step[2]).ok: return false
		var applied := Time.get_ticks_usec()
		for i in 20:
			previous = {}
			for step: Array in steps:
				var result := ART.apply_presentation_commands(step[0], previous, step[2])
				if not result.ok: return false
				previous = result.value.state
		print("sample=%d check_us=%d apply_us=%d transition_us=%d" % [
			sample, middle - start, applied - middle, Time.get_ticks_usec() - applied])
	return true
