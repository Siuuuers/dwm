extends "res://addons/gut/test.gd"

const FILE := preload("res://scripts/profile/ProfileFile.gd")
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const LEDGER := preload("res://scripts/profile/CaptionWitnessLedger.gd")

const STANDARD := {"owning_entry_id": "Day1", "line_id": "line.Day1.one", "beat_id": "beat.line.Day1.one",
	"presentation_signature": {"variant_id": "beat.line.Day1.one", "content_revision": "1"}}
const HISTORICAL := {"owning_entry_id": "retired", "line_id": "line.Day1.one", "beat_id": "release-1",
	"presentation_signature": {"variant_id": "past", "format": ["edition", {"voice": 2}, null, true]}}


func _profile(beats: Array) -> Dictionary:
	var profile := SCHEMA.make_defaults()
	profile.visited_line_ids = ["unwitnessed-line", STANDARD.line_id]
	for beat: Dictionary in beats:
		profile.witnessed_caption_variants[LEDGER.witness_id(beat)] = beat
	return profile


func test_legacy_reads_keep_the_original_document_and_empty_writes_stay_small() -> void:
	var empty := SCHEMA.make_defaults()
	assert_same(FILE.encode(empty).value, empty)
	var old := _profile([STANDARD, HISTORICAL])
	assert_same(FILE.decode(old).value, old)
	assert_true(SCHEMA.check(FILE.decode(old).value).ok)


func test_exact_witnesses_round_trip_in_canonical_order_independent_of_content_registry() -> void:
	var profile := _profile([HISTORICAL, STANDARD])
	var disk: Dictionary = FILE.encode(profile).value
	assert_eq(disk.schema_version, 12)
	assert_eq(profile.schema_version, 10)
	assert_eq(disk, FILE.encode(_profile([STANDARD, HISTORICAL])).value)
	var packed: Dictionary = disk.witnessed_caption_variants
	assert_eq(packed.without_standard, ["unwitnessed-line"])
	assert_eq(packed.extra, [[HISTORICAL.line_id, HISTORICAL.owning_entry_id, HISTORICAL.beat_id, HISTORICAL.presentation_signature]])
	var restored := FILE.decode(disk)
	assert_true(restored.ok, str(restored))
	assert_eq(restored.value, profile)
	assert_true(SCHEMA.check(restored.value).ok)


func test_complete_visits_preserve_sorted_checksum_and_extra_variants() -> void:
	var alternate := HISTORICAL.merged({"beat_id": "release-2"}, true)
	var beats := [alternate, STANDARD, HISTORICAL]
	var profile := _profile(beats)
	profile.visited_line_ids = [STANDARD.line_id]
	var keys: Array = profile.witnessed_caption_variants.keys()
	keys.sort()
	var disk: Dictionary = FILE.encode(profile).value
	var packed: Dictionary = disk.witnessed_caption_variants
	assert_eq(packed.sha256, "".join(keys).sha256_text())
	assert_eq(packed.without_standard, [])
	assert_eq(packed.extra.size(), 2)
	assert_eq(FILE.decode(disk).value, profile)
	beats.reverse()
	var reversed := _profile(beats)
	reversed.visited_line_ids = [STANDARD.line_id]
	assert_eq(FILE.encode(reversed).value, disk)


func test_standard_witness_reload_matches_canonical_ids_for_ascii_and_unusual_lines() -> void:
	var logical := SCHEMA.make_defaults()
	for line: String in ["line.Day-1.A_03", "line.古い.one", "line.a\"b.one", "line.old.\n", "line.retired.句", "line.old.a\"b", "line.old.a\\b"]:
		var beat_id := "beat." + line
		var beat := {"line_id": line, "beat_id": beat_id, "owning_entry_id": FILE._line_owner(line),
			"presentation_signature": {"variant_id": beat_id, "content_revision": "1"}}
		logical.visited_line_ids.append(line)
		logical.witnessed_caption_variants[WRITER.sha256(beat)] = beat
	var disk := FILE.encode(logical)
	assert_true(disk.ok)
	var reopened := FILE.decode(disk.value)
	assert_true(reopened.ok)
	assert_eq(reopened.value, logical)


func test_standard_reload_rejects_blank_owner_even_with_matching_digest() -> void:
	var beat := {"line_id": "line.  .one", "beat_id": "beat.line.  .one", "owning_entry_id": "  ",
		"presentation_signature": {"content_revision": "1", "variant_id": "beat.line.  .one"}}
	var disk := {"schema_version": 12, "visited_line_ids": [beat.line_id],
		"witnessed_caption_variants": {"without_standard": [], "extra": [], "sha256": WRITER.sha256(beat).sha256_text()}}
	assert_eq(FILE.decode(disk).code, &"invalid_caption_witness_ledger")


func test_invalid_logical_key_is_never_replaced_by_derived_identity() -> void:
	var profile := _profile([])
	profile.witnessed_caption_variants["0".repeat(64)] = HISTORICAL
	assert_false(FILE.encode(profile).ok)
	var invalid_visit := _profile([STANDARD])
	invalid_visit.visited_line_ids.clear()
	assert_false(FILE.encode(invalid_visit).ok)


func test_visited_only_and_custom_only_lines_preserve_order_and_exact_evidence() -> void:
	var custom := HISTORICAL.merged({"line_id": "line.Old.branch.last", "owning_entry_id": "other"}, true)
	var profile := _profile([STANDARD, HISTORICAL, custom])
	profile.visited_line_ids = [custom.line_id, "older visit", STANDARD.line_id]
	var disk: Dictionary = FILE.encode(profile).value
	assert_eq(disk.witnessed_caption_variants.standard, [STANDARD.line_id])
	assert_eq(FILE.decode(disk).value, profile)
	disk.visited_line_ids = ["older visit", STANDARD.line_id, custom.line_id]
	var reordered: Dictionary = FILE.decode(disk).value
	assert_eq(reordered.witnessed_caption_variants, profile.witnessed_caption_variants)
	assert_eq(reordered.visited_line_ids, disk.visited_line_ids)


func test_damaged_checksum_missing_visits_and_repeated_extra_variants_fail() -> void:
	var disk: Dictionary = FILE.encode(_profile([STANDARD, HISTORICAL])).value
	var packed: Dictionary = disk.witnessed_caption_variants
	var original: Array = packed.extra[0]
	for malformed: Variant in [[original, original], [["line", "owner"]], [[42, "owner", "beat", {}]],
			[[STANDARD.line_id, STANDARD.owning_entry_id, STANDARD.beat_id, STANDARD.presentation_signature]]]:
		packed.extra = malformed
		assert_false(FILE.decode(disk).ok, str(malformed))
	packed.extra = [original]
	for missing: Variant in [["unknown"], ["unwitnessed-line", "unwitnessed-line"], [], [7]]:
		packed.without_standard = missing
		assert_false(FILE.decode(disk).ok, str(missing))
	packed.without_standard = ["unwitnessed-line"]
	packed.sha256 = "0".repeat(64)
	assert_false(FILE.decode(disk).ok)


func _v11(logical: Dictionary) -> Dictionary:
	return logical.merged({"schema_version": 11, "witnessed_caption_variants": {
		"rows": [["Day1", "line.Day1.one"], ["retired", "line.Day1.one", "release-1", HISTORICAL.presentation_signature]],
		"sha256": "a62d33ec44db683fc3ad1f37502097d3d7773d77f9bc8ea892ce4adacbf1df18"}}, true)


func test_previous_compact_file_requires_the_original_rows_order_and_checksum() -> void:
	var logical := _profile([STANDARD, HISTORICAL])
	var disk := _v11(logical)
	assert_eq(FILE.decode(disk).value, logical)
	disk.witnessed_caption_variants.rows.reverse()
	assert_false(FILE.decode(disk).ok)
	disk.witnessed_caption_variants.rows.reverse()
	disk.witnessed_caption_variants.sha256 = "0".repeat(64)
	assert_false(FILE.decode(disk).ok)


func test_invalid_witness_cannot_use_the_checksum_of_an_empty_id() -> void:
	var raw := _profile([STANDARD])
	raw.schema_version = 11
	raw.witnessed_caption_variants = {"rows": [["", STANDARD.line_id]], "sha256": "".sha256_text()}
	assert_eq(FILE.decode(raw).code, &"invalid_caption_witness_ledger")
	raw.schema_version = 12
	raw.witnessed_caption_variants = {"extra": [["", "", "", {}]], "standard": [], "sha256": "".sha256_text()}
	assert_eq(FILE.decode(raw).code, &"invalid_caption_witness_ledger")


func test_grouped_visits_round_trip_in_order_with_literal_and_historical_ids() -> void:
	var logical := _profile([STANDARD, HISTORICAL])
	logical.visited_line_ids = ["single", "line.Day1.one", "line.Day1.", "分岐.旧幕.😀", "分岐.旧幕.甲",
		"分岐.旧幕.乙", "分岐.旧幕.丙", "x.a", "x.b", "line.Day1.two", "line.Day1.句", "line.Day1.a|b", "another"]
	var disk: Dictionary = FILE.encode(logical).value
	assert_eq(disk.schema_version, FILE.DISK_VERSION)
	assert_eq(disk.visited_line_ids, ["single", ["line.Day1.", "one|"], ["分岐.旧幕.", "😀|甲|乙|丙"],
		"x.a", "x.b", ["line.Day1.", "two|句"], "line.Day1.a|b", "another"])
	assert_eq(FILE.decode(disk).value, logical)
	for bad: Variant in [17, ["missing.dot", "a", "b"], ["ok."], ["ok.", {}, "b"]]:
		disk.visited_line_ids = [bad]
		assert_false(FILE.decode(disk).ok)


func test_next_write_reads_previous_formats_and_keeps_backups_restorable() -> void:
	var logical := _profile([STANDARD, HISTORICAL])
	for prior in [logical, _v11(logical)]:
		_check_migration(prior, logical, 12)
	logical.visited_line_ids.append("line.Day1.two")
	var old_compact := _v11(logical)
	old_compact.schema_version = 12
	old_compact.witnessed_caption_variants = {"standard": [STANDARD.line_id], "extra": [
		[HISTORICAL.line_id, HISTORICAL.owning_entry_id, HISTORICAL.beat_id, HISTORICAL.presentation_signature]],
		"sha256": old_compact.witnessed_caption_variants.sha256}
	_check_migration(old_compact, logical, 13)


func _check_migration(prior: Dictionary, legacy: Dictionary, expected_version: int) -> void:
	var manager_script := preload("res://autoload/ProfileManager.gd")
	var storage_script := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
	var files_script := preload("res://tests/support/FakeFileOps.gd")
	var writer := preload("res://scripts/validation/CanonicalJsonWriter.gd")
	var reader := preload("res://scripts/validation/StrictJson.gd")
	var original: PackedByteArray = writer.stringify(prior).value.to_utf8_buffer()
	var path := "migration/profile.json"
	var files := files_script.new({path: original})
	var storage := storage_script.new("migration", files)
	var manager: Node = autofree(manager_script.new())
	var loaded: Dictionary = manager.initialize(storage)
	assert_true(loaded.ok, str(loaded))
	if not loaded.ok: return
	assert_eq(loaded.value, legacy)
	assert_eq(files.read_bytes(path).value, original)
	var contrast: bool = legacy.preferences.accessibility.high_contrast
	var saved: Dictionary = manager.set_preference(&"preferences.accessibility.high_contrast", contrast if prior.schema_version == 10 else not contrast)
	assert_true(saved.ok, str(saved))
	if not saved.ok: return
	var bytes: PackedByteArray = files.read_bytes(path).value
	var disk := reader.parse_object(bytes.get_string_from_utf8())
	assert_eq(disk.value.schema_version, expected_version)
	if prior.schema_version == 10: assert_lt(bytes.size(), original.size())
	var backup: PackedByteArray = files.read_bytes(path + ".bak").value
	assert_eq(backup, original)
	var reopened: Node = autofree(manager_script.new())
	assert_eq(reopened.initialize(storage).value, manager.get_profile_snapshot())
	var recovered: Node = autofree(manager_script.new())
	assert_eq(recovered.initialize(storage_script.new("migration", files_script.new({path: backup}))).value, legacy)


func test_reused_standard_history_respects_visit_order_and_canonical_list_choice() -> void:
	var manager: Node = autofree(preload("res://autoload/ProfileManager.gd").new())
	var profile := _profile([STANDARD])
	var disk: Dictionary = FILE.encode(profile).value
	var loaded: Dictionary = manager._profile_text_validator(WRITER.stringify(disk).value)
	assert_true(loaded.ok)
	var previous: Dictionary = manager._profile_parsed_document
	var reused := FILE._encode_validated(loaded.value, previous)
	assert_same(reused.value.witnessed_caption_variants, previous.disk.witnessed_caption_variants)
	var changed: Dictionary = loaded.value.merged({"visited_line_ids": ["one", STANDARD.line_id, "two"]}, true)
	var encoded := FILE._encode_validated(changed, previous)
	assert_eq(encoded.value.witnessed_caption_variants.standard, [STANDARD.line_id])
	assert_eq(encoded.value, FILE.encode(changed).value)
	disk.witnessed_caption_variants.erase("without_standard")
	disk.witnessed_caption_variants.standard = [STANDARD.line_id]
	loaded = manager._profile_text_validator(WRITER.stringify(disk).value)
	assert_true(loaded.ok)
	var normalized := FILE._encode_validated(loaded.value, manager._profile_parsed_document)
	assert_eq(normalized.value.witnessed_caption_variants.without_standard, ["unwitnessed-line"])
	assert_eq(normalized.value, FILE.encode(profile).value)


func test_visit_groups_reuse_only_the_same_immutable_history() -> void:
	var profile := _profile([STANDARD])
	profile.visited_line_ids = [STANDARD.line_id, "line.Day1.two"]
	profile.visited_line_ids.make_read_only()
	var cache := {}
	var first := FILE._encode_validated(profile, {}, cache)
	var second := FILE._encode_validated(profile, {}, cache)
	assert_same(second.value.visited_line_ids, first.value.visited_line_ids)
	assert_eq(second.value, FILE.encode(profile).value)
	profile.visited_line_ids = ["line.Day1.two", STANDARD.line_id]
	var reversed := FILE._encode_validated(profile, {}, cache)
	assert_eq(reversed.value.visited_line_ids, [["line.Day1.", "two|one"]])
	profile.visited_line_ids.append("line.Day1.three")
	var extended := FILE._encode_validated(profile, {}, cache)
	assert_eq(extended.value, FILE.encode(profile).value)
	assert_eq(FILE.decode(extended.value).value, profile)
	assert_eq(first.value.visited_line_ids, [["line.Day1.", "one|two"]])


func test_packed_witnesses_require_the_same_frozen_visits_and_ledger() -> void:
	var profile := _profile([STANDARD])
	var cache := {}
	var mutable := FILE._encode_validated(profile, {}, cache)
	profile.visited_line_ids.make_read_only()
	profile.witnessed_caption_variants.make_read_only()
	var first := FILE._encode_validated(profile, {}, cache)
	var packed: Dictionary = first.value.witnessed_caption_variants
	assert_not_same(packed, mutable.value.witnessed_caption_variants)
	assert_true(packed.is_read_only())
	assert_true(packed.without_standard.is_read_only())
	assert_same(FILE._encode_validated(profile, {}, cache).value.witnessed_caption_variants, packed)

	profile.visited_line_ids = [STANDARD.line_id, "another-line"]
	profile.visited_line_ids.make_read_only()
	var changed := FILE._encode_validated(profile, {}, cache)
	assert_eq(changed.value.witnessed_caption_variants.without_standard, ["another-line"])
	assert_eq(changed.value, FILE.encode(profile).value)
	profile.witnessed_caption_variants = _profile([STANDARD, HISTORICAL]).witnessed_caption_variants
	profile.witnessed_caption_variants.make_read_only()
	var extended := FILE._encode_validated(profile, {}, cache)
	assert_eq(extended.value.witnessed_caption_variants.extra.size(), 1)
	assert_eq(FILE.decode(extended.value).value, profile)


func test_historical_owner_requires_explicit_storage_only_after_v11() -> void:
	var retired := STANDARD.merged({"owning_entry_id": "retired"}, true)
	var profile := _profile([retired])
	profile.visited_line_ids = [retired.line_id]
	var encoded := FILE.encode(profile)
	assert_true(encoded.ok)
	var packed: Dictionary = encoded.value.witnessed_caption_variants
	assert_eq(packed.standard, [])
	assert_eq(packed.extra, [[retired.line_id, "retired", retired.beat_id, retired.presentation_signature]])
	assert_eq(FILE.decode(encoded.value).value, profile)
	var old := profile.merged({"schema_version": 11, "witnessed_caption_variants": {
		"rows": [["retired", retired.line_id]], "sha256": packed.sha256}}, true)
	assert_eq(FILE.decode(old).value, profile)
	old.witnessed_caption_variants.rows[0].append_array([retired.beat_id, retired.presentation_signature])
	assert_false(FILE.decode(old).ok)
