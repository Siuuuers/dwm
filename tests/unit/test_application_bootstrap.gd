extends "res://addons/gut/test.gd"

const FAKE_GATE := preload("res://tests/support/FakeApplicationMutationGate.gd")
const GAME_STATE := preload("res://autoload/GameState.gd")


func test_game_state_reports_only_its_gate_identity_never_the_gate() -> void:
	var game_state: Node = autofree(GAME_STATE.new())
	assert_eq(int(game_state.call(&"get_mutation_gate_instance_id")), 0,
		"an unconfigured GameState reports no gate identity")
	var gate: RefCounted = FAKE_GATE.new()
	assert_true(game_state.call(&"configure_mutation_gate", gate).get("ok", false))
	assert_eq(int(game_state.call(&"get_mutation_gate_instance_id")), gate.get_instance_id())
	var source := FileAccess.get_file_as_string("res://autoload/GameState.gd")
	assert_false(source.contains("func get_mutation_gate("),
		"the fence itself is never handed to a caller")


func test_bootstrap_stage_and_this_suite_are_source_bound_by_uid() -> void:
	# Task 3 hashes these exact bytes into both handoff artifacts, so each bound path must carry
	# a real, well-formed UID sidecar.
	for path: String in [
		"res://autoload/ApplicationBootstrap.gd.uid",
		"res://tests/unit/test_application_bootstrap.gd.uid",
	]:
		assert_true(FileAccess.file_exists(path), "missing UID sidecar: " + path)
		if not FileAccess.file_exists(path):
			continue
		var uid := FileAccess.get_file_as_string(path).strip_edges()
		assert_true(uid.begins_with("uid://"), "%s is not a UID: %s" % [path, uid])
		assert_true(uid.length() > "uid://".length(), path)
		assert_eq(ResourceUID.text_to_id(uid) != ResourceUID.INVALID_ID, true,
			"%s does not resolve to a valid resource id" % path)
