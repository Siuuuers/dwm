extends "res://addons/gut/test.gd"

# Isolate retained semantic fixture dependencies from the authored startup registry.
var _retained_scope := preload("res://tests/support/SceneValidationScope.gd").new()

const FROZEN := preload("res://tests/support/retained/HospitalFrozenContext.gd")
const CONTEXT := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const CONTACTS := preload("res://tests/support/retained/CalendarContactFixture.gd")
const GAME := preload("res://autoload/GameState.gd")
const OWNER := preload("res://tests/support/retained/DialogicPresentationOwnerAdapter.gd")
const PORT := preload("res://tests/support/retained/HospitalPresentationPort.gd")
const SCENE := preload("res://tests/support/retained/HospitalFrozenContext.gd")
const CANON := preload("res://scripts/domain/schedule/ScheduleStateSchema.gd")
class Bridge extends Node:
	signal timeline_finished(timeline_id: String, result: Dictionary)
	var starts: Array[Dictionary] = []
	func is_dialogic_available() -> bool: return true
	func start_timeline_id(id: String, context: Dictionary) -> Dictionary:
		starts.append({"timeline_id": id, "context": context.duplicate(true)})
		return {"ok": true}

func _accepted_sylvia() -> Dictionary:
	var game: Node = autofree(GAME.new())
	game.reset_game()
	var action := "solo:sylvia:day1"
	var archive: Dictionary = preload("res://scripts/validation/StrictJson.gd").parse_object(
		FileAccess.get_file_as_string("res://tests/fixtures/saves/archived_sylvia_contact.json")).value
	var contacts: Dictionary = archive.accepted
	var source_id: String = contacts.schedule_source_receipts.keys()[0]
	game.contacts = contacts
	return {"game": game, "closure": archive.closure, "source_id": source_id,
		"entry": {"slot_index": 0, "action_kind": "solo", "participants": ["sylvia"],
			"schedule_entry_id": "fixture:schedule", "action_id": action,
			"source_receipt_id": source_id}}

func test_schedule_freezes_eligible_scene_without_claiming_a_future_witness() -> void:
	var fixture := _accepted_sylvia()
	if fixture.is_empty(): return
	var transport := {"kind": "hospital", "day": 1,
		"source_entry_ids": ["fixture:schedule"], "miss_receipt_ids": ["fixture:miss"]}
	var before: Dictionary = fixture.game.contacts.duplicate(true)
	var frozen := FROZEN.from_schedule(transport, fixture.game.contacts, [fixture.entry])
	assert_true(frozen.ok, str(frozen))
	if not frozen.ok: return
	var fields: Dictionary = frozen.value.presentation.fields
	assert_true(fields.sylvia_eligible)
	assert_null(fields.sylvia_witness_receipt_id)
	assert_eq(fields.accepted_record_ids, [fixture.source_id])
	assert_eq(fields.unfulfilled_record_ids, [fixture.source_id])
	assert_eq(fixture.game.contacts, before, "freezing does not manufacture a witness or a miss")
	fixture.game.contacts = CONTACTS.make_defaults()
	assert_eq(SCENE.art_participants(fixture.game.contacts, frozen.value), ["sylvia"],
		"later Contacts cannot choose another saved presentation")
	assert_false(FROZEN.from_schedule(transport, fixture.game.contacts, [fixture.entry]).ok,
		"a missing source is refused on first capture")

func test_condition_hospital_names_only_its_already_committed_witness() -> void:
	var fixture := _accepted_sylvia()
	if fixture.is_empty(): return
	var closed: Dictionary = fixture.closure
	var context := {"kind": "hospital", "day": 1,
		"source_entry_ids": closed.output.source_receipt_ids,
		"miss_receipt_ids": closed.output.miss_receipt_ids}
	var frozen := FROZEN.from_condition(context, closed.contacts, closed.output)
	assert_true(frozen.ok, str(frozen))
	if not frozen.ok: return
	assert_eq(frozen.value.presentation.fields.qualifying_cause, "condition_hospital")
	assert_eq(frozen.value.presentation.fields.sylvia_witness_receipt_id,
		closed.output.sylvia_witness.receipt_id)
	assert_false(FROZEN.from_condition(context, fixture.game.contacts, closed.output).ok,
		"planned witness bytes cannot stand in for the committed Contacts witness")

func _context(eligible: bool) -> Dictionary:
	var entry_id := "hospital.faint.day1"
	var built := CONTEXT.build(entry_id, {"entry_id": entry_id, "entry_role": "hospital", "day": 1,
		"qualifying_cause": "schedule_done", "accepted_record_ids": ["fixture:accepted"] if eligible else [],
		"unfulfilled_record_ids": ["fixture:accepted"] if eligible else [],
		"sylvia_eligible": eligible, "sylvia_witness_receipt_id": null})
	assert_true(built.ok, str(built))
	if not built.ok: return {}
	return {"kind": "hospital", "day": 1, "source_entry_ids": [], "miss_receipt_ids": [],
		"presentation": built.value}

func _command(context: Dictionary, suffix: String) -> Dictionary:
	var request := {"resolution_id": "fixture:resolution", "resolution_issuer_receipt": {},
		"stage_id": "fixture:stage", "substage_id": "fixture:intent:" + suffix,
		"route_id": "hospital", "timeline_id": "hospital.faint", "context": context,
		"completion_transaction_id": "fixture:complete:" + suffix, "completion_transaction_provenance": {}}
	request["command_sha256"] = CANON.canonical_sha256(request).value.sha256
	return request

func test_owner_uses_shared_timeline_for_both_frozen_sylvia_variants() -> void:
	var bridge: Node = autofree(Bridge.new())
	var owner := OWNER.new()
	assert_true(owner.configure(bridge).ok)
	assert_true(owner.configure_frozen_hospital_contexts().ok)
	var ordinary := _context(false)
	if ordinary.is_empty(): return
	var ordinary_command := _command(ordinary, "ordinary")
	var started := owner.begin_physical(ordinary_command)
	assert_true(started.ok, str(started))
	assert_eq(bridge.starts.size(), 1, "ordinary fainting starts the same native timeline")
	assert_eq(bridge.starts[0].context, ordinary)
	var sylvia := _context(true)
	if sylvia.is_empty(): return
	assert_true(owner.begin_physical(_command(sylvia, "sylvia")).ok)
	assert_eq(bridge.starts.size(), 2)
	assert_eq(bridge.starts[1].context, sylvia)
	var malformed := sylvia.duplicate(true)
	malformed.presentation.fields.erase("sylvia_eligible")
	assert_false(owner.begin_physical(_command(malformed, "malformed")).ok)
	assert_eq(bridge.starts.size(), 2)

func test_context_requires_exact_schema_source_set_and_matching_day() -> void:
	var context := _context(false)
	if context.is_empty(): return
	var port := PORT.new()
	assert_true(port.configure_frozen_hospital_contexts().ok)
	assert_eq(port._context_error(context), "")
	var wrong_day := context.duplicate(true)
	wrong_day.day = 2
	assert_false(FROZEN.validate(wrong_day).ok)
	var missing := context.duplicate(true)
	missing.erase("presentation")
	assert_false(port._context_error(missing).is_empty())
	var fake_witness := context.duplicate(true)
	fake_witness.presentation.fields.sylvia_witness_receipt_id = "fixture:invented"
	assert_false(FROZEN.validate(fake_witness).ok)
	var extra := context.duplicate(true)
	extra.presentation.fields["live_game"] = autofree(GAME.new())
	assert_false(FROZEN.validate(extra).ok)

func before_each() -> void:
	_retained_scope.install(true)

func after_each() -> void:
	_retained_scope.restore()
