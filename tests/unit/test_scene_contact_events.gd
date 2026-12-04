extends "res://addons/gut/test.gd"
## DEPENDENT suite: compose A's installed successor B2 validator before running.
## Isolated process; real issuer but fake root/in-memory checkpoint, no rendered proof.
const STATE := preload("res://scripts/domain/contact/ContactInvitationState.gd")
const FIXTURE := preload("res://tests/support/SceneContactFixture.gd")
var fixture: RefCounted

func before_all() -> void:
	assert_true(FIXTURE.install_registration().get("ok", false), "requires A successor B2 registration admission")

func before_each() -> void:
	fixture = FIXTURE.new()
	assert_true(fixture.setup().ok)

func test_exact_definition_fields_and_fact_ownership() -> void:
	var registered: Dictionary = STATE.capture_scene_definitions(fixture.registration)
	assert_true(registered.value.messages.is_read_only())
	assert_true(is_same(registered, STATE.capture_scene_definitions(fixture.registration)))
	assert_false(STATE.capture_scene_definitions("1".repeat(64)).ok)
	assert_false(STATE._s_equal({"value": true}, {"value": 1}))
	assert_false(STATE._s_equal({"value": 1}, {"value": 1.0}))
	var good: Dictionary = FIXTURE.definitions()
	assert_true(STATE.validate_scene_definitions(good).ok)
	for key: String in ["messages", "replies"]:
		var extra: Dictionary = good.duplicate(true)
		extra[key][0].day = 1
		assert_false(STATE.validate_scene_definitions(extra).ok)
	var duplicate: Dictionary = good.duplicate(true)
	duplicate.replies[0].source_fact_ids = duplicate.messages[0].read_fact_ids.duplicate()
	assert_false(STATE.validate_scene_definitions(duplicate).ok)
	var alias: Dictionary = good.duplicate(true)
	alias.messages[0].friend_id = &"lavinia"
	assert_false(STATE.validate_scene_definitions(alias).ok)

func test_nested_registration_selects_its_own_contact_text() -> void:
	var manifest := preload("res://scripts/narrative/DialogicEntryManifest.gd")
	var outer := STATE.capture_scene_definitions(fixture.registration)
	var bundle: Dictionary = manifest.scene_registration().value.duplicate(true)
	bundle.contact_definitions.messages[0].texts.en = "Another registered message."
	var scope := preload("res://tests/support/SceneValidationScope.gd").new()
	scope.install(true)
	var selected := manifest.configure_test_scene_registration(bundle)
	assert_true(selected.ok, str(selected))
	if selected.ok:
		var inner := STATE.capture_scene_definitions(selected.value)
		assert_eq(inner.value.messages["TEST.message"].texts.en, "Another registered message.")
	scope.restore()
	assert_same(STATE.capture_scene_definitions(fixture.registration), outer)

func test_message_read_reply_resolve_only_actual_committed_receipts() -> void:
	assert_true(fixture.emit_message().ok)
	assert_false(STATE.validate_scene_facts(fixture.contacts, ["TEST.fact.read"], fixture.registration, fixture.issuer).ok)
	var port: RefCounted = fixture.make_port()
	assert_true(port.request_open_contact("lavinia").ok)
	var prepared: Dictionary = port.prepare_ordinary_reply("lavinia", "TEST.reply")
	assert_true(prepared.ok)
	assert_false(STATE.validate_scene_facts(fixture.contacts, ["TEST.fact.reply"], fixture.registration, fixture.issuer).ok)
	var command: Dictionary = prepared.value.command
	assert_true(port.acknowledge_ordinary_reply(command, command.rendered_line).ok)
	var presentation: RefCounted = fixture.make_presentation(port)
	var projected: Dictionary = presentation.get_projection("lavinia", "en", "ja")
	assert_true(projected.ok)
	if projected.ok: assert_eq(projected.value.entries[1].texts, {"en": "TEST reply.", "ja": "TEST reply."})
	assert_eq(presentation.get_projection("lavinia", "zh-CN").code, &"scene_contact_translation_unavailable")
	var facts: Dictionary = STATE.validate_scene_facts(fixture.contacts,
		["TEST.fact.message", "TEST.fact.read", "TEST.fact.reply"], fixture.registration, fixture.issuer)
	assert_true(facts.ok)
	assert_eq(facts.value.receipts.size(), 3)
	for fact: Dictionary in facts.value.receipts:
		var receipt: Dictionary = fixture.contacts.transaction_receipts[fact.transaction_id]
		assert_has(receipt.source_fact_ids, fact.source_fact_id)
		assert_eq(fact.run_id, receipt.context.identity.run_id)
		assert_eq(fact.counter, receipt.command_issuer_receipt.counter)
	assert_eq(fixture.contacts.next_sequence, 3)
	assert_true(STATE.validate_scene_state(fixture.contacts, fixture.registration, fixture.issuer).ok)

func test_preparation_wrong_draw_and_failed_checkpoint_create_no_reply_fact() -> void:
	assert_true(fixture.emit_message().ok)
	var port: RefCounted = fixture.make_port()
	assert_true(port.request_open_contact("lavinia").ok)
	var before: Dictionary = fixture.contacts.duplicate(true)
	var prepared: Dictionary = port.prepare_ordinary_reply("lavinia", "TEST.reply")
	assert_true(prepared.ok)
	var command: Dictionary = prepared.value.command
	var retained: Dictionary = port.get_pending_ordinary_reply().value
	assert_true(retained.command.rendered_line.is_read_only())
	assert_true(is_same(retained, port.prepare_ordinary_reply("lavinia", "TEST.reply").value))
	var wrong: Dictionary = command.rendered_line.duplicate(true)
	wrong.text = "forged"
	assert_false(port.acknowledge_ordinary_reply(command, wrong).ok)
	fixture.refuse_checkpoint = true
	assert_false(port.acknowledge_ordinary_reply(command, command.rendered_line).ok)
	assert_eq(fixture.contacts, before)
	fixture.refuse_checkpoint = false
	assert_true(port.acknowledge_ordinary_reply(command, command.rendered_line).ok)
	var calls: int = fixture.checkpoint_calls
	assert_true(port.acknowledge_ordinary_reply(command, command.rendered_line).ok)
	assert_eq(fixture.checkpoint_calls, calls, "duplicate ack returns retained result")

func test_selected_session_change_and_preflight_callback_mutation_refuse() -> void:
	assert_true(fixture.emit_message().ok)
	var port: RefCounted = fixture.make_port()
	var before: Dictionary = fixture.contacts.duplicate(true)
	var result: Dictionary = port.request_open_contact("lavinia", func(_preview: Dictionary) -> Dictionary:
		fixture.occurrence = "TEST.changed"
		return {"ok": true})
	assert_false(result.ok)
	assert_eq(fixture.contacts, before)
	assert_true(port.request_open_contact("lavinia").ok)
	var prepared: Dictionary = port.prepare_ordinary_reply("lavinia", "TEST.reply")
	assert_true(prepared.ok)
	fixture.live_session = RefCounted.new()
	assert_false(port.acknowledge_ordinary_reply(prepared.value.command, prepared.value.command.rendered_line).ok)

func test_state_chain_rejects_fact_result_watermark_and_foreign_issuer_forgery() -> void:
	assert_true(fixture.emit_message().ok)
	var original: Dictionary = fixture.contacts.duplicate(true)
	var command: String = original.transaction_receipts.keys()[0]
	for field: String in ["source_fact_ids", "definitions_sha256", "registration_sha256", "result"]:
		var bad: Dictionary = original.duplicate(true)
		bad.transaction_receipts[command][field] = {"wrong": true}
		assert_false(STATE.validate_scene_state(bad, fixture.registration, fixture.issuer).ok, field)
	var changed: Dictionary = original.duplicate(true)
	changed.read_watermarks.lavinia = 1
	assert_false(STATE.validate_scene_state(changed, fixture.registration, fixture.issuer).ok)
	changed = original.duplicate(true)
	changed.transaction_receipts[command].command_issuer_receipt.counter += 1
	assert_false(STATE.validate_scene_state(changed, fixture.registration, fixture.issuer).ok)

func test_projection_does_not_issue_read_or_reply_facts() -> void:
	assert_true(fixture.emit_message().ok)
	var before: Dictionary = fixture.contacts.duplicate(true)
	var port: RefCounted = fixture.make_port()
	var presentation: RefCounted = fixture.make_presentation(port)
	var projected: Dictionary = presentation.get_projection("lavinia", "en", "ja")
	assert_true(projected.ok)
	assert_true(projected.value.unread.lavinia)
	assert_eq(projected.value.entries[0].texts, {"en": "TEST incoming.", "ja": "TEST incoming."})
	projected.value.entries[0].texts.en = "Edited presentation"
	projected.value.unread.lavinia = false
	var refreshed: Dictionary = presentation.get_projection("lavinia")
	assert_eq(refreshed.value.entries[0].texts.en, "TEST incoming.")
	assert_true(refreshed.value.unread.lavinia)
	assert_eq(fixture.contacts, before)
	assert_true(presentation.open_friend("lavinia").ok)
	assert_false(presentation.get_projection("lavinia").value.unread.lavinia)

func test_same_command_replay_and_new_command_duplicate_facts() -> void:
	var command: Dictionary = fixture.command()
	var prepared: Dictionary = STATE.prepare_scene_message(fixture.contacts, "TEST.message", command.command_id,
		command.proof, command.context, fixture.issuer)
	assert_true(fixture.commit_candidate(prepared).ok)
	var replay: Dictionary = STATE.prepare_scene_message(fixture.contacts, "TEST.message", command.command_id,
		command.proof, command.context, fixture.issuer)
	assert_true(replay.ok)
	assert_eq(replay.value.candidate, fixture.contacts)
	fixture.occurrence = "TEST.another"
	assert_false(fixture.emit_message().ok, "same authored fact cannot gain a second operation owner")

func test_reading_a_published_thread_keeps_its_messages_and_detaches_the_watermark() -> void:
	assert_true(fixture.emit_message().ok)
	var before: Dictionary = fixture.contacts
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(before)
	var command: Dictionary = fixture.command()
	var read := STATE.prepare_scene_read(before, "lavinia", command.command_id, command.proof, command.context, fixture.issuer)
	assert_true(read.ok, str(read))
	if not read.ok: return
	assert_same(read.value.candidate.messages, before.messages)
	assert_eq(before.read_watermarks.lavinia, 0)
	assert_eq(read.value.candidate.read_watermarks.lavinia, 1)
	assert_eq(before.transaction_receipts.size(), 1)

func test_reply_ack_guard_precedes_owner_callbacks_and_checks_live_context_again() -> void:
	assert_true(fixture.emit_message().ok)
	var port: RefCounted = fixture.make_port()
	assert_true(port.request_open_contact("lavinia").ok)
	var prepared: Dictionary = port.prepare_ordinary_reply("lavinia", "TEST.reply")
	assert_true(prepared.ok)
	var command: Dictionary = prepared.value.command
	var nested := {}
	fixture.live_validation_hook = func() -> void:
		nested.result = port.acknowledge_ordinary_reply(command, command.rendered_line)
		fixture.occurrence = "TEST.other"
	var before: Dictionary = fixture.contacts.duplicate(true)
	assert_false(port.acknowledge_ordinary_reply(command, command.rendered_line).ok)
	assert_false(nested.result.ok)
	assert_eq(nested.result.code, &"scene_contact_reentrant")
	assert_eq(fixture.contacts, before)

func test_malformed_public_projection_inputs_refuse_without_nested_access() -> void:
	for invalid: Variant in [null, [], {"bad": 7}]:
		var state: Dictionary = STATE.make_scene_defaults()
		state.transaction_receipts = invalid
		assert_false(STATE.scene_reply_choices(state, "lavinia", "en", fixture.registration).ok)
	var state: Dictionary = STATE.make_scene_defaults()
	state.messages = null
	assert_false(STATE.scene_reply_choices(state, "lavinia", "en", fixture.registration).ok)
	state = STATE.make_scene_defaults()
	state.read_watermarks.lavinia = 1.0
	assert_false(STATE.scene_reply_choices(state, "lavinia", "en", fixture.registration).ok)

func test_calendar_extra_wrong_registration_and_float_generation_refuse() -> void:
	var state: Dictionary = STATE.make_scene_defaults()
	state.solo_actions = {}
	assert_false(STATE.validate_scene_state(state, fixture.registration, fixture.issuer).ok)
	var command: Dictionary = fixture.command()
	command.context = command.context.merged({"identity": command.context.identity.merged({"desktop_timeline_generation": 0.0}, true)}, true)
	assert_false(STATE.prepare_scene_message(fixture.contacts, "TEST.message", command.command_id,
		command.proof, command.context, fixture.issuer).ok)
	assert_false(STATE.validate_scene_facts(fixture.contacts, [], "0".repeat(64), fixture.issuer).ok)

func test_ack_uses_the_held_command_when_a_caller_edits_its_own_copy() -> void:
	assert_true(fixture.emit_message().ok)
	var port: RefCounted = fixture.make_port()
	assert_true(port.request_open_contact("lavinia").ok)
	var prepared: Dictionary = port.prepare_ordinary_reply("lavinia", "TEST.reply")
	assert_true(prepared.ok)
	var command: Dictionary = prepared.value.command.duplicate(true)
	var line: Dictionary = command.rendered_line
	var original_id: String = command.command_id
	fixture.live_validation_hook = func() -> void:
		command.reply_id = "TEST.forged"
		line.text = "TEST altered during callback"
	assert_true(port.acknowledge_ordinary_reply(command, line).ok)
	var saved: Dictionary = fixture.contacts.transaction_receipts[original_id]
	assert_eq(saved.result.reply_id, "TEST.reply")
	assert_eq(saved.result.rendered_line.text, "TEST reply.")

func test_retained_contact_receipt_keeps_its_original_story_registration() -> void:
	assert_true(fixture.emit_message().ok)
	var historical: Dictionary = fixture.contacts.duplicate(true)
	var command: String = historical.transaction_receipts.keys()[0]
	# A historical story hash is retained on both receipt and its command
	# context; the real issuer and unchanged Contacts definition still bind it.
	historical.transaction_receipts[command].registration_sha256 = "a".repeat(64)
	historical.transaction_receipts[command].context.registration_sha256 = "a".repeat(64)
	assert_true(STATE.validate_scene_state(historical, fixture.registration, fixture.issuer).ok)
	var mismatched := historical.duplicate(true)
	mismatched.transaction_receipts[command].context.registration_sha256 = "b".repeat(64)
	assert_false(STATE.validate_scene_state(mismatched, fixture.registration, fixture.issuer).ok)
	var current: Dictionary = fixture.command()
	current.context = current.context.merged({"registration_sha256": "a".repeat(64)}, true)
	assert_false(STATE.prepare_scene_message(fixture.contacts, "TEST.message", current.command_id,
		current.proof, current.context, fixture.issuer).ok, "new commands still require installed content")

func test_contact_digest_tracks_nested_changes_under_a_read_only_root() -> void:
	var writer := preload("res://scripts/validation/CanonicalJsonWriter.gd")
	var entries := [{"text": "before"}]
	var state := {"transaction_receipts": {"message": entries}}
	state.make_read_only()
	state.transaction_receipts.make_read_only()
	entries.make_read_only()
	var before := STATE._s_hash(state)
	assert_eq(before, writer.sha256(state))
	entries[0].text = "after"
	assert_ne(STATE._s_hash(state), before)
	assert_eq(STATE._s_hash(state), writer.sha256(state))
	entries[0].make_read_only()
	assert_eq(STATE._s_hash(state), writer.sha256(state))
	assert_eq(STATE._s_hash(state), writer.sha256(state))
	var replacement: Dictionary = state.duplicate(true)
	replacement.transaction_receipts.message[0].text = "new state"
	assert_eq(STATE._s_hash(replacement), writer.sha256(replacement))

func test_replay_fingerprints_match_canonical_bytes_for_private_candidate_fields() -> void:
	var writer := preload("res://scripts/validation/CanonicalJsonWriter.gd")
	var candidate := STATE.make_scene_defaults()
	candidate.transaction_receipts = {"二": {"text": "quote \" and newline\n"}, "a": {}}
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(candidate.transaction_receipts)
	var encoded_receipts := {}
	for id: String in candidate.transaction_receipts:
		encoded_receipts[id] = JSON.stringify(id) + ":" + JSON.stringify(candidate.transaction_receipts[id], "", true)
	for text: String in ["ASCII", "é🌺", "line\n", "control" + String.chr(11)]:
		candidate.messages.lavinia = [{"text": text}]
		assert_eq(STATE._replay_hash(candidate, true), writer.sha256(candidate))
		assert_eq(STATE._replay_hash(candidate, false), writer.sha256(candidate))
		assert_eq(STATE._replay_hash(candidate, true, encoded_receipts), writer.sha256(candidate))
	candidate.messages.lavinia = []
	candidate.zz_extra = "sorts after receipts"
	assert_eq(STATE._replay_hash(candidate, true, encoded_receipts), writer.sha256(candidate))

func test_mixed_mutability_receipts_preserve_replay_and_detect_tampering() -> void:
	assert_true(fixture.emit_message().ok)
	var port: RefCounted = fixture.make_port()
	assert_true(port.request_open_contact("lavinia").ok)
	var mutable: Dictionary = fixture.contacts.duplicate(true)
	mutable.transaction_receipts.make_read_only()
	assert_true(STATE.validate_scene_state(mutable, fixture.registration, fixture.issuer).ok)
	var read: Dictionary = {}
	for receipt: Dictionary in mutable.transaction_receipts.values():
		if receipt.kind == "scene_read": read = receipt
	assert_false(read.is_empty())
	if read.is_empty(): return
	read.result.through_sequence += 1
	var rejected: Dictionary = STATE.validate_scene_state(mutable, fixture.registration, fixture.issuer)
	assert_false(rejected.ok)
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(mutable, true)
	assert_eq(STATE.validate_scene_state(mutable, fixture.registration, fixture.issuer).code, rejected.code)
