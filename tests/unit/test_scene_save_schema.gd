extends "res://addons/gut/test.gd"

const RUN := preload("res://scripts/domain/run/RunSnapshotSchema.gd")
const SAVE := preload("res://scripts/infrastructure/save/SaveDocumentSchema.gd")

# These are wire-boundary unit checks, not substitutes for real owner-backed
# Run9 admission. Full integration supplies the actual issuer, Profile and B2.
func test_current_versions_do_not_migrate_legacy_saves() -> void:
	assert_eq(RUN.SCHEMA_VERSION, 9)
	assert_eq(SAVE.DOCUMENT_VERSION, 9)
	assert_eq(RUN.SCENE_SCHEMA_VERSION, 9)
	assert_eq(SAVE.SCENE_DOCUMENT_VERSION, 9)
	var locator := {"kind": "quick", "slot_id": null}
	assert_eq(SAVE.admit_document({"schema_version": 7}, locator).code,
		&"unsupported_run_configuration_schema")
	assert_eq(SAVE.admit_document({"schema_version": 10}, locator).code,
		&"unsupported_future_schema")
	var malformed := {"schema_version": 9}
	assert_false(SAVE.admit_document(malformed, locator).ok)
	assert_eq(malformed, {"schema_version": 9}, "validation must not synthesize missing Run9 owners")

func test_scene_recovery_requires_the_exact_proof_family() -> void:
	var raw := [{"checkpoint_kind": "line", "snapshot": {"checkpoint_id": "run:1"}}]
	var composed := []
	assert_eq(SAVE._compose_proven_journal(raw, raw, composed), "")
	assert_eq(composed, raw)
	assert_true(is_same(composed[0].snapshot, raw[0].snapshot), "preserve the exact proven snapshot")
	var substituted := raw.duplicate(true)
	substituted[0].snapshot.checkpoint_id = "run:2"
	assert_ne(SAVE._compose_proven_journal(raw, substituted, []), "")
	assert_ne(SAVE._compose_proven_journal(raw, [], []), "")

func test_journal_proofs_normalize_names_and_whole_numbers_without_rewriting_inputs() -> void:
	var unchanged := {"id": "run:2"}
	var proof := {&"kind": &"line", "step": 2.0, "position": unchanged}
	proof.make_read_only()
	var entry := {"kind": "line", "step": 2, "position": unchanged.duplicate()}
	var composed := []
	assert_eq(SAVE._compose_proven_journal([entry], [proof], composed), "")
	assert_eq(composed, [entry])
	assert_eq(typeof(composed[0].keys()[0]), TYPE_STRING)
	assert_eq(typeof(composed[0].kind), TYPE_STRING)
	assert_eq(typeof(composed[0].step), TYPE_INT)
	assert_true(is_same(composed[0].position, unchanged))
	assert_eq(typeof(proof.kind), TYPE_STRING_NAME)
	assert_eq(typeof(proof.step), TYPE_FLOAT)
	entry.step = 2.5
	assert_ne(SAVE._compose_proven_journal([entry], [proof], []), "")

func test_scene_admissions_do_not_claim_effect_or_variable_application() -> void:
	var receipt := {"kind": "scene_admission"}
	assert_eq(RUN._validate_receipt_partition({"admit": receipt}, [], []), "")
	assert_ne(RUN._validate_receipt_partition({"admit": receipt}, ["admit"], []), "")
	assert_ne(RUN._validate_receipt_partition({"admit": receipt}, [], ["admit"]), "")
	var effect := {"kind": "effect_transaction"}
	assert_eq(RUN._validate_receipt_partition({"admit": receipt, "effect": effect}, ["effect"], []), "")
	assert_ne(RUN._validate_receipt_partition({"admit": receipt, "effect": effect}, [], []), "")

func test_new_scene_builder_never_fills_calendar_or_missing_owner_defaults() -> void:
	var incomplete := {"lifecycle": {"run_id": "run:scene"}}
	var before := incomplete.duplicate(true)
	var result := RUN.build_scene(incomplete, {}, "scene", null, {}, 1, 0)
	assert_false(result.ok)
	assert_eq(result.code, &"invalid_snapshot_input")
	assert_eq(incomplete, before)
	assert_false(incomplete.has("dating"))
	assert_false(incomplete.has("committed_schedule"))

func test_current_scene_gameplay_omits_retired_relationship_fields_and_requires_progress() -> void:
	var game := preload("res://autoload/GameState.gd")
	var gameplay: Dictionary = game.make_scene_new_run_gameplay()
	assert_eq(RUN._validate_scene_gameplay(gameplay), "")
	for key: String in ["affection", "friend_attitude", "friends", "inter_friend_affection"]:
		assert_false(gameplay.has(key), "new scene state omits " + key)
		var previous_shape := gameplay.duplicate(true)
		previous_shape[key] = {}
		assert_ne(RUN._validate_scene_gameplay(previous_shape), "",
			"previous-build fields are refused instead of silently migrated: " + key)
	for key: String in ["coins", "inventory", "money", "minesweeper_task_rewards_claimed",
			"minesweeper_rounds_left", "shop_purchase_counts", "stats", "story_flags",
			"scene_choices", "scene_challenge_outcomes"]:
		var incomplete := gameplay.duplicate(true)
		incomplete.erase(key)
		assert_ne(RUN._validate_scene_gameplay(incomplete), "", "required progress remains: " + key)

func test_scene_progress_distinguishes_no_closure_from_never_started_and_keeps_occurrences() -> void:
	var gameplay: Dictionary = preload("res://autoload/GameState.gd").make_scene_new_run_gameplay()
	assert_eq(gameplay.scene_choices, {})
	assert_eq(gameplay.scene_challenge_outcomes, {}, "no completed Challenge is not never_started")
	gameplay.scene_choices = {"Day2.threshold": "stay", "Day2.food": "pass", "Day1.photo": "yes"}
	var first := "a".repeat(64)
	var second := "b".repeat(64)
	gameplay.scene_challenge_outcomes = {
		first: {"challenge_id": "Day1.challenge", "outcome": "never_started", "physical_slot": ""},
		second: {"challenge_id": "Day1.challenge", "outcome": "perfect", "physical_slot": "scene.challenge." + second}}
	var before := gameplay.duplicate(true)
	assert_eq(RUN._validate_scene_gameplay(gameplay), "", "separate occurrences retain separate outcomes")
	assert_eq(gameplay, before, "shape validation does not collapse or synthesize progress")

func test_scene_progress_refuses_malformed_required_facts() -> void:
	var initial: Dictionary = preload("res://autoload/GameState.gd").make_scene_new_run_gameplay()
	for invalid: Variant in [null, [], {"": "pass"}, {"Day1.photo": ""}, {"Day1.photo": false}]:
		var gameplay := initial.duplicate(true)
		gameplay.scene_choices = invalid
		assert_ne(RUN._validate_scene_gameplay(gameplay), "", "invalid choice fact: " + str(invalid))
	var occurrence := "a".repeat(64)
	for invalid: Variant in [null, [], {"bad-occurrence": {"challenge_id": "Day1.challenge", "outcome": "won"}},
			{occurrence: {"challenge_id": "", "outcome": "won"}},
			{occurrence: {"challenge_id": "Day1.challenge", "outcome": "missing"}},
			{occurrence: {"challenge_id": "Day1.challenge"}},
			{occurrence: {"challenge_id": "Day1.challenge", "outcome": "won", "receipt": "extra"}}]:
		var gameplay := initial.duplicate(true)
		gameplay.scene_challenge_outcomes = invalid
		assert_ne(RUN._validate_scene_gameplay(gameplay), "", "invalid outcome fact: " + str(invalid))

func test_scene_progress_rejects_signed_and_noncanonical_digests() -> void:
	var valid := "a".repeat(64)
	var outcome := {"challenge_id": "Day1.challenge", "outcome": "won", "physical_slot": ""}
	for prefix: String in ["+", "-", "F", "g", " "]:
		var invalid := prefix + "0".repeat(63)
		outcome.physical_slot = ""
		assert_eq(RUN._validate_scene_progress({}, {invalid: outcome}), "invalid scene challenge outcome")
		outcome.physical_slot = "scene.challenge." + invalid
		assert_eq(RUN._validate_scene_progress({}, {valid: outcome}), "invalid scene challenge physical slot")

func test_saved_notification_must_belong_to_current_entry() -> void:
	var payload := {"notification_id": "notice", "content_id": "content", "parameters": {"count": 1}}
	var marker := {"kind": "notification.set", "payload": payload}
	var entries := {"A": {"markers": [{"kind": "notification.clear"}, marker]}, "B": {"markers": []}}
	var tables := {"entries": entries, "markers": {"event": {"entry_id": "A", "marker": marker}}}
	var frame := {"active_occurrence_id": "event", "entry_id": "A", "notification": payload.duplicate(true),
		"active_challenge": {}}
	assert_true(RUN._validate_current_scene_frame(frame, tables).ok)
	frame.entry_id = "B"
	assert_eq(RUN._validate_current_scene_frame(frame, tables).code, &"scene_notification_invalid")
	frame.entry_id = "A"
	frame.notification.parameters.count = 1.0
	assert_eq(RUN._validate_current_scene_frame(frame, tables).code, &"scene_notification_invalid")
	frame.notification = {}
	frame.active_challenge = {"challenge_id": "A.challenge", "playable_command_id": "command"}
	assert_true(RUN._validate_current_scene_frame(frame, tables).ok)
	frame.active_challenge.playable_command_id = " "
	assert_eq(RUN._validate_current_scene_frame(frame, tables).code, &"scene_challenge_state_invalid")

func test_retired_story_facts_survive_without_claiming_a_physical_attempt() -> void:
	var occurrence := "a".repeat(64)
	var outcomes := {occurrence: {"challenge_id": "retired.challenge", "outcome": "unfinished", "physical_slot": ""}}
	assert_eq(RUN._validate_scene_progress({"retired.thought": "retired.option"}, outcomes), "")
	outcomes[occurrence].physical_slot = "scene.challenge." + "b".repeat(64)
	assert_eq(RUN._validate_scene_progress({}, outcomes), "", "story occurrence can own a different retained physical attempt")
	outcomes[occurrence].outcome = "never_started"
	assert_ne(RUN._validate_scene_progress({}, outcomes), "", "never started cannot consume an attempt")
	outcomes[occurrence].outcome = "won"
	for malformed: Variant in [null, 1, "scene.challenge.invalid", "dating." + "b".repeat(64)]:
		outcomes[occurrence].physical_slot = malformed
		assert_ne(RUN._validate_scene_progress({}, outcomes), "")

func test_scene_content_normalization_does_not_fill_missing_owners() -> void:
	for source: Dictionary in [{"schema_version": 9},
			{"schema_version": 9, "scene": {}, "gameplay": {}, "narrative_checkpoint": {}}]:
		var before := source.duplicate(true)
		assert_false(RUN.normalize_scene_content(source).ok)
		assert_eq(source, before)

func test_optional_named_presentation_preserves_old_entry_audio_and_restores_named_selection() -> void:
	var scope := preload("res://tests/support/SceneValidationScope.gd").new()
	scope.install(true)
	var fixture := preload("res://tests/support/SceneAudioRegistrationFixture.gd").new()
	var installed: Dictionary = fixture._install_registration()
	assert_true(installed.ok, str(installed))
	if not installed.ok:
		scope.restore()
		return
	var manifest := preload("res://scripts/narrative/DialogicEntryManifest.gd")
	var art := preload("res://scripts/data/ArtManifest.gd")
	var bundle: Dictionary = manifest.scene_contract_tables().bundle
	var scene := {"registration_sha256": manifest.scene_registration_fingerprint(),
		"active_occurrence_id": "receipt.presentation", "entry_id": "scene.test.a",
		"notification": {}, "active_challenge": {}, "return_to": null}
	var original := scene.duplicate(true)
	assert_true(RUN.validate_current_scene(scene, bundle).ok)
	var old_audio := RUN.derive_scene_audio_context({"scene": scene}, bundle)
	assert_true(old_audio.ok)
	assert_null(old_audio.value.selection, "absent presentation keeps the entry's silence")
	assert_eq(scene, original, "old Save9 state is not assigned an invented checkpoint")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://tests/fixtures/presentation/named_checkpoints.json"))
	catalog.presentation_checkpoints["template.checkpoint"].audio_plan_id = "TEST.audio.01"
	var file := FileAccess.open("user://named-presentation-schema.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(catalog))
	file.close()
	assert_true(art.reload_placements("user://named-presentation-schema.json"))
	scene["presentation"] = {"checkpoint_id": "template.checkpoint", "overlays": ["template.right", "template.left"]}
	var before := scene.duplicate(true)
	var admitted := RUN.validate_current_scene(scene, bundle)
	assert_true(admitted.ok, str(admitted))
	var audio := RUN.derive_scene_audio_context({"scene": scene}, bundle)
	assert_true(audio.ok, str(audio))
	if audio.ok: assert_eq(audio.value.selection.plan_id, "TEST.audio.01")
	assert_eq(scene, before, "resolution preserves saved order and exact state")
	scene.presentation.checkpoint_id = "template.empty"
	audio = RUN.derive_scene_audio_context({"scene": scene}, bundle)
	assert_true(audio.ok)
	if audio.ok: assert_null(audio.value.selection, "empty plan explicitly stops earlier music")
	scene.presentation.overlays.append("missing.label")
	assert_false(RUN.validate_current_scene(scene, bundle).ok)
	assert_false(RUN.derive_scene_audio_context({"scene": scene}, bundle).ok)
	scene.presentation = {"checkpoint_id": "missing.checkpoint", "overlays": []}
	assert_false(RUN.validate_current_scene(scene, bundle).ok)
	art.reload_placements()
	scope.restore()

func test_inline_presentation_schema_restores_exact_saved_art_without_checkpoint_arrival() -> void:
	var art := preload("res://scripts/data/ArtManifest.gd")
	assert_true(art.reload_placements("res://tests/fixtures/presentation/named_checkpoints.json"))
	var applied: Dictionary = art.apply_presentation_commands([
		{"kind": "background", "id": "template.art"},
		{"kind": "show", "id": "template.right", "slot": "portrait"},
		{"kind": "checkpoint", "id": "template.checkpoint"},
		{"kind": "show", "id": "template.left", "slot": "letter"}], {})
	assert_true(applied.ok, str(applied))
	if applied.ok:
		var saved: Dictionary = applied.value.state
		var before := saved.duplicate(true)
		var restored: Dictionary = RUN._resolve_scene_presentation({"presentation": saved})
		assert_true(restored.ok, str(restored))
		if restored.ok:
			assert_eq(restored.value, before)
			assert_eq(restored.value.background, "template.art", "checkpoint default must not replace inline background")
			assert_eq(restored.value.overlays[0].slot, "portrait")
			assert_eq(restored.value.overlays[1].slot, "letter")
			assert_eq(restored.value.audio_plan_id, "", "restore does not adopt the checkpoint's music default")
		assert_eq(saved, before)
	art.reload_placements()

func test_journal_comparison_keeps_proof_identity_and_rejects_lossy_numbers() -> void:
	var proof := {"step": 9007199254740993, "items": [{"line": "one", "index": 2}]}
	var entry := proof.duplicate(true)
	var composed := []
	assert_eq(SAVE._compose_proven_journal([entry], [proof], composed), "")
	assert_true(is_same(composed[0], proof))
	assert_false(is_same(composed[0].items, entry.items))
	entry.items[0] = {&"line": &"one", "index": 2.0}
	composed.clear()
	assert_eq(SAVE._compose_proven_journal([entry], [proof], composed), "")
	assert_true(is_same(composed[0], proof))
	assert_eq(typeof(entry.items[0].index), TYPE_FLOAT)
	entry.step = float(proof.step)
	assert_ne(SAVE._compose_proven_journal([entry], [proof], []), "")
	entry.step = proof.step
	entry.items[0].index = true
	assert_ne(SAVE._compose_proven_journal([entry], [proof], []), "")
	entry.items[0].index = 2
	entry.items[0].line = "changed"
	assert_ne(SAVE._compose_proven_journal([entry], [proof], []), "")
	assert_eq(proof.items[0].line, "one")
