extends "res://addons/gut/test.gd"

const FILE := preload("res://scripts/profile/ProfileFile.gd")
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")
const LEDGER := preload("res://scripts/profile/CaptionWitnessLedger.gd")

const STANDARD := {"owning_entry_id": "Day1", "line_id": "line.Day1.one", "beat_id": "beat.line.Day1.one",
	"presentation_signature": {"variant_id": "beat.line.Day1.one", "content_revision": "1"}}
const HISTORICAL := {"owning_entry_id": "retired", "line_id": "line.Day1.one", "beat_id": "release-1",
	"presentation_signature": {"variant_id": "past", "format": ["edition", {"voice": 2}, null, true]}}


func _profile(beats: Array) -> Dictionary:
	var profile := SCHEMA.make_defaults()
	profile.visited_line_ids = ["unwitnessed-line", STANDARD.line_id]
	for beat: Dictionary in beats:
		profile.witnessed_caption_variants[LEDGER.describe(beat).value.witness_id] = beat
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
	assert_eq(disk.schema_version, 11)
	assert_eq(profile.schema_version, 10)
	assert_eq(disk, FILE.encode(_profile([STANDARD, HISTORICAL])).value)
	var rows: Array = disk.witnessed_caption_variants.rows
	assert_has(rows, [STANDARD.owning_entry_id, STANDARD.line_id])
	assert_has(rows, [HISTORICAL.owning_entry_id, HISTORICAL.line_id, HISTORICAL.beat_id, HISTORICAL.presentation_signature])
	var restored := FILE.decode(disk)
	assert_true(restored.ok, str(restored))
	assert_eq(restored.value, profile)
	assert_true(SCHEMA.check(restored.value).ok)


func test_invalid_logical_key_is_never_replaced_by_derived_identity() -> void:
	var profile := _profile([])
	profile.witnessed_caption_variants["0".repeat(64)] = HISTORICAL
	assert_false(FILE.encode(profile).ok)


func test_damaged_duplicated_and_noncanonical_rows_fail_without_replacing_witnesses() -> void:
	var disk: Dictionary = FILE.encode(_profile([STANDARD])).value
	var packed: Dictionary = disk.witnessed_caption_variants
	var original: Array = packed.rows[0]
	for malformed: Variant in [[["Day2", STANDARD.line_id]], [original, original], [["Day1"]], [42],
			[[STANDARD.owning_entry_id, STANDARD.line_id, STANDARD.beat_id, STANDARD.presentation_signature]]]:
		packed.rows = malformed
		assert_false(FILE.decode(disk).ok, str(malformed))
	packed.rows = [original]
	packed.sha256 = "0".repeat(64)
	assert_false(FILE.decode(disk).ok)
	var two: Dictionary = FILE.encode(_profile([STANDARD, HISTORICAL])).value
	two.witnessed_caption_variants.rows.reverse()
	assert_false(FILE.decode(two).ok)

func test_first_ordinary_write_migrates_a_legacy_file_and_keeps_its_backup_restorable() -> void:
	var manager_script := preload("res://autoload/ProfileManager.gd")
	var storage_script := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
	var files_script := preload("res://tests/support/FakeFileOps.gd")
	var writer := preload("res://scripts/validation/CanonicalJsonWriter.gd")
	var reader := preload("res://scripts/validation/StrictJson.gd")
	var legacy := _profile([STANDARD, HISTORICAL])
	var original: PackedByteArray = writer.stringify(legacy).value.to_utf8_buffer()
	var path := "migration/profile.json"
	var files := files_script.new({path: original})
	var storage := storage_script.new("migration", files)
	var manager: Node = autofree(manager_script.new())
	var loaded: Dictionary = manager.initialize(storage)
	assert_true(loaded.ok, str(loaded))
	if not loaded.ok: return
	assert_eq(loaded.value, legacy)
	assert_eq(files.read_bytes(path).value, original)
	var saved: Dictionary = manager.set_preference(&"preferences.accessibility.high_contrast", legacy.preferences.accessibility.high_contrast)
	assert_true(saved.ok, str(saved))
	if not saved.ok: return
	var bytes: PackedByteArray = files.read_bytes(path).value
	var disk := reader.parse_object(bytes.get_string_from_utf8())
	assert_eq(disk.value.schema_version, FILE.DISK_VERSION)
	assert_lt(bytes.size(), original.size())
	var backup: PackedByteArray = files.read_bytes(path + ".bak").value
	assert_eq(backup, original)
	var reopened: Node = autofree(manager_script.new())
	assert_eq(reopened.initialize(storage).value, manager.get_profile_snapshot())
	var recovered: Node = autofree(manager_script.new())
	assert_eq(recovered.initialize(storage_script.new("migration", files_script.new({path: backup}))).value, legacy)
