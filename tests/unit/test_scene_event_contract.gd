extends "res://addons/gut/test.gd"
const CONTRACT := preload("res://scripts/domain/narrative/SceneEventContract.gd")
const STRICT := preload("res://scripts/validation/StrictJson.gd")
const FIXTURE := preload("res://tests/support/SceneEventFixture.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const WRITER_CORPUS := preload("res://tests/support/CanonicalWriterCompatibilityCorpus.gd")

func test_scene_comparison_preserves_nested_values_types_and_container_order() -> void:
	var first := {"captions": [{"line_id": "line.one", "serial": 9007199254740993}],
		"settings": {"volume": 0.5, "enabled": true}, "target": null}
	var reordered := {"target": null, "settings": {"enabled": true, "volume": 0.5},
		"captions": first.captions.duplicate(true)}
	assert_true(CONTRACT._equal(first, reordered))
	reordered.captions[0].serial = 9007199254740992
	assert_false(CONTRACT._equal(first, reordered))
	assert_false(CONTRACT._equal({"count": 1}, {"count": 1.0}))
	assert_false(CONTRACT._equal({"line": "one"}, {"line": &"one"}))
	assert_false(CONTRACT._equal(["one", "two"], ["two", "one"]))
	assert_false(CONTRACT._equal({"volume": 0.5}, {"volume": 0.500001}))
	assert_true(CONTRACT._equal({}, {}))
	assert_true(CONTRACT._equal(null, null))

func test_all_nine_registered_kinds_have_narrow_fixture_payloads() -> void:
	var fixture: RefCounted = FIXTURE.new()
	var kinds := {}
	for event: Dictionary in fixture.events:
		assert_true(CONTRACT.inspect(event).ok, event.kind)
		assert_true(CONTRACT.match_registration(event, fixture.registrations[event.event_id]).ok)
		kinds[event.kind] = true
	assert_eq(kinds.size(), 9)

func test_token_is_ephemeral_but_payload_and_source_are_semantic() -> void:
	var fixture: RefCounted = FIXTURE.new()
	var event: Dictionary = fixture.event_at(0)
	var first: Dictionary = CONTRACT.inspect(event)
	event.playback_token = "TEST.next.process"
	assert_eq(CONTRACT.inspect(event).value, first.value)
	event.payload.scene_id = "TEST.other"
	assert_ne(CONTRACT.inspect(event).value.digest, first.value.digest)
	event = fixture.event_at(0)
	event.source.scene_occurrence = "TEST.other"
	assert_ne(CONTRACT.inspect(event).value.digest, first.value.digest)

func test_closed_envelope_rejects_malformed_values_without_throwing() -> void:
	var fixture: RefCounted = FIXTURE.new()
	for value: Variant in [null, [], "event", {}, 1]: assert_false(CONTRACT.inspect(value).ok)
	for key: String in CONTRACT.ENVELOPE_KEYS:
		var missing: Dictionary = fixture.event_at(0)
		missing.erase(key)
		assert_false(CONTRACT.inspect(missing).ok, key)
	var cases := {"schema_version": 1.0, "source": [], "event_id": "res://bad.gd", "ordinal": -1,
		"predecessor": null, "kind": "unregistered", "payload": {}, "command_id": "", "issuer_receipt": [], "playback_token": ""}
	for key: String in cases:
		var invalid: Dictionary = fixture.event_at(0)
		invalid[key] = cases[key]
		assert_false(CONTRACT.inspect(invalid).ok, key)
	var extra: Dictionary = fixture.event_at(0)
	extra.raw_signal = true
	assert_false(CONTRACT.inspect(extra).ok)

func test_source_and_payload_types_are_strict_and_no_paths_are_commands() -> void:
	var fixture: RefCounted = FIXTURE.new()
	for key: String in CONTRACT.SOURCE_KEYS:
		var bad: Dictionary = fixture.event_at(0)
		bad.source[key] = 1.0
		assert_false(CONTRACT.inspect(bad).ok, key)
	for event: Dictionary in fixture.events:
		for key: String in event.payload:
			var bad: Dictionary = event.duplicate(true)
			bad.payload[key] = []
			assert_false(CONTRACT.inspect(bad).ok, event.kind + key)
		var extra: Dictionary = event.duplicate(true)
		extra.payload.raw_path = "res://evil.gd"
		assert_false(CONTRACT.inspect(extra).ok)

func test_day_bounds_and_parameter_dictionary_are_closed_primitives() -> void:
	var fixture: RefCounted = FIXTURE.new()
	var day: Dictionary = fixture.event_at(3)
	for value: Variant in [0, 8, 1.0, true, "1"]:
		day.payload.target_day = value
		assert_false(CONTRACT.inspect(day).ok)
	var notice: Dictionary = fixture.event_at(6)
	for value: Variant in [[], {"nested": {}}, {"object": RefCounted.new()}, {1: "wrong key"}]:
		notice.payload.parameters = value
		assert_false(CONTRACT.inspect(notice).ok)

func test_registration_matches_whole_payload_identity_and_predecessor() -> void:
	var fixture: RefCounted = FIXTURE.new()
	var event: Dictionary = fixture.event_at(0)
	assert_false(CONTRACT.match_registration(event, null).ok)
	for key: String in CONTRACT.RECORD_KEYS:
		var record: Dictionary = fixture.registrations[event.event_id].duplicate(true)
		record[key] = "TEST.changed"
		assert_false(CONTRACT.match_registration(event, record).ok, key)

func test_event_inspection_leaves_source_and_registration_editable() -> void:
	var fixture: RefCounted = FIXTURE.new()
	var event: Dictionary = fixture.event_at(0)
	var result: Dictionary = CONTRACT.inspect(event)
	var initial_digest: String = result.value.digest
	assert_eq(event.payload.scene_id, "TEST.A")
	event.payload.scene_id = "TEST.changed"
	assert_ne(CONTRACT.inspect(event).value.digest, initial_digest)
	assert_eq(fixture.registrations[event.event_id].payload.scene_id, "TEST.A")

# These TEST-only nested registration placeholders exercise G's nonwired table
# contract. A's nested validators/installed DTL and real disk custody are separate.
func _scene_bundle() -> Dictionary:
	return {"kind": "scene_reading_registration", "schema_version": 1,
		"entry_manifest": {"TEST": "manifest"}, "context_registry": {"TEST": "contexts"},
		"ids_registry": {"TEST": "ids"}, "caption_registry": {"TEST": "captions"},
		"scene_programme": {"kind": "scene_programme", "schema_version": 1, "entries": [
			{"entry_id": "TEST.scene", "content_version": 1, "content_sha256": "a".repeat(64),
				"program_sha256": "b".repeat(64), "markers": [
					{"marker_id": "TEST.transition", "label": "TEST.exit", "after_line_id": "TEST.line",
						"kind": "scene.transition", "payload": {"target_id": "TEST.target"}}]}]},
		"targets": [{"target_id": "TEST.target", "target": {"kind": "scene", "entry_id": "TEST.scene",
			"label": "TEST.scene", "content_version": 1, "program_sha256": "b".repeat(64)}}],
		"board_profiles": [], "challenges": [], "contacts": []}

func _scene_event() -> Dictionary:
	var fixture: RefCounted = FIXTURE.new()
	var event: Dictionary = fixture.event_at(0)
	event.schema_version = 2
	event.event_id = "TEST.transition"
	event.kind = "scene.transition"
	event.payload = {"target_id": "TEST.target"}
	return event

func _scene_anchor() -> Dictionary:
	return {"session_id": "TEST.occurrence", "entry_id": "TEST.scene", "content_version": 1,
		"catalogue_fingerprint": "TEST.catalogue", "publication_id": "TEST.publication", "line_id": "TEST.line"}

func test_scene_bundle_binds_every_nested_document_and_g_table() -> void:
	var bundle := _scene_bundle()
	var first: Dictionary = CONTRACT.bundle_fingerprint(bundle)
	assert_true(first.ok)
	for key: String in ["entry_manifest", "context_registry", "ids_registry", "caption_registry"]:
		var changed: Dictionary = bundle.duplicate(true)
		changed[key].TEST = "changed"
		assert_ne(CONTRACT.bundle_fingerprint(changed).value, first.value, key)
	var changed: Dictionary = bundle.duplicate(true)
	changed.targets[0].target.kind = "ending"
	assert_ne(CONTRACT.bundle_fingerprint(changed).value, first.value)
	changed = bundle.duplicate(true)
	changed.scene_programme.entries[0].content_sha256 = "c".repeat(64)
	assert_ne(CONTRACT.bundle_fingerprint(changed).value, first.value)
	changed = bundle.duplicate(true)
	changed.targets.append(changed.targets[0].duplicate(true))
	assert_false(CONTRACT.validate_bundle_structure(changed).ok)
	changed = bundle.duplicate(true)
	changed.extra_table = []
	assert_false(CONTRACT.validate_bundle_structure(changed).ok)

func test_scene_marker_binds_whole_source_payload_and_registered_version() -> void:
	var bundle := _scene_bundle()
	var event := _scene_event()
	assert_true(CONTRACT.inspect_scene(event, bundle).ok)
	for pair: Array in [["event_id", "TEST.unknown"], ["payload", {"target_id": "TEST.other"}], ["schema_version", 2.0]]:
		var bad: Dictionary = event.duplicate(true)
		bad[pair[0]] = pair[1]
		assert_false(CONTRACT.inspect_scene(bad, bundle).ok)
	event.source.content_version = 2
	assert_false(CONTRACT.inspect_scene(event, bundle).ok)
	assert_false(CONTRACT.match_registration(_scene_event(), {}).ok, "scene2 cannot use legacy per-record registration")
	assert_false(CONTRACT.inspect_notification_receipt(_scene_event(), _scene_anchor()).ok)
	var fixture: RefCounted = FIXTURE.new()
	var notification: Dictionary = fixture.event_at(6)
	notification.schema_version = 2
	assert_false(CONTRACT.inspect(notification).ok, "legacy application port cannot admit scene2")
	assert_false(CONTRACT.inspect_notification_receipt(notification, _scene_anchor()).ok)
	assert_false(CONTRACT.match_registration(notification, fixture.registrations[notification.event_id]).ok)

func test_local_return_targets_are_structural_and_callable_targets_require_entry() -> void:
	for kind: String in ["local", "return"]:
		var bundle := _scene_bundle()
		bundle.targets[0].target.kind = kind
		bundle.targets[0].target.label = "TEST.internal"
		assert_true(CONTRACT.validate_bundle_structure(bundle).ok, "installed-label existence belongs to trusted DTL registration")
		for pair: Array in [["kind", "unknown"], ["entry_id", "TEST.missing"], ["label", ""], ["content_version", 2], ["program_sha256", "d".repeat(64)]]:
			var bad: Dictionary = bundle.duplicate(true)
			bad.targets[0].target[pair[0]] = pair[1]
			assert_false(CONTRACT.validate_bundle_structure(bad).ok)
		bundle.targets[0].target.extra = true
		assert_false(CONTRACT.validate_bundle_structure(bundle).ok)
	for kind: String in ["scene", "contact", "ending"]:
		var bundle := _scene_bundle()
		bundle.targets[0].target.kind = kind
		assert_true(CONTRACT.validate_bundle_structure(bundle).ok)
		bundle.targets[0].target.label = "TEST.exit"
		assert_false(CONTRACT.validate_bundle_structure(bundle).ok)

func test_authentic_registration_accepts_ordinary_return_label_without_effect_marker() -> void:
	var text := FileAccess.get_file_as_string("res://tests/fixtures/dialogic/scene_reading_registration_compat.json")
	assert_eq(text.sha256_text(), "099e0ef79457c1bb56ecd06849f5c0abf3cd829d71b355f3d0292822a04a4f4b")
	var parsed: Dictionary = STRICT.parse_object(text)
	assert_true(parsed.ok)
	if not parsed.ok: return
	var bundle: Dictionary = parsed.value
	assert_eq(bundle.targets[0].target.kind, "return")
	assert_eq(bundle.targets[0].target.label, "scene.test.a.loop")
	assert_eq(bundle.scene_programme.entries[1].entry_id, "scene.test.a")
	assert_eq(bundle.scene_programme.entries[1].markers, [])
	assert_true(CONTRACT.validate_bundle_structure(bundle).ok, "structural compatibility only; full installed DTL validation belongs to A")

func test_original_scene_completion_has_exact_nine_canonical_projections() -> void:
	var event := _scene_event()
	var request: Dictionary = CONTRACT.scene_completion_request(event, _scene_anchor(), _scene_bundle())
	assert_true(request.ok)
	assert_eq(request.value.ordinal, 0)
	assert_eq(request.value.child_kind, "scene_day_completion")
	assert_eq(request.value.parent_receipt_id, event.issuer_receipt.receipt_id)
	assert_eq(request.value.source_ids.size(), 9)
	assert_has(request.value.source_ids, 'role="scene_day_complete"')
	assert_has(request.value.source_ids, 'successor_id="TEST.target"')
	assert_has(request.value.source_ids, 'source_scene_occurrence="TEST.occurrence"')
	var changed: Dictionary = event.duplicate(true)
	changed.playback_token = "TEST.restarted"
	assert_eq(CONTRACT.scene_completion_request(changed, _scene_anchor(), _scene_bundle()), request)
	var anchor := _scene_anchor()
	anchor.publication_id = "TEST.other"
	assert_ne(CONTRACT.scene_completion_request(event, anchor, _scene_bundle()), request)

func test_transition_receipt_rederives_c0_instead_of_accepting_an_arbitrary_child() -> void:
	var event := _scene_event()
	var bundle := _scene_bundle()
	var request: Dictionary = CONTRACT.scene_completion_request(event, _scene_anchor(), bundle).value
	var parent: Dictionary = event.issuer_receipt
	var encoded: Dictionary = CONTRACT.WRITER.stringify(request.source_ids)
	var child := "scene_day_completion." + ("desktop_child_v1\n%s\n%d\n%s\n%s\n%d\n%s" % [
		parent.namespace, parent.counter, request.parent_receipt_id, request.child_kind, request.ordinal, encoded.value]).sha256_text()
	var result := {"kind": "scene_transition_accepted", "source_scene_occurrence": event.source.scene_occurrence,
		"target_id": "TEST.target", "target": bundle.targets[0].target.duplicate(true), "resolution_receipt": {
			"receipt_id": child, "provenance": {"schema_version": 1, "parent_receipt_id": request.parent_receipt_id,
				"child_kind": request.child_kind, "ordinal": 0, "source_ids": request.source_ids, "child_id": child}}}
	var accepted: Dictionary = CONTRACT.make_scene_receipt(event, _scene_anchor(), result, bundle)
	assert_true(accepted.ok)
	assert_eq(accepted.value.scene_event.schema_version, 2)
	assert_true(accepted.value.scene_event.result.resolution_receipt.provenance.source_ids.is_read_only())
	result = result.duplicate(true)
	result.resolution_receipt.provenance.source_ids[0] = 'command_id="TEST.forged"'
	assert_false(CONTRACT.make_scene_receipt(event, _scene_anchor(), result, bundle).ok)
	assert_ne(accepted.value.scene_event.result, result, "returned canonical receipt is detached")

func test_scene_tables_reject_dangling_markers_unsorted_ids_and_untyped_hashes() -> void:
	var bundle := _scene_bundle()
	bundle.scene_programme.entries[0].markers[0].payload.target_id = "TEST.missing"
	assert_false(CONTRACT.validate_bundle_structure(bundle).ok)
	bundle = _scene_bundle()
	bundle.scene_programme.entries[0].content_sha256 = "A".repeat(64)
	assert_false(CONTRACT.validate_bundle_structure(bundle).ok)
	bundle = _scene_bundle()
	var first: Dictionary = bundle.targets[0].duplicate(true)
	first.target_id = "AAA"
	bundle.targets.append(first)
	assert_false(CONTRACT.validate_bundle_structure(bundle).ok)
	bundle = _scene_bundle()
	bundle.scene_programme.entries[0].markers[0].ordinal = 0
	assert_false(CONTRACT.validate_bundle_structure(bundle).ok, "traversal ordinal is not a static marker index")

func _challenge_bundle() -> Dictionary:
	var bundle := _scene_bundle()
	bundle.scene_programme.entries[0].markers.append({"marker_id": "TEST.playable", "label": "TEST.playable.label",
		"after_line_id": "TEST.line", "kind": "challenge.playable", "payload": {"challenge_id": "TEST.challenge"}})
	bundle.scene_programme.entries[0].markers.append({"marker_id": "TEST.end", "label": "TEST.end.label",
		"after_line_id": "TEST.line", "kind": "challenge.end", "payload": {"challenge_id": "TEST.challenge"}})
	bundle.board_profiles = [{"board_profile_id": "TEST.profile", "board_kind": "TEST.board", "difficulty_id": "TEST.difficulty",
		"width": 8, "height": 8, "base_mine_count": 10, "generator_version": "dwm_generator_v1",
		"verifier_version": "visible_deduction_v1", "capability_policy_id": "TEST.policy"}]
	bundle.challenges = [{"challenge_id": "TEST.challenge", "entry_id": "TEST.scene", "playable_marker_id": "TEST.playable",
		"end_marker_id": "TEST.end", "board_profile_id": "TEST.profile", "targets": {
			"never_started": "TEST.target", "unfinished": "TEST.target", "lost": "TEST.target", "won": "TEST.target"}}]
	return bundle

func test_challenge_closure_separates_never_started_from_exact_attempt_proof() -> void:
	var bundle := _challenge_bundle()
	var event := _scene_event()
	event.event_id = "TEST.end"
	event.kind = "challenge.end"
	event.payload = {"challenge_id": "TEST.challenge"}
	var encoded: Dictionary = CONTRACT.WRITER.stringify([event.source.scene_occurrence, "TEST.challenge"])
	var occurrence := str(encoded.value).sha256_text()
	var result := {"kind": "challenge_closed", "challenge_occurrence": occurrence, "playable_command_id": "TEST.playable.command",
		"attempt_proof": null, "outcome": "never_started", "target_id": "TEST.target"}
	assert_true(CONTRACT.validate_scene_result(event, result, bundle).ok)
	result.outcome = "unfinished"
	assert_false(CONTRACT.validate_scene_result(event, result, bundle).ok)
	result.attempt_proof = {"run_id": event.source.run_id, "slot_id": "scene.challenge." + occurrence,
		"attempt_id": "TEST.board.token", "branch_id": "TEST.branch", "generation": 1, "revision": 1,
		"record_sha256": "a".repeat(64), "publication": {"kind": "live", "state_sha256": "b".repeat(64)}}
	for outcome: String in ["unfinished", "lost", "won"]:
		result.outcome = outcome
		assert_true(CONTRACT.validate_scene_result(event, result, bundle).ok, outcome)
	result.outcome = "never_started"
	assert_false(CONTRACT.validate_scene_result(event, result, bundle).ok)
	result.outcome = "unfinished"
	result.attempt_proof.slot_id = "scene.challenge." + "c".repeat(64)
	assert_true(CONTRACT.validate_scene_result(event, result, bundle).ok,
		"shape permits retained physical A; GameState authenticates selected A against current story B")
	result.attempt_proof.slot_id = "scene.challenge.other"
	assert_false(CONTRACT.validate_scene_result(event, result, bundle).ok)

func test_every_additional_table_is_in_the_one_bundle_fingerprint() -> void:
	var bundle := _challenge_bundle()
	var first: Dictionary = CONTRACT.bundle_fingerprint(bundle)
	assert_true(first.ok)
	var changed: Dictionary = bundle.duplicate(true)
	changed.board_profiles[0].capability_policy_id = "TEST.other.policy"
	assert_ne(CONTRACT.bundle_fingerprint(changed).value, first.value)
	changed = bundle.duplicate(true)
	changed.targets[0].target.kind = "return"
	changed.targets[0].target.label = "TEST.exit"
	changed.contacts = [{"contact_event_id": "TEST.contact", "entry_id": "TEST.scene",
		"source_fact_ids": ["TEST.fact"], "return_target_id": "TEST.target"}]
	var contact_fingerprint: Dictionary = CONTRACT.bundle_fingerprint(changed)
	assert_true(contact_fingerprint.ok)
	changed.contacts[0].source_fact_ids = ["TEST.other.fact"]
	assert_ne(CONTRACT.bundle_fingerprint(changed).value, contact_fingerprint.value)
	changed.contacts[0].source_fact_ids = ["TEST.fact", "TEST.fact"]
	assert_false(CONTRACT.bundle_fingerprint(changed).ok)

func test_scene_admission_shape_never_claims_pristine_or_checkpoint_authentication() -> void:
	var bundle := _scene_bundle()
	var result := {"kind": "scene_admitted", "occurrence_id": "TEST.command", "entry_id": "TEST.scene",
		"target_id": "TEST.target", "source_checkpoint": {"checkpoint_id": "TEST.checkpoint",
			"checkpoint_sequence": 1, "snapshot_sha256": "a".repeat(64)}, "trigger_command_id": null, "return_to": null}
	assert_true(CONTRACT.validate_scene_admission(result, bundle).ok)
	result.resolution_receipt = {}
	assert_false(CONTRACT.validate_scene_admission(result, bundle).ok, "C0 exists only in original transition result")
	result.erase("resolution_receipt")
	result.source_checkpoint.checkpoint_sequence = 1.0
	assert_false(CONTRACT.validate_scene_admission(result, bundle).ok)

func test_scene_contract_rejects_engine_string_aliases_before_canonicalization() -> void:
	var bundle := _scene_bundle()
	bundle.kind = &"scene_reading_registration"
	assert_false(CONTRACT.validate_bundle_structure(bundle).ok)
	bundle = _scene_bundle()
	bundle.entry_manifest.TEST = &"manifest"
	assert_false(CONTRACT.validate_bundle_structure(bundle).ok)
	var event := _scene_event()
	event.issuer_receipt.token = StringName(event.command_id)
	assert_false(CONTRACT.inspect_scene(event, _scene_bundle()).ok)
	var result := {"kind": &"scene_admitted", "occurrence_id": "TEST.command", "entry_id": "TEST.scene",
		"target_id": "TEST.target", "source_checkpoint": {"checkpoint_id": "TEST.checkpoint",
			"checkpoint_sequence": 1, "snapshot_sha256": "a".repeat(64)}, "trigger_command_id": null, "return_to": null}
	assert_false(CONTRACT.validate_scene_admission(result, _scene_bundle()).ok)


func _playable_event() -> Dictionary:
	var event := _scene_event()
	event.event_id = "TEST.playable"
	event.kind = "challenge.playable"
	event.payload = {"challenge_id": "TEST.challenge"}
	return event

func _playable_result() -> Dictionary:
	# Independent fixed vector for canonical JSON ["TEST.occurrence","TEST.challenge"].
	return {"kind": "challenge_playable", "challenge_occurrence": "db23df5fa0bcdb2aa7d9d45ac6809a5c7a02a389f2e83a768d8699a195d8490d"}

func test_playable_result_is_exact_availability_not_start_or_closure() -> void:
	var event := _playable_event()
	var result := _playable_result()
	var bundle := _challenge_bundle()
	assert_true(CONTRACT.inspect_scene(event, bundle).ok)
	assert_true(CONTRACT.validate_scene_result(event, result, bundle).ok)
	var receipt: Dictionary = CONTRACT.make_scene_receipt(event, _scene_anchor(), result, bundle)
	assert_true(receipt.ok)
	if not receipt.ok: return
	assert_eq(receipt.value.scene_event.result, result)
	assert_eq(receipt.value.scene_event.result.size(), 2)
	assert_eq(receipt.value.transaction_id, event.command_id)
	assert_eq(receipt.value.scene_event.schema_version, 2)
	assert_false(receipt.value.scene_event.semantic.has("playback_token"))
	assert_eq(receipt.value.request_fingerprint, CONTRACT.inspect_scene(event, bundle).value.digest)
	for field: String in ["attempt_id", "attempt_proof", "board", "outcome", "target_id", "playable_command_id", "profile_branch"]:
		var polluted: Dictionary = result.duplicate(true)
		polluted[field] = null
		assert_false(CONTRACT.validate_scene_result(event, polluted, bundle).ok, field)

func test_playable_result_rejects_missing_extra_and_non_json_members() -> void:
	var event := _playable_event()
	var bundle := _challenge_bundle()
	for value: Variant in [null, [], "challenge_playable", 1, true, {}, {"kind": "challenge_playable"},
			{"challenge_occurrence": _playable_result().challenge_occurrence}]:
		assert_false(CONTRACT.validate_scene_result(event, value, bundle).ok)
	for field: String in ["kind", "challenge_occurrence"]:
		for value: Variant in [null, 1, 1.0, true, [], {}, &"challenge_playable"]:
			var bad := _playable_result()
			bad[field] = value
			assert_false(CONTRACT.validate_scene_result(event, bad, bundle).ok, field)
	var named_hash := _playable_result()
	named_hash.challenge_occurrence = StringName(named_hash.challenge_occurrence)
	assert_false(CONTRACT.validate_scene_result(event, named_hash, bundle).ok)
	var extra := _playable_result()
	extra[1] = "not a JSON object key"
	assert_false(CONTRACT.validate_scene_result(event, extra, bundle).ok)

func test_playable_result_requires_lowercase_exact_occurrence_hash() -> void:
	var expected := _playable_result()
	var encoded: Dictionary = CONTRACT.WRITER.stringify(["TEST.occurrence", "TEST.challenge"])
	assert_eq(str(encoded.value).sha256_text(), expected.challenge_occurrence)
	for value: String in ["", "0".repeat(64), "g".repeat(64), "a".repeat(63), "a".repeat(65),
			expected.challenge_occurrence.to_upper(), " " + expected.challenge_occurrence, expected.challenge_occurrence + "\n"]:
		var bad := _playable_result()
		bad.challenge_occurrence = value
		assert_false(CONTRACT.validate_scene_result(_playable_event(), bad, _challenge_bundle()).ok)

func test_playable_result_binds_registered_marker_kind_payload_and_version() -> void:
	var bundle := _challenge_bundle()
	var result := _playable_result()
	for pair: Array in [["schema_version", 1], ["schema_version", 2.0], ["event_id", "TEST.end"],
			["event_id", "TEST.unregistered"], ["kind", "challenge.end"], ["kind", "notification.set"],
			["payload", {"challenge_id": "TEST.foreign"}], ["payload", {"challenge_id": "TEST.challenge", "start": true}]]:
		var bad := _playable_event()
		bad[pair[0]] = pair[1]
		assert_false(CONTRACT.validate_scene_result(bad, result, bundle).ok, str(pair))
	var end := _playable_event()
	end.event_id = "TEST.end"
	end.kind = "challenge.end"
	assert_true(CONTRACT.inspect_scene(end, bundle).ok)
	assert_false(CONTRACT.validate_scene_result(end, result, bundle).ok)
	assert_false(CONTRACT.validate_scene_result(_scene_event(), result, bundle).ok)
	var version := _playable_event()
	version.source.content_version = 2
	assert_false(CONTRACT.validate_scene_result(version, result, bundle).ok)

func test_playable_result_rederives_occurrence_from_semantic_source() -> void:
	var event := _playable_event()
	var bundle := _challenge_bundle()
	var result := _playable_result()
	event.source.scene_occurrence = "TEST.other.occurrence"
	assert_true(CONTRACT.inspect_scene(event, bundle).ok)
	assert_false(CONTRACT.validate_scene_result(event, result, bundle).ok)
	var encoded: Dictionary = CONTRACT.WRITER.stringify([event.source.scene_occurrence, event.payload.challenge_id])
	result.challenge_occurrence = str(encoded.value).sha256_text()
	assert_true(CONTRACT.validate_scene_result(event, result, bundle).ok)
	# Structural result validity is not issuer, admission, cursor, or disk proof.
	assert_false(CONTRACT.make_scene_receipt(event, _scene_anchor(), result, bundle).ok)

func test_playable_receipt_keeps_semantic_identity_across_live_token_change() -> void:
	var event := _playable_event()
	var bundle := _challenge_bundle()
	var result := _playable_result()
	var first: Dictionary = CONTRACT.make_scene_receipt(event, _scene_anchor(), result, bundle)
	assert_true(first.ok)
	if not first.ok: return
	event.playback_token = "TEST.new.authenticated.process"
	var retried: Dictionary = CONTRACT.make_scene_receipt(event, _scene_anchor(), result, bundle)
	assert_eq(retried, first)
	# Authentication of that new token remains the application port's responsibility.
	var moved: Dictionary = event.duplicate(true)
	moved.source.branch_id = "TEST.other.branch"
	assert_ne(CONTRACT.inspect_scene(moved, bundle).value.digest, first.value.request_fingerprint)

func test_playable_receipt_requires_exact_predecessor_anchor_and_detaches_result() -> void:
	var event := _playable_event()
	var bundle := _challenge_bundle()
	var result := _playable_result()
	var anchor := _scene_anchor()
	var original_event: Dictionary = event.duplicate(true)
	var original_bundle: Dictionary = bundle.duplicate(true)
	var first: Dictionary = CONTRACT.make_scene_receipt(event, anchor, result, bundle)
	assert_true(first.ok)
	if not first.ok: return
	assert_true(first.value.scene_event.result.is_read_only())
	assert_same(result, first.value.scene_event.result)
	assert_eq(result, _playable_result())
	assert_eq(event, original_event)
	assert_eq(bundle, original_bundle)
	assert_same(first.value.scene_event.reading_anchor, anchor)
	assert_true(anchor.is_read_only())
	anchor = anchor.merged({"line_id": "TEST.other.line"}, true)
	assert_false(CONTRACT.make_scene_receipt(event, anchor, result, bundle).ok)
	anchor = _scene_anchor()
	anchor.session_id = "TEST.other.occurrence"
	assert_false(CONTRACT.make_scene_receipt(event, anchor, result, bundle).ok)
	assert_eq(event, original_event)
	assert_eq(bundle, original_bundle)

# These combined faults pin public refusal precedence while internal pure work is
# shared. Each public entry still validates its own supplied envelope and bundle.
func test_scene_public_entries_preserve_mixed_invalid_refusal_order() -> void:
	var event := _scene_event()
	event.schema_version = 1
	assert_eq(CONTRACT.inspect_scene(event, {}).code, &"scene_event_version_invalid")
	assert_eq(CONTRACT.scene_completion_request(event, {}, {}).code, &"scene_event_version_invalid")
	assert_eq(CONTRACT.make_scene_receipt(event, {}, {}, {}).code, &"scene_event_version_invalid")
	assert_eq(CONTRACT.validate_scene_result(event, {}, {}).code, &"scene_event_version_invalid")
	event = _scene_event()
	assert_eq(CONTRACT.inspect_scene(event, {}).code, &"scene_bundle_invalid")
	assert_eq(CONTRACT.scene_completion_request(event, {}, {}).code, &"scene_bundle_invalid")
	assert_eq(CONTRACT.make_scene_receipt(event, {}, {}, {}).code, &"scene_bundle_invalid")
	assert_eq(CONTRACT.validate_scene_result(event, {}, {}).code, &"scene_bundle_invalid")
	var bundle := _scene_bundle()
	assert_eq(CONTRACT.scene_completion_request(event, {}, bundle).code, &"scene_completion_source_invalid")
	assert_eq(CONTRACT.make_scene_receipt(event, {}, {}, bundle).code, &"event_anchor_invalid")
	assert_eq(CONTRACT.make_scene_receipt(event, _scene_anchor(), {}, bundle).code, &"scene_result_invalid")
	assert_eq(CONTRACT.validate_scene_result(event, {}, bundle).code, &"scene_result_invalid")

func test_scene_inspection_returns_fingerprints_and_revalidates_later_bundle() -> void:
	var event := _scene_event()
	var bundle := _scene_bundle()
	var original: Dictionary = bundle.duplicate(true)
	var checked: Dictionary = CONTRACT.inspect_scene(event, bundle)
	assert_true(checked.ok)
	if not checked.ok: return
	assert_eq(checked.value.size(), 2)
	assert_eq(checked.value.digest.length(), 64)
	assert_eq(bundle, original)
	assert_eq(event.payload.target_id, "TEST.target")
	bundle.entry_manifest.TEST = "changed"
	var changed: Dictionary = CONTRACT.inspect_scene(event, bundle)
	assert_true(changed.ok)
	if not changed.ok: return
	assert_ne(changed.value.registration_fingerprint, checked.value.registration_fingerprint)
	bundle.extra_table = []
	assert_eq(CONTRACT.inspect_scene(event, bundle).code, &"scene_bundle_invalid")
	assert_eq(CONTRACT.scene_completion_request(event, _scene_anchor(), bundle).code, &"scene_bundle_invalid")
	assert_eq(CONTRACT.make_scene_receipt(event, _scene_anchor(), {}, bundle).code, &"scene_bundle_invalid")
	assert_eq(CONTRACT.validate_scene_result(event, {}, bundle).code, &"scene_bundle_invalid")


# Public admission validation must keep fresh bundle validation and first refusal.
func test_admission_public_validation_rechecks_bundle_before_result() -> void:
	var bundle := _scene_bundle()
	var result := {"kind": "scene_admitted", "occurrence_id": "TEST.command", "entry_id": "TEST.scene",
		"target_id": "TEST.target", "source_checkpoint": {"checkpoint_id": "TEST.checkpoint",
			"checkpoint_sequence": 1, "snapshot_sha256": "a".repeat(64)}, "trigger_command_id": null, "return_to": null}
	var original_result: Dictionary = result.duplicate(true)
	assert_true(CONTRACT.validate_scene_admission(result, bundle).ok)
	bundle.extra_table = []
	var original_bundle: Dictionary = bundle.duplicate(true)
	assert_eq(CONTRACT.validate_scene_admission(result, bundle).code, &"scene_bundle_invalid")
	assert_eq(CONTRACT.validate_scene_admission({}, bundle).code, &"scene_bundle_invalid")
	assert_eq(result, original_result)
	assert_eq(bundle, original_bundle)
	bundle.erase("extra_table")
	assert_eq(CONTRACT.validate_scene_admission({}, bundle).code, &"scene_admission_invalid")
	result.source_checkpoint.checkpoint_sequence = 1.0
	assert_eq(CONTRACT.validate_scene_admission(result, bundle).code, &"scene_admission_invalid")


# Structural fixtures only: nested DTL admission remains the manifest owner's job.
func _encoding_bundle(version: int) -> Dictionary:
	var bundle := _scene_bundle()
	bundle.schema_version = version
	if version >= 2:
		bundle["contact_definitions"] = {"kind": "scene_contact_definitions",
			"schema_version": 1, "messages": [], "replies": []}
	if version == 3:
		bundle.entry_manifest["entries"] = [{"entry_id": "TEST.scene"}]
		bundle["audio_catalogue"] = {"kind": "scene_audio_catalogue", "schema_version": 1,
			"assets": [], "plans": [], "bindings": [{"entry_id": "TEST.scene", "plan_id": null}]}
	return bundle

func _assert_whole_bundle_fingerprint(bundle: Dictionary) -> Dictionary:
	var encoded: Dictionary = WRITER.stringify(bundle)
	var checked: Dictionary = CONTRACT.validate_bundle_structure(bundle)
	assert_true(encoded.ok, str(encoded))
	assert_true(checked.ok, str(checked))
	if encoded.ok and checked.ok:
		assert_eq(checked.value.fingerprint, str(encoded.value).sha256_text())
	return checked

func test_bundle_encoding_matches_whole_writer_across_versions_and_member_order() -> void:
	for version: int in [1, 2, 3]:
		var bundle := _encoding_bundle(version)
		var text := "中😽\"\\\b\t\n\f\r" + String.chr(0x0b)
		bundle.entry_manifest["opaque"] = {text: [null, false, 9007199254740993, text]}
		bundle.context_registry["opaque"] = {"z": 1.0, "a": -0.0, "é": 0.1}
		bundle.ids_registry["opaque"] = [0.0, 1.0, 0.5]
		bundle.caption_registry["opaque"] = {"e\u0301": "combining", "é": "composed"}
		var original := bundle.duplicate(true)
		var first := _assert_whole_bundle_fingerprint(bundle)
		assert_eq(bundle, original, "encoding cannot normalize caller data")
		if not first.ok: continue
		var reversed := {}
		var keys: Array = bundle.keys()
		keys.reverse()
		for key: String in keys: reversed[key] = bundle[key]
		var reordered := _assert_whole_bundle_fingerprint(reversed)
		if reordered.ok: assert_eq(reordered.value.fingerprint, first.value.fingerprint)
		bundle.caption_registry.opaque["é"] = "changed after first call"
		var changed := _assert_whole_bundle_fingerprint(bundle)
		if changed.ok: assert_ne(changed.value.fingerprint, first.value.fingerprint)

func test_bundle_encoding_depth_offset_preserves_canonical_bytes_and_json_limit() -> void:
	# The nested registry root is one level shallower than the whole bundle root.
	for array_depth: int in [62, 63, 64, 126, 127]:
		var nested: Variant = "end"
		for _level: int in range(array_depth): nested = [nested]
		var bundle := _scene_bundle()
		bundle.entry_manifest = {"opaque": nested}
		if array_depth <= 64:
			assert_eq(WRITER._can_use_native_encoder(bundle.entry_manifest), array_depth <= 63)
			assert_eq(WRITER._can_use_native_encoder(bundle), array_depth <= 62)
		if array_depth == 127:
			assert_eq(CONTRACT.validate_bundle_structure(bundle).code, &"scene_bundle_invalid",
				"whole-bundle depth 129 remains outside the JSON domain")
		else:
			_assert_whole_bundle_fingerprint(bundle)

func test_bundle_nested_encoding_refusal_precedes_later_table_failure() -> void:
	# Use the established deterministic corpus: Godot replaces malformed characters
	# passed to String.chr, so those would not be honest writer-refusal fixtures.
	var lossy: Variant = null
	for value: Variant in WRITER_CORPUS.values():
		if typeof(value) != TYPE_FLOAT or not is_finite(value): continue
		if WRITER.stringify(value).get("code") == &"self_check_failed":
			lossy = value
			break
	assert_not_null(lossy, "the retained writer corpus must exercise finite float refusal")
	if lossy == null: return
	var bundle := _scene_bundle()
	bundle.entry_manifest["opaque"] = lossy
	bundle.targets = null
	assert_eq(CONTRACT.validate_bundle_structure(bundle).code, &"scene_bundle_nested_invalid")
	bundle.entry_manifest.erase("opaque")
	assert_eq(CONTRACT.validate_bundle_structure(bundle).code, &"scene_table_invalid")

func test_bundle_json_domain_refuses_before_nested_and_header_faults() -> void:
	for value: Variant in [StringName("named"), INF, NAN, Vector2.ZERO, {1: "bad key"}]:
		var bundle := _scene_bundle()
		bundle.entry_manifest = {}
		bundle.caption_registry["opaque"] = value
		assert_eq(CONTRACT.validate_bundle_structure(bundle).code, &"scene_bundle_invalid",
			"JSON-domain failure precedes the empty nested registry")
		bundle["unknown_header_member"] = true
		assert_eq(CONTRACT.validate_bundle_structure(bundle).code, &"scene_bundle_invalid")
		bundle.erase("unknown_header_member")
		bundle.caption_registry.erase("opaque")
		assert_eq(CONTRACT.validate_bundle_structure(bundle).code, &"scene_bundle_nested_invalid")

func test_bundle_validation_indexes_author_rows_and_revalidates_edits() -> void:
	var bundle := _scene_bundle()
	var checked := _assert_whole_bundle_fingerprint(bundle)
	if not checked.ok: return
	var marker: Dictionary = bundle.scene_programme.entries[0].markers[0]
	assert_same(checked.value.entries["TEST.scene"], bundle.scene_programme.entries[0])
	assert_same(checked.value.targets["TEST.target"], bundle.targets[0])
	assert_same(checked.value.markers["TEST.transition"].marker, marker)
	marker.label = "TEST.changed"
	var again := _assert_whole_bundle_fingerprint(bundle)
	if again.ok:
		assert_eq(again.value.markers["TEST.transition"].marker.label, "TEST.changed")
		assert_ne(again.value.fingerprint, checked.value.fingerprint)

func test_shipped_structure_keeps_passage_compilation_in_authoring() -> void:
	var adapter := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
	var passages := preload("res://scripts/narrative/ScenePassageCatalog.gd")
	var manifest := preload("res://scripts/narrative/DialogicEntryManifest.gd")
	var prior_compiled: Dictionary = adapter._scene_compile_cache
	var prior_display: Dictionary = passages._display_by_programme
	adapter._scene_compile_cache = {}
	passages._display_by_programme = {}
	var bundle: Dictionary = str_to_var(FileAccess.get_file_as_string(manifest.SCENE_STORY_BUNDLE_PATH))
	var structured := CONTRACT.validate_bundle_structure(bundle)
	assert_true(structured.ok, str(structured))
	assert_true(adapter._scene_compile_cache.is_empty(), "Runtime structure does not compile later passages")
	assert_true(passages._display_by_programme.is_empty(), "Runtime structure does not prepare Gallery captions")
	if structured.ok:
		assert_eq(structured.value.fingerprint, WRITER.stringify(bundle).value.sha256_text())
	assert_true(manifest.validate_scene_registration(bundle).ok, "Authoring validates the shipped native passage range")
	assert_false(passages._display_by_programme.is_empty(), "Authoring still inspects passage display")
	var derived: Dictionary = passages.inspect(bundle)
	var generated: Dictionary = str_to_var(FileAccess.get_file_as_string("res://data/manifests/scene_passages.json"))
	assert_eq(generated, derived.value, "Generated passage data matches authored compilation")
	var scope := preload("res://tests/support/SceneValidationScope.gd").new()
	scope.install(true)
	manifest._startup_selection_checked = false
	adapter._scene_compile_cache = {}
	passages._display_by_programme = {}
	var timing := preload("res://scripts/narrative/SceneValidationTiming.gd")
	var previous_profile := OS.get_environment("DWM_SCENE_VALIDATION_PROFILE")
	OS.set_environment("DWM_SCENE_VALIDATION_PROFILE", "1")
	assert_true(timing.begin_scope("registration", "startup", "tables", 0))
	var selected := manifest.scene_contract_tables()
	assert_eq(timing._record.bundle_validation_calls, 0, "Build owns shipped registration validation")
	timing.end_scope(selected.ok)
	OS.set_environment("DWM_SCENE_VALIDATION_PROFILE", previous_profile)
	assert_true(selected.ok, str(selected))
	if selected.ok:
		var tables: Dictionary = selected.value.duplicate()
		tables.erase("passages")
		assert_true(WRITER._deep_same(tables, structured.value), "Direct indexes, marker bindings and fingerprint match validated tables")
		assert_true(selected.bundle.is_read_only())
		assert_true(selected.value.entries.is_read_only())
		assert_true(adapter._scene_compile_cache.is_empty(), "Shipped startup consumes generated passage data")
		var first: Dictionary = passages.inspect(selected.bundle)
		assert_eq(first.value, generated)
		var bridge: Node = autofree(preload("res://autoload/DialogicBridge.gd").new())
		var passage: Dictionary = bridge.get_scene_passage("passage.umbrella")
		assert_true(passage.ok, str(passage))
		if passage.ok:
			assert_eq(passage.value, generated.records["passage.umbrella"])
			assert_true(passage.value.captions[0].is_read_only())
			assert_true(is_same(passage.value, selected.value.passages["passage.umbrella"]))
		assert_true(first.value.records["passage.umbrella"].captions[0].is_read_only())
		assert_eq(passages.inspect(selected.bundle).value, generated, "Gallery cannot mutate shared passage data")
		assert_true(adapter._scene_compile_cache.is_empty(), "Gallery lookup does not compile later passages")
	scope.restore()
	scope.install(true)
	assert_true(manifest.configure_test_scene_registration(bundle).ok)
	assert_same(manifest.scene_registration().value, bundle)
	assert_true(bundle.is_read_only())
	assert_true(bundle.scene_programme.entries[0].is_read_only())
	assert_true(bundle.caption_registry.entries[0].lines[0].is_read_only())
	scope.restore()
	adapter._scene_compile_cache = prior_compiled
	passages._display_by_programme = prior_display
