extends "res://addons/gut/test.gd"

const MANIFEST := preload("res://scripts/data/AudioManifest.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")

func _catalogue() -> Dictionary:
	return {"kind": "scene_audio_catalogue", "schema_version": 1,
		"assets": [{"asset_id": "TEST.audio.asset.01", "path": "res://tests/fixtures/audio/not_installed.tres", "sha256": "a".repeat(64), "duration_ms": 4000}],
		"plans": [{"plan_id": "TEST.audio.01", "revision": 1, "variant_id": "base", "ambience_asset_id": "TEST.audio.asset.01", "entrance_ms": 0, "load_anchor_id": "load.01", "load_anchor_ms": 1000, "authorial": true, "essential": false, "missing_media": "silence", "music": null, "cues": []}],
		"bindings": [{"entry_id": "scene.test.a", "plan_id": null}, {"entry_id": "scene.test.b", "plan_id": "TEST.audio.01"}]}

func _registration() -> Dictionary:
	# Only audio's delegated inputs; full registration authority stays with A.
	return {"kind": "scene_reading_registration", "schema_version": 3,
		"entry_manifest": {"entries": [{"entry_id": "scene.test.a"}, {"entry_id": "scene.test.b"}]},
		"audio_catalogue": _catalogue()}

func _valid(catalogue: Variant) -> bool:
	return MANIFEST.scene_catalogue_view(catalogue, ["scene.test.a", "scene.test.b"]).ok

func test_native_music_preserves_unbounded_duration_and_authored_entrance() -> void:
	var registration := _registration()
	var catalogue: Dictionary = registration.audio_catalogue
	catalogue.schema_version = 3
	catalogue.assets[0].path = "res://audio/bgm/quiet_room.nsf"
	catalogue.assets[0].duration_ms = 0
	catalogue.plans[0].music = catalogue.assets[0].asset_id
	catalogue.plans[0].ambience_asset_id = null
	catalogue.plans[0].entrance_ms = 1250
	catalogue.plans[0].load_anchor_ms = 1250
	assert_true(_valid(catalogue))
	var context := MANIFEST.make_scene_context(registration, "scene.test.b", "admission.test")
	assert_true(context.ok, str(context))
	if not context.ok: return
	var resolved := MANIFEST.resolve_scene_context(context.value, registration)
	assert_true(resolved.ok, str(resolved))
	if not resolved.ok: return
	assert_eq(resolved.value.entrance_seconds, 1.25)
	assert_eq(resolved.value.load_seconds, 1.25)
	catalogue.plans[0].ambience_asset_id = catalogue.assets[0].asset_id
	catalogue.plans[0].music = null
	assert_false(_valid(catalogue), "unbounded native music is not an ambience bed")
	catalogue.plans[0].music = catalogue.assets[0].asset_id
	catalogue.plans[0].ambience_asset_id = null
	catalogue.assets[0].duration_ms = 4000
	assert_false(_valid(catalogue), "raw NSF has no finite duration to invent")
	catalogue.assets[0].duration_ms = 0
	catalogue.schema_version = 2
	catalogue.plans[0].load_anchor_ms = 1000
	assert_true(_valid(catalogue))
	context = MANIFEST.make_scene_context(registration, "scene.test.b", "admission.test")
	assert_true(context.ok, str(context))
	if not context.ok: return
	resolved = MANIFEST.resolve_scene_context(context.value, registration)
	assert_true(resolved.ok, str(resolved))
	if not resolved.ok: return
	assert_eq(resolved.value.entrance_seconds, 1.25)
	assert_eq(resolved.value.load_seconds, 1.0, "named music restores its own load anchor")

func test_finite_native_sfx_requires_duration_and_cannot_be_looping_music() -> void:
	var catalogue := _catalogue()
	catalogue.schema_version = 3
	catalogue.assets.append({"asset_id": "confirm", "path": "res://audio/sfx/confirm.nsfe",
		"sha256": "b".repeat(64), "duration_ms": 175})
	assert_true(_valid(catalogue))
	catalogue.assets[1].duration_ms = 0
	assert_false(_valid(catalogue), "NSFe cues need a finite endpoint")
	catalogue.assets[1].duration_ms = 175
	catalogue.assets[0].path = "res://audio/sfx/confirm.nsfe"
	catalogue.plans[0].music = catalogue.assets[0].asset_id
	catalogue.plans[0].ambience_asset_id = null
	assert_false(_valid(catalogue), "finite native cues cannot be looping music plans")

func test_catalogue_view_preserves_authored_definitions() -> void:
	var catalogue: Dictionary = _catalogue()
	var checked: Dictionary = MANIFEST.scene_catalogue_view(catalogue, ["scene.test.b", "scene.test.a"])
	assert_true(checked.ok, "Missing media does not invalidate definitions")
	assert_same(checked.value, catalogue)
	assert_eq(catalogue, _catalogue())

func test_exact_keys_at_all_catalogue_levels() -> void:
	for level: String in ["root", "assets", "plans", "bindings"]:
		var catalogue: Dictionary = _catalogue()
		var target: Dictionary = catalogue if level == "root" else catalogue[level][0]
		target["extra"] = true
		assert_false(_valid(catalogue), level)
		target.erase("extra")
		target.erase(target.keys()[0])
		assert_false(_valid(catalogue), level + " missing key")

func test_malformed_containers_refuse_without_indexing() -> void:
	for bad: Variant in [null, [], 1, {}, {"kind": "scene_audio_catalogue"}]:
		assert_false(_valid(bad))
	for field: String in ["assets", "plans", "bindings"]:
		for bad: Variant in [null, {}, [null], [7]]:
			var catalogue: Dictionary = _catalogue()
			catalogue[field] = bad
			assert_false(_valid(catalogue))

func test_asset_digest_and_path_restrictions() -> void:
	for bad: Variant in ["A".repeat(64), "a".repeat(63), "z".repeat(64), 42]:
		var catalogue: Dictionary = _catalogue()
		catalogue.assets[0].sha256 = bad
		assert_false(_valid(catalogue))
	for path: String in ["res://audio/test.tres", "res://tests/fixtures/audio/../bad.tres", "res://tests/fixtures/audio//bad.tres", "res://tests/fixtures/audio/./bad.tres", "res://tests/fixtures/audio/", "res://tests/fixtures/audio/x\\bad.tres"]:
		var catalogue: Dictionary = _catalogue()
		catalogue.assets[0].path = path
		assert_false(_valid(catalogue), path)

func test_numeric_types_and_position_bounds() -> void:
	for field: String in ["revision", "entrance_ms", "load_anchor_ms"]:
		for bad: Variant in [1.0, true, "1", -1]:
			var catalogue: Dictionary = _catalogue()
			catalogue.plans[0][field] = bad
			assert_false(_valid(catalogue))
	for field: String in ["entrance_ms", "load_anchor_ms"]:
		var catalogue: Dictionary = _catalogue()
		catalogue.plans[0][field] = 4000
		assert_false(_valid(catalogue))
		catalogue.plans[0][field] = 3999
		assert_true(_valid(catalogue))
	for bad: Variant in [0, -1, 4000.0, true]:
		var catalogue: Dictionary = _catalogue()
		catalogue.assets[0].duration_ms = bad
		assert_false(_valid(catalogue))

func test_bounded_authorial_subset() -> void:
	var bad_fields: Dictionary = {"variant_id": "random", "revision": 0, "authorial": false, "essential": true, "missing_media": "inherit", "music": {}, "cues": ["cue"], "load_anchor_id": ""}
	for field: String in bad_fields:
		var catalogue: Dictionary = _catalogue()
		catalogue.plans[0][field] = bad_fields[field]
		assert_false(_valid(catalogue), field)

func test_duplicate_unsorted_and_unresolved_definitions() -> void:
	for field: String in ["assets", "plans", "bindings"]:
		var catalogue: Dictionary = _catalogue()
		catalogue[field].append(catalogue[field][0].duplicate(true))
		assert_false(_valid(catalogue))
	var catalogue: Dictionary = _catalogue()
	catalogue.bindings.reverse()
	assert_false(_valid(catalogue))
	catalogue = _catalogue()
	catalogue.plans[0].ambience_asset_id = "missing"
	assert_false(_valid(catalogue))
	catalogue = _catalogue()
	catalogue.bindings[1].plan_id = "missing"
	assert_false(_valid(catalogue))

func test_binding_coverage_and_duplicate_entry_ids() -> void:
	var catalogue: Dictionary = _catalogue()
	catalogue.bindings.pop_back()
	assert_false(_valid(catalogue))
	catalogue = _catalogue()
	catalogue.bindings[1].entry_id = "unknown"
	assert_false(_valid(catalogue))
	assert_false(MANIFEST.scene_catalogue_view(_catalogue(), ["scene.test.a", "scene.test.a"]).ok)

func test_context_contains_only_selection_and_full_registration_digest() -> void:
	var registration: Dictionary = _registration()
	var made: Dictionary = MANIFEST.make_scene_context(registration, "scene.test.b", "receipt.1")
	assert_true(made.ok)
	assert_eq(made.value, {"kind": "scene_audio", "schema_version": 1,
		"registration_sha256": str(WRITER.stringify(registration).value).sha256_text(), "admission_receipt_id": "receipt.1",
		"selection": {"plan_id": "TEST.audio.01", "plan_revision": 1, "variant_id": "base", "anchor_id": "load.01"}})
	assert_false(MANIFEST.make_scene_context(registration, "unknown", "receipt.1").ok)
	assert_false(MANIFEST.make_scene_context(registration, "scene.test.b", "").ok)

func test_resolve_shares_the_sealed_snapshot_and_isolates_a_mutable_asset() -> void:
	var registration: Dictionary = _registration()
	var context: Dictionary = MANIFEST.make_scene_context(registration, "scene.test.b", "receipt.1").value
	var resolved: Dictionary = MANIFEST.resolve_scene_context(context, registration)
	assert_true(resolved.ok)
	assert_eq(resolved.value.entrance_seconds, 0.0)
	assert_eq(resolved.value.load_seconds, 1.0)
	assert_same(resolved.value.snapshot, context)
	assert_true(context.selection.is_read_only())
	registration.audio_catalogue.assets[0].path = "changed"
	assert_eq(resolved.value.record.path, _registration().audio_catalogue.assets[0].path)
	assert_eq(resolved.value.record.entrance_seconds, resolved.value.entrance_seconds)
	assert_eq(context.selection.anchor_id, "load.01")
	assert_true(resolved.value.record.is_read_only())

func test_explicit_silence_has_no_record_or_positions() -> void:
	var registration: Dictionary = _registration()
	var context: Dictionary = MANIFEST.make_scene_context(registration, "scene.test.a", "receipt.1").value
	assert_null(context.selection)
	var resolved: Dictionary = MANIFEST.resolve_scene_context(context, registration)
	assert_true(resolved.ok)
	assert_null(resolved.value.record)
	assert_eq(resolved.value.entrance_seconds, 0.0)
	assert_eq(resolved.value.load_seconds, 0.0)

func test_context_and_selection_tampering_refused_without_mutation() -> void:
	var registration: Dictionary = _registration()
	var context: Dictionary = MANIFEST.make_scene_context(registration, "scene.test.b", "receipt.1").value
	for field: String in ["plan_id", "plan_revision", "variant_id", "anchor_id"]:
		var changed: Dictionary = context.duplicate(true)
		changed.selection[field] = 7 if field == "plan_revision" else "unknown"
		assert_false(MANIFEST.resolve_scene_context(changed, registration).ok)
	for selection: Variant in [{}, [], "bad", {"plan_id": "TEST.audio.01", "plan_revision": 1.0, "variant_id": "base", "anchor_id": "load.01"}]:
		var changed: Dictionary = context.duplicate(true)
		changed.selection = selection
		assert_false(MANIFEST.resolve_scene_context(changed, registration).ok)
	var changed: Dictionary = context.duplicate(true)
	changed.playhead = 1.0
	assert_false(MANIFEST.resolve_scene_context(changed, registration).ok)
	changed = context.duplicate(true)
	for invalid: Variant in [StringName(context.registration_sha256), "B".repeat(64), null]:
		changed.registration_sha256 = invalid
		assert_eq(MANIFEST.resolve_scene_context(changed, registration).get("code"), &"invalid_scene_audio_context")
	changed.registration_sha256 = "b".repeat(64)
	assert_eq(MANIFEST.resolve_scene_context(changed, registration).get("code"), &"scene_audio_registration_mismatch")
	registration["other_registration_definition"] = "changed"
	assert_false(MANIFEST.resolve_scene_context(context, registration).ok)
	assert_eq(context, MANIFEST.make_scene_context(_registration(), "scene.test.b", "receipt.1").value)

func test_old_registration_is_not_reinterpreted_as_scene_audio() -> void:
	for version: int in [1, 2]:
		var registration: Dictionary = _registration()
		registration.schema_version = version
		assert_false(MANIFEST.make_scene_context(registration, "scene.test.b", "receipt.1").ok)


func test_music_bed_requires_version_two_and_one_unambiguous_channel() -> void:
	var catalogue: Dictionary = _catalogue()
	catalogue.plans[0].music = "TEST.audio.asset.01"
	catalogue.plans[0].ambience_asset_id = null
	assert_false(_valid(catalogue), "version 1 keeps its ambience-only contract")
	catalogue.schema_version = 2
	assert_true(_valid(catalogue))
	catalogue.plans[0].ambience_asset_id = "TEST.audio.asset.01"
	assert_false(_valid(catalogue), "two competing beds are not silently combined")
	catalogue.plans[0].ambience_asset_id = null
	for invalid: Variant in [null, {}, "missing", 3]:
		catalogue.plans[0].music = invalid
		assert_false(_valid(catalogue), str(invalid))
	catalogue.plans[0].music = "TEST.audio.asset.01"
	catalogue.schema_version = 3
	catalogue.assets[0].duration_ms = 0
	for path: String in ["res://audio/bgm/../menu_theme.nsf", "res://audio/bgm//menu_theme.nsf", "res://audio/bgm/menu_theme.ogg", "res://audio/bgm/menu_theme.gd", "res://audio/bgm/x\\menu_theme.nsf", "res://audio/other/menu_theme.nsf"]:
		catalogue.assets[0].path = path
		assert_false(_valid(catalogue), path)


func test_music_resolves_to_music_channel_without_new_saved_snapshot_fields() -> void:
	var registration: Dictionary = _registration()
	registration.audio_catalogue.schema_version = 2
	registration.audio_catalogue.plans[0].ambience_asset_id = null
	registration.audio_catalogue.plans[0].music = "TEST.audio.asset.01"
	var made: Dictionary = MANIFEST.make_scene_context(registration, "scene.test.b", "receipt.music")
	assert_true(made.ok)
	var resolved: Dictionary = MANIFEST.resolve_scene_context(made.value, registration)
	assert_true(resolved.ok)
	assert_eq(resolved.value.channel, &"music")
	assert_eq(resolved.value.record.asset_id, "TEST.audio.asset.01")
	assert_eq(resolved.value.load_seconds, 1.0)
	assert_eq(made.value.keys().size(), 5, "persistent snapshot shape is unchanged")
	assert_eq(made.value.schema_version, 1)
	assert_false(made.value.has("channel"))
	registration.audio_catalogue.plans[0].music = "changed"
	assert_false(MANIFEST.resolve_scene_context(made.value, registration).ok)


func test_selected_registration_matches_independent_audio_validation_and_detaches_playback() -> void:
	var scope := preload("res://tests/support/SceneValidationScope.gd").new()
	scope.install(true)
	var fixture := preload("res://tests/support/SceneAudioRegistrationFixture.gd").new()
	var installed: Dictionary = fixture._install_registration()
	assert_true(installed.ok, str(installed))
	if not installed.ok:
		scope.restore()
		return
	var owner := preload("res://scripts/narrative/DialogicEntryManifest.gd")
	var selected: Dictionary = owner.scene_contract_tables().bundle
	var detached: Dictionary = selected.duplicate(true)
	var made: Dictionary = MANIFEST.make_scene_context(selected, "scene.test.b", "receipt.1")
	var independent: Dictionary = MANIFEST.make_scene_context(detached, "scene.test.b", "receipt.1")
	assert_true(made.ok, str(made))
	assert_eq(made, independent, "prepared fingerprint and catalogue preserve the independently computed result")
	if made.ok:
		var resolved := MANIFEST.resolve_scene_context(made.value, selected)
		var expected := MANIFEST.resolve_scene_context(made.value, detached)
		assert_true(resolved.ok, str(resolved))
		assert_eq(resolved, expected)
		if resolved.ok:
			assert_true(resolved.value.record.is_read_only())
			assert_same(resolved.value.snapshot, made.value)
			assert_true(made.value.is_read_only())
			assert_eq(selected, detached, "playback data cannot mutate the prepared story")
			assert_eq(MANIFEST.resolve_scene_context(made.value, selected), expected)
		detached.audio_catalogue.plans[0].revision = 2
		assert_false(MANIFEST.resolve_scene_context(made.value, detached).ok,
			"modified arbitrary registration cannot reuse the selected fingerprint")
	scope.restore()

func test_named_presentation_selects_existing_plan_without_entry_binding() -> void:
	var registration := _registration()
	var named := MANIFEST.make_named_presentation_context(registration, "TEST.audio.01", "receipt.1")
	assert_true(named.ok)
	assert_eq(named, MANIFEST.make_scene_context(registration, "scene.test.b", "receipt.1"))
	var resolved := MANIFEST.resolve_scene_context(named.value, registration)
	assert_true(resolved.ok)
	assert_eq(resolved.value.load_seconds, 1.0)
	assert_eq(resolved.value.snapshot.selection.plan_id, "TEST.audio.01")
	var silence := MANIFEST.make_named_presentation_context(registration, "", "receipt.1")
	assert_true(silence.ok)
	assert_null(silence.value.selection)
	assert_null(MANIFEST.resolve_scene_context(silence.value, registration).value.record)
	var missing := MANIFEST.make_named_presentation_context(registration, "missing", "receipt.1")
	assert_false(missing.ok)
	assert_eq(missing.code, &"reading_content_error")
	assert_eq(missing.details.audio_plan_id, "missing")
	assert_true(str(missing.message).contains("missing"))
	assert_false(MANIFEST.make_named_presentation_context(registration, "TEST.audio.01", "").ok)


func test_inline_catalogue_supports_story_assets_gain_and_music_start_on_load() -> void:
	var registration := _registration()
	var catalogue: Dictionary = registration.audio_catalogue
	catalogue.schema_version = 3
	catalogue.assets[0].path = "res://audio/bgm/quiet_room.nsf"
	catalogue.assets[0].duration_ms = 0
	catalogue.assets[0]["gain_db"] = -4.0
	catalogue.plans[0].music = catalogue.plans[0].ambience_asset_id
	catalogue.plans[0].ambience_asset_id = null
	assert_true(_valid(catalogue))
	var context := MANIFEST.make_named_presentation_context(registration, "TEST.audio.01", "admission.inline")
	assert_true(context.ok)
	var resolved := MANIFEST.resolve_scene_context(context.value, registration)
	assert_true(resolved.ok)
	assert_true(resolved.value.inline_audio)
	assert_eq(resolved.value.load_seconds, resolved.value.entrance_seconds)
	assert_eq(resolved.value.record.gain_db, -4.0)
	catalogue.assets[0].gain_db = "loud"
	assert_false(_valid(catalogue), "manually edited gain must be numeric")


func test_sorted_catalogue_resolves_edges_and_gaps_without_changing_order() -> void:
	var registration := _registration()
	var catalogue: Dictionary = registration.audio_catalogue
	var template := _catalogue()
	catalogue.assets.clear()
	catalogue.plans.clear()
	catalogue.bindings.clear()
	registration.entry_manifest.entries.clear()
	for i in 9:
		var key := "scene.%02d" % (i * 2)
		catalogue.assets.append(template.assets[0].merged({"asset_id": key}, true))
		catalogue.plans.append(template.plans[0].merged({"plan_id": key, "ambience_asset_id": key}, true))
		catalogue.bindings.append({"entry_id": key, "plan_id": key})
		registration.entry_manifest.entries.append({"entry_id": key})
	var before := registration.duplicate(true)
	for binding in catalogue.bindings:
		var made := MANIFEST.make_scene_context(registration, binding.entry_id, "receipt")
		assert_true(made.ok)
		assert_eq(made.value.selection.plan_id, binding.entry_id)
		var resolved := MANIFEST.resolve_scene_context(made.value, registration)
		assert_true(resolved.ok)
		assert_eq(resolved.value.record.asset_id, binding.entry_id)
	for missing in ["before", "scene.07", "scene.18"]:
		assert_eq(MANIFEST.make_scene_context(registration, missing, "receipt").code, &"invalid_scene_audio_context")
		assert_eq(MANIFEST.make_named_presentation_context(registration, missing, "receipt").code, &"reading_content_error")
	assert_eq(registration, before)


func test_music_fields_require_string_keys_and_the_authored_value_type() -> void:
	var manifest := MANIFEST.new()
	for pair in [
		["main_desktop", {"pressure": 10, "health": 2}],
		["dating", {"friend_id": "lavinia", "mood": "mad"}],
		["ending", {"ending_id": "ending.alone"}],
	]:
		assert_true(manifest.resolve_music_context(pair[0], pair[1]).ok)
		for field in pair[1]:
			var wrong_key: Dictionary = {StringName(field): pair[1][field]}
			assert_eq(manifest.resolve_music_context(pair[0], wrong_key).code, &"invalid_audio_context")
			var wrong_value: Dictionary = {field: "1" if pair[0] == "main_desktop" else 1}
			assert_eq(manifest.resolve_music_context(pair[0], wrong_value).code, &"invalid_audio_context")
		assert_eq(manifest.resolve_music_context(pair[0], {"extra": true}).code, &"invalid_audio_context")
		assert_eq(manifest.resolve_ambience_context("room", pair[1]).code, &"invalid_audio_context")
