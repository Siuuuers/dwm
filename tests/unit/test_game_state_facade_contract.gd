extends "res://addons/gut/test.gd"

const GAME_STATE_PATH := "res://autoload/GameState.gd"
const GATE_PATH := "res://scripts/application/transaction/ApplicationMutationGate.gd"
const SURFACE_PATH := "res://evidence/phase_2r/runtime/game_state_surface.json"

func _fresh_game_state() -> Node:
	var game_state: Node = load(GAME_STATE_PATH).new()
	game_state.reset_game()
	autofree(game_state)
	return game_state

func test_configure_mutation_gate_matrix_without_side_effects() -> void:
	var game_state := _fresh_game_state()
	var emissions: Array[Dictionary] = []
	var gate: RefCounted = load(GATE_PATH).new()
	gate.capability_changed.connect(func(capability: Dictionary) -> void: emissions.append(capability))
	assert_eq(game_state.configure_mutation_gate(null).get("code"), &"invalid_mutation_gate")
	assert_eq(game_state.configure_mutation_gate(RefCounted.new()).get("code"), &"invalid_mutation_gate")
	var configured: Dictionary = game_state.configure_mutation_gate(gate)
	assert_true(configured["ok"], JSON.stringify(configured))
	assert_eq(configured["value"]["gate_instance_id"], gate.get_instance_id())
	assert_eq(configured["value"]["already_configured"], false)
	assert_eq(configured["receipt"], {})
	var repeat: Dictionary = game_state.configure_mutation_gate(gate)
	assert_true(repeat["ok"], "identical instance is idempotent")
	assert_eq(repeat["value"]["already_configured"], true)
	assert_eq(game_state.configure_mutation_gate(load(GATE_PATH).new()).get("code"),
		&"mutation_gate_already_configured", "replacement rejects")
	assert_eq(emissions.size(), 0, "configuration performs no signal emission")
	assert_false(gate.is_active(), "configuration never mutates the gate")
	assert_eq(game_state.day, 1, "configuration never mutates run state")

func test_day_is_read_only_compatibility() -> void:
	var game_state := _fresh_game_state()
	assert_eq(game_state.day, 1, "day reads from the lifecycle")
	preload("res://tests/support/retained/CalendarGameplayFixture.gd").apply(game_state, {"day": 5})
	assert_eq(game_state.day, 5, "calendar inspection reads its saved day")
	assert_true(FileAccess.file_exists(SURFACE_PATH), "surface inventory must exist")
	if not FileAccess.file_exists(SURFACE_PATH):
		return
	var parsed := StrictJson.parse_object(FileAccess.get_file_as_string(SURFACE_PATH))
	assert_true(parsed.get("ok", false))
	var day_record: Dictionary = {}
	for record: Dictionary in parsed["value"]["records"]:
		if str(record.get("symbol", "")) == "day":
			day_record = record
	assert_eq(str(day_record.get("disposition", "")), "replace",
		"the inventory reports every direct day-assignment caller for migration")
	assert_true(str(day_record.get("contract_test", "")).length() > 0)

## Plan 02 Task 6 (dwm-p2r.32): branch_id/desktop_timeline_generation/causal_day_instance/receipt
## arrive already durably allocated in production; this test supplies a self-consistent placeholder.
func _new_run_receipt(token: String) -> Dictionary:
	return {"receipt_id": "issuer_receipt.fixture-" + token, "purpose": "causal_day_instance",
		"namespace": "fixturenamespace", "counter": 1, "token": token, "numeric_value": null}
