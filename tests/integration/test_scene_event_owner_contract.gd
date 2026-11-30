extends "res://addons/gut/test.gd"
## Real production gate/issuer; fake root + retained owner. NON-CRASH proof only.
const FIXTURE := preload("res://tests/support/SceneEventFixture.gd")
const PORT := preload("res://scripts/application/narrative/SceneEventCommandPort.gd")

func _fixture() -> RefCounted:
	var fixture := FIXTURE.new()
	fixture.configure_marker()
	return fixture

func test_installed_registration_reuses_canonical_immutable_bundle() -> void:
	var manifest: Script = load("res://scripts/narrative/DialogicEntryManifest.gd")
	var selected: Dictionary = manifest.scene_contract_tables()
	assert_true(selected.ok)
	var port: RefCounted = PORT.new()
	var installed: Dictionary = port._installed_scene_registration()
	assert_true(installed.ok)
	assert_true(is_same(installed.value, selected.bundle))
	assert_true(installed.value.is_read_only())
	var checked: Dictionary = port.CONTRACT.validate_bundle_structure(installed.value)
	assert_true(checked.ok)
	assert_true(is_same(checked.value, selected.value))

func test_exact_duplicate_and_new_port_apply_once_even_after_frontier_moves() -> void:
	var fixture: RefCounted = _fixture()
	var port: RefCounted = fixture.make_port()
	var first: Dictionary = port.dispatch(fixture.command())
	assert_true(first.ok)
	var state: Dictionary = fixture.observable_state()
	fixture.playback_token = "TEST.playback.2"
	port = fixture.make_port()
	assert_eq(port.dispatch(fixture.command()), first)
	assert_eq(fixture.observable_state(), state)
	assert_false(fixture.gate.is_active())

func test_changed_duplicate_conflicts_without_another_effect() -> void:
	var fixture: RefCounted = _fixture()
	var port: RefCounted = fixture.make_port()
	assert_true(port.dispatch(fixture.command()).ok)
	var changed: Dictionary = fixture.command()
	changed.predecessor = "TEST.altered"
	var state: Dictionary = fixture.observable_state()
	assert_eq(fixture.make_port().dispatch(changed).code, &"event_conflict")
	assert_eq(fixture.observable_state(), state)

func test_uncertain_recreated_port_cannot_repeat_effect_or_advance() -> void:
	var fixture: RefCounted = _fixture()
	fixture.uncertain_next = true
	var port: RefCounted = fixture.make_port()
	assert_eq(port.dispatch(fixture.command()).code, &"event_uncertain")
	assert_eq(fixture.effect_calls, 1)
	assert_eq(fixture.next_ordinal, 0)
	var state: Dictionary = fixture.observable_state()
	fixture.playback_token = "TEST.playback.2"
	port = fixture.make_port()
	assert_eq(port.dispatch(fixture.command()).code, &"event_uncertain")
	var pending: Dictionary = fixture.command()
	var fresh: Dictionary = fixture.issuer.issue(&"transaction_id").value
	pending.command_id = fresh.token
	pending.issuer_receipt = fresh.issuer_receipt
	assert_eq(port.dispatch(pending).code, &"event_pending_custody")
	var changed: Dictionary = fixture.command()
	changed.predecessor = "TEST.altered"
	assert_eq(port.dispatch(changed).code, &"event_conflict")
	assert_eq(fixture.observable_state(), state)
	fixture.resolve_committed()
	state = fixture.observable_state()
	assert_true(fixture.make_port().dispatch(fixture.command()).ok)
	assert_eq(fixture.observable_state(), state)
	assert_eq(fixture.effect_calls, 1)
	assert_eq(fixture.next_ordinal, 1)
	assert_eq(fixture.make_port().dispatch(changed).code, &"event_conflict")

func test_source_registration_token_order_and_issuer_refuse_without_mutation() -> void:
	var fixture: RefCounted = _fixture()
	var port: RefCounted = fixture.make_port()
	var candidates: Array[Dictionary] = []
	var bad: Dictionary = fixture.command()
	bad.source.branch_id = "TEST.wrong"
	candidates.append(bad)
	bad = fixture.command()
	bad.playback_token = "TEST.stale"
	candidates.append(bad)
	bad = fixture.command()
	bad.ordinal = 1
	candidates.append(bad)
	bad = fixture.command()
	bad.event_id = "TEST.unregistered"
	candidates.append(bad)
	bad = fixture.command()
	bad.issuer_receipt.counter += 1
	candidates.append(bad)
	bad = fixture.command()
	bad.predecessor = "TEST.wrong"
	candidates.append(bad)
	bad = fixture.command()
	bad.schema_version = 1
	candidates.append(bad)
	var state: Dictionary = fixture.observable_state()
	for candidate: Dictionary in candidates:
		assert_false(port.dispatch(candidate).ok)
		assert_eq(fixture.observable_state(), state)
		assert_false(fixture.gate.is_active())

func test_suspended_computer_replay_and_real_gate_owners_refuse() -> void:
	for flag: String in ["suspended", "computer_held", "mode"]:
		var fixture: RefCounted = _fixture()
		fixture.set(flag, "rehearsal" if flag == "mode" else true)
		var state: Dictionary = fixture.observable_state()
		assert_eq(fixture.make_port().dispatch(fixture.command()).code, &"event_presentation_held")
		assert_eq(fixture.observable_state(), state)
		assert_false(fixture.gate.is_active())
	for holder: StringName in [&"restore", &"new_run", &"causal_transaction", &"session_abandonment"]:
		var fixture: RefCounted = _fixture()
		var held: Dictionary = fixture.gate.acquire(holder)
		var state: Dictionary = fixture.observable_state()
		assert_eq(fixture.make_port().dispatch(fixture.command()).code, &"TRANSACTION_ACTIVE")
		assert_eq(fixture.observable_state(), state)
		assert_true(fixture.gate.is_lease_active(holder, held.value.token))
		assert_true(fixture.gate.release(holder, held.value.token).ok)

func test_fatal_gate_blocks_even_previously_committed_duplicate() -> void:
	var fixture: RefCounted = _fixture()
	var port: RefCounted = fixture.make_port()
	assert_true(port.dispatch(fixture.command()).ok)
	assert_true(fixture.gate.latch_fatal({"source": "TEST", "phase": "commit", "code": "TEST.failure", "details": {}}).ok)
	var state: Dictionary = fixture.observable_state()
	assert_eq(port.dispatch(fixture.command()).code, &"APPLICATION_FATAL")
	assert_eq(fixture.observable_state(), state)

func test_proven_refusal_can_retry_without_prior_effect_and_publishes_read_only_result() -> void:
	var fixture: RefCounted = _fixture()
	fixture.refuse_next = true
	var port: RefCounted = fixture.make_port()
	var state: Dictionary = fixture.observable_state()
	assert_false(port.dispatch(fixture.command()).ok)
	assert_eq(fixture.observable_state(), state)
	var outcome: Dictionary = port.dispatch(fixture.command())
	assert_true(outcome.ok)
	assert_true(outcome.value.is_read_only())
	assert_eq(port.dispatch(fixture.command()).value.event_id, fixture.command().event_id)
	assert_eq(fixture.effect_calls, 1)

func test_unconfigured_and_rebinding_ports_fail_closed() -> void:
	var port: RefCounted = PORT.new()
	var fixture: RefCounted = _fixture()
	assert_eq(port.dispatch(fixture.command()).code, &"event_port_unconfigured")
	assert_false(port.configure(fixture, RefCounted.new(), fixture.issuer).ok)
	assert_true(port.configure(fixture, fixture.gate, fixture.issuer).ok)
	assert_false(port.configure(fixture, fixture.gate, fixture.issuer).ok)
