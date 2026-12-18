extends "res://addons/gut/test.gd"
const ART := preload("res://scripts/data/ArtManifest.gd")
const FIXTURE := "res://tests/fixtures/presentation/named_checkpoints.json"

func before_each() -> void:
	assert_true(ART.reload_placements(FIXTURE))

func after_each() -> void:
	ART.reload_placements()

func test_art_can_start_without_checkpoint_or_autosave() -> void:
	var result := ART.apply_presentation_commands([
		{"kind": "background", "id": "template.background"},
		{"kind": "show", "id": "template.left", "slot": "portrait"}], {})
	assert_true(result.ok, str(result))
	if not result.ok: return
	assert_false(result.value.autosave)
	assert_eq(result.value.state.checkpoint_id, "")
	assert_eq(result.value.state.background, "template.background")
	assert_eq(result.value.state.overlays[0].slot, "portrait")
	assert_eq(result.value.state.overlays[0].label, "template.left")

func test_slot_replacement_and_removal_preserve_unrelated_art_order() -> void:
	var first := ART.apply_presentation_commands([
		{"kind": "show", "id": "template.left", "slot": "portrait"},
		{"kind": "show", "id": "template.right", "slot": "foreground"}], {})
	assert_true(first.ok, str(first))
	if not first.ok: return
	var before: Dictionary = first.value.state.duplicate(true)
	var replaced := ART.apply_presentation_commands([
		{"kind": "show", "id": "template.right", "slot": "portrait"}], first.value.state)
	assert_true(replaced.ok, str(replaced))
	if not replaced.ok: return
	assert_eq(first.value.state, before, "staging does not mutate the live source")
	assert_eq(replaced.value.state.overlays.size(), 2)
	assert_eq(replaced.value.state.overlays[0].slot, "portrait")
	assert_eq(replaced.value.state.overlays[0].label, "template.right")
	assert_same(replaced.value.state.overlays[1], first.value.state.overlays[1])
	assert_eq(replaced.value.state.overlays[1], before.overlays[1])
	var removed := ART.apply_presentation_commands([{"kind": "hide", "slot": "portrait"}], replaced.value.state)
	assert_true(removed.ok, str(removed))
	if not removed.ok: return
	assert_false(removed.value.autosave)
	assert_eq(removed.value.state.overlays, [before.overlays[1]])
	assert_eq(ART.apply_presentation_commands([{"kind": "hide", "slot": "portrait"}], removed.value.state), removed)

func test_checkpoint_keeps_resolved_art_and_audio_instead_of_installing_defaults() -> void:
	var prepared := ART.apply_presentation_commands([
		{"kind": "background", "id": "template.art"},
		{"kind": "show", "id": "template.left", "slot": "portrait"}], {})
	assert_true(prepared.ok, str(prepared))
	if not prepared.ok: return
	var prior: Dictionary = prepared.value.state.duplicate(true)
	prior.audio_plan_id = "already.selected.music"
	var arrival := ART.apply_presentation_commands([{"kind": "checkpoint", "id": "template.checkpoint"}], prior)
	assert_true(arrival.ok, str(arrival))
	if not arrival.ok: return
	assert_true(arrival.value.autosave)
	var expected: Dictionary = prior.duplicate(true)
	expected.checkpoint_id = "template.checkpoint"
	assert_eq(arrival.value.state, expected)
	assert_eq(prior.checkpoint_id, "", "checkpoint preparation is detached")

func test_saved_resolved_state_restores_without_replaying_checkpoint() -> void:
	var prepared := ART.apply_presentation_commands([
		{"kind": "background", "id": "template.art"},
		{"kind": "checkpoint", "id": "template.checkpoint"},
		{"kind": "show", "id": "template.right", "slot": "portrait"}], {})
	assert_true(prepared.ok, str(prepared))
	if not prepared.ok: return
	var restored := ART.resolve_saved_presentation_view(prepared.value.state)
	assert_true(restored.ok, str(restored))
	if not restored.ok: return
	assert_true(is_same(restored.value, prepared.value.state), "Resolved inline art can be read directly")
	assert_eq(restored.value.background, "template.art", "checkpoint defaults do not replace saved art")
	assert_false(restored.has("autosave"))

func test_legacy_fixture_state_still_resolves_without_reauthoring() -> void:
	var restored := ART.resolve_saved_presentation_view({"checkpoint_id": "template.checkpoint", "overlays": ["template.left"]})
	assert_true(restored.ok, str(restored))
	if not restored.ok: return
	assert_eq(restored.value.background, "template.background")
	assert_eq(restored.value.overlays[0].label, "template.left")

func test_new_checkpoint_id_needs_no_duplicate_catalogue_entry() -> void:
	var result := ART.apply_presentation_commands([
		{"kind": "background", "id": "template.background"},
		{"kind": "checkpoint", "id": "new.story.arrival"}], {})
	assert_true(result.ok, str(result))
	if not result.ok: return
	assert_true(result.value.autosave)
	assert_eq(result.value.state.checkpoint_id, "new.story.arrival")
	var restored := ART.resolve_saved_presentation_view(result.value.state)
	assert_true(restored.ok, str(restored))
	if restored.ok: assert_eq(restored.value, result.value.state)

func test_scene_preset_changes_only_base_art_without_checkpoint_or_audio_reset() -> void:
	var prior := ART.apply_presentation_commands([
		{"kind": "show", "id": "template.left", "slot": "portrait"},
		{"kind": "checkpoint", "id": "authored.arrival"}], {})
	assert_true(prior.ok)
	if not prior.ok: return
	prior.value.state.audio_plan_id = "selected.music"
	var scene_id: String = ART._catalog().presentation_checkpoints["template.checkpoint"].scene_entry_id
	var selected := ART.apply_presentation_commands([{"kind": "scene", "id": scene_id}], prior.value.state)
	assert_true(selected.ok)
	if not selected.ok: return
	assert_false(selected.value.autosave)
	assert_eq(selected.value.state.background, "template.background")
	assert_eq(selected.value.state.overlays, prior.value.state.overlays)
	assert_eq(selected.value.state.checkpoint_id, "authored.arrival")
	assert_eq(selected.value.state.audio_plan_id, "selected.music")

func test_catalogue_rectangles_keep_the_saved_numeric_representation() -> void:
	var selected := ART.apply_presentation_commands([{"kind": "show", "id": "template.left", "slot": "portrait"}], {})
	assert_true(selected.ok)
	if not selected.ok: return
	var rectangle: Array = selected.value.state.overlays[0].rect
	assert_eq(typeof(rectangle[0]), TYPE_INT)
	assert_eq(typeof(rectangle[1]), TYPE_INT)
	assert_eq(typeof(rectangle[2]), TYPE_FLOAT)
	assert_eq(typeof(rectangle[3]), TYPE_INT)
	var normalized: Dictionary = preload("res://scripts/domain/run/RunSnapshotSchema.gd")._normalize_integral_floats(selected.value.state)
	var writer := preload("res://scripts/validation/CanonicalJsonWriter.gd")
	assert_eq(writer.stringify(selected.value.state), writer.stringify(normalized),
		"checkpoint admission must compare the same retained and persisted composition")

func test_missing_saved_presentation_resolves_only_declared_entry_base() -> void:
	var state := ART.entry_base_presentation([
		{"kind": "scene", "id": "template.scene"},
		{"kind": "background", "id": "template.art"},
		{"kind": "show", "id": "template.left", "slot": "portrait"},
		{"kind": "checkpoint", "id": "not.reached.by.load"}])
	assert_eq(state.background, "template.background")
	assert_eq(state.scene_entry_id, "template.scene")
	assert_eq(state.portraits, [])
	assert_false(state.split_panels)
	assert_eq(state.overlays, [])
	assert_eq(state.checkpoint_id, "")
	assert_eq(state.audio_plan_id, "")
	assert_eq(ART.entry_base_presentation([{"kind": "checkpoint", "id": "ignored"}]), {})

func test_preserved_early_late_and_ending_entry_defaults_resolve_exact_base_fields() -> void:
	assert_true(ART.reload_placements())
	var cases := [
		["draft.reading.early", "picture2", ["picture1"], "", true],
		["draft.reading.late", "picture3", ["picture1"], "", true],
		["draft.ending", "picture5", ["picture4"], "", true]]
	for row: Array in cases:
		var preset_id: String = row[0]
		var state := ART.entry_base_presentation([{"kind": "scene", "id": preset_id}])
		assert_eq(state.background, row[1], preset_id)
		assert_eq(state.portraits, row[2], preset_id)
		assert_eq(state.cg, row[3], preset_id)
		assert_eq(state.split_panels, row[4], preset_id)
		assert_eq(state.scene_entry_id, preset_id)
		assert_eq(state.overlays, [])
		assert_eq(state.checkpoint_id, "")
		assert_eq(state.audio_plan_id, "")

func test_scene_initialization_and_transitions_preserve_unrelated_state() -> void:
	var commands := [{"kind": "scene", "id": "template.scene"}]
	var fresh := ART.apply_presentation_commands(commands, {}, "another.entry")
	assert_eq(fresh.value.state, ART.make_scene_presentation("template.scene"))
	assert_false(fresh.value.autosave)
	var prior: Dictionary = ART.apply_presentation_commands([
		{"kind": "background", "id": "template.art"},
		{"kind": "checkpoint", "id": "template.checkpoint"},
		{"kind": "show", "id": "template.left", "slot": "portrait"}], {}).value.state
	prior.audio_plan_id = "playing"
	var before := prior.duplicate(true)
	prior.make_read_only()
	var changed := ART.apply_presentation_commands(commands, prior)
	assert_false(changed.value.autosave)
	assert_eq(changed.value.state, before.merged({"background": "template.background",
		"scene_entry_id": "template.scene"}, true))
	assert_same(ART.apply_presentation_commands([{"kind": "hide", "slot": "absent"}], prior).value.state, prior)
	commands.append({"kind": "show", "slot": "portrait", "id": "unknown"})
	assert_false(ART.apply_presentation_commands(commands, prior).ok)
	assert_eq(prior, before)

func test_scene_validation_checks_layers_then_first_two_string_portraits() -> void:
	var scene: Dictionary = ART._placements.scenes["template.scene"]
	scene.background = "missing.background"
	scene.cg = "missing.cg"
	scene.portraits = [false, "", 7, "missing.second", "ignored.third"]
	var commands := [{"kind": "scene", "id": "template.scene"}]
	assert_eq(ART.validate_presentation_commands(commands).reference, "missing.background")
	scene.background = ""
	assert_eq(ART.validate_presentation_commands(commands).reference, "missing.cg")
	scene.cg = ""
	assert_eq(ART.validate_presentation_commands(commands).reference, "missing.second")
	scene.portraits[3] = "template.art"
	assert_true(ART.validate_presentation_commands(commands).ok)
	assert_eq(ART.get_scene_art("template.scene").portraits, ["", "template.art"])
