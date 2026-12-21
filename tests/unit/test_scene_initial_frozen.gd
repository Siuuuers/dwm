extends "res://addons/gut/test.gd"
## Structural frame derivation only. Admission authentication belongs to the
## candidate/committed contract paths; these results do not prove creation.
const BASE := preload("res://tests/support/SceneDayReadingFixture.gd")
const MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")
const SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")
const PRESENTATION := preload("res://scripts/narrative/FrozenPresentationContext.gd")
const FROZEN := preload("res://scripts/narrative/FrozenRunContext.gd")
const OCCURRENCE := "TEST.initial.creation"
var reading: Dictionary

func before_all() -> void:
	assert_true(BASE.configure().ok)

func before_each() -> void:
	var presentation: Dictionary = PRESENTATION.build(BASE.A, {"entry_id": BASE.A,
		"entry_role": "scene", "occurrence_id": OCCURRENCE, "admission_receipt_id": OCCURRENCE})
	assert_true(presentation.ok)
	var frame := {"expected_stage": "scene", "playback_id": OCCURRENCE, "role": "scene",
		"transaction_id": OCCURRENCE, "presentation": presentation.value}
	var session: RefCounted = SESSION.new()
	assert_true(session.configure_scene().ok)
	assert_true(session.begin_scene(OCCURRENCE).ok)
	assert_true(session.admit_scene(BASE.A, frame).ok)
	var programme: Dictionary = session.entry_program(BASE.A, frame)
	assert_true(programme.ok)
	var publication: Dictionary = session.ledger.allocate_publication(OCCURRENCE, BASE.A, OCCURRENCE)
	assert_true(publication.ok)
	assert_true(session.ledger.publish_line(OCCURRENCE, publication.value, BASE.A,
		programme.value.lines[0].line_id, OCCURRENCE).ok)
	var captured: Dictionary = session.capture(BASE.frontier(session))
	assert_true(captured.ok)
	reading = captured.value

func test_current_scene_derives_frame_without_saved_admission() -> void:
	var scene := {"registration_sha256": MANIFEST.scene_registration_fingerprint(),
		"active_occurrence_id": OCCURRENCE, "entry_id": BASE.A,
		"notification": {}, "active_challenge": {}, "return_to": null}
	var result: Dictionary = FROZEN.derive_current_scene_frames(scene, reading)
	assert_true(result.ok, str(result))
	if result.ok: assert_eq(result.value.entry_contexts, reading.ledger.entry_contexts)
	assert_false(scene.has("command_receipts"))


func test_current_scene_refuses_foreign_position_and_frame() -> void:
	var scene := {"registration_sha256": MANIFEST.scene_registration_fingerprint(),
		"active_occurrence_id": OCCURRENCE, "entry_id": BASE.A,
		"notification": {}, "active_challenge": {}, "return_to": null}
	for key: String in ["registration_sha256", "active_occurrence_id", "entry_id"]:
		var altered := scene.duplicate(true)
		altered[key] = "TEST.foreign"
		assert_false(FROZEN.derive_current_scene_frames(altered, reading).ok)
	var altered := reading.duplicate(true)
	var frame_key: String = altered.ledger.entry_contexts.keys()[0]
	altered.ledger.entry_contexts[frame_key].presentation.fields.admission_receipt_id = "TEST.foreign"
	assert_false(FROZEN.derive_current_scene_frames(scene, altered).ok)

func test_direct_frame_derivation_refuses_invalid_reading_before_scene_lookup() -> void:
	var altered := reading.duplicate(true)
	altered.registration_sha256 = "a".repeat(63) + "F"
	assert_eq(FROZEN.derive_current_scene_frames({}, altered).code, &"reading_session_invalid")
	altered.registration_sha256 = "a".repeat(63) + "\n"
	assert_eq(FROZEN.derive_current_scene_frames({}, altered).code, &"reading_session_invalid")
	altered.registration_sha256 = "a".repeat(64)
	assert_eq(FROZEN.derive_current_scene_frames({}, altered).code, &"reading_scene_admission_invalid")

func test_presentation_values_obey_the_depth_limit_even_for_scalar_leaves() -> void:
	var tree: Variant = true
	for i in 32:
		tree = {"child": tree} if i % 2 else [tree]
	assert_true(PRESENTATION._primitive(tree))
	assert_false(PRESENTATION._primitive([tree]))
	assert_true(PRESENTATION._primitive({}, 32))
	assert_true(PRESENTATION._primitive([], 32))
	assert_false(PRESENTATION._primitive({"child": null}, 32))
	assert_false(PRESENTATION._primitive({"bad": 1.0}))
	assert_false(PRESENTATION._primitive({&"key": 1}))
