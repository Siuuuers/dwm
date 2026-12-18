extends GutTest

const ARCHIVE := preload("res://tests/support/ArchivedProfile.gd")
const FIXTURE := preload("res://tests/support/DialogueLibraryFixture.gd")
const CATALOGUE := preload("res://scripts/narrative/DialogueLibraryCatalogue.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const JSON_RULES := preload("res://scripts/validation/JsonSchemaValidator.gd")

func before_each() -> void:
	assert_true(FIXTURE.install().ok)

func after_each() -> void:
	assert_true(CATALOGUE.configure([], [], {}).ok)

func _fixture() -> Dictionary:
	var files := FILES.new()
	var storage := STORAGE.new("TEST.dialogue-library", files)
	var profile: Node = autofree(PROFILE.new())
	assert_true(profile.initialize(storage).ok)
	return {"profile": profile, "files": files, "storage": storage}

func _read(profile: Node, beat: Dictionary = {}) -> Dictionary:
	if beat.is_empty(): beat = FIXTURE.beat()
	return FIXTURE.read_checkpoint(profile, beat)

func test_discovery_is_durable_and_queries_and_repeated_reads_do_not_write() -> void:
	var f := _fixture()
	assert_eq(f.profile.get_dialogue_library(), {"checkpoints": [], "witnesses": {}})
	assert_true(_read(f.profile).ok)
	assert_eq(f.profile.get_dialogue_library(), FIXTURE.discovery())
	var before: Dictionary = f.files.snapshot_persisted()
	var revision: int = f.profile.get_profile_revision()
	var discovery: Dictionary = f.profile.get_dialogue_library()
	assert_true(discovery.checkpoints.is_read_only())
	assert_true(discovery.witnesses.is_read_only())
	assert_same(f.profile.get_dialogue_library(), discovery)
	assert_true(_read(f.profile).ok)
	assert_eq(f.profile.get_profile_revision(), revision)
	assert_eq(f.files.snapshot_persisted(), before)
	var restarted: Node = autofree(PROFILE.new())
	assert_true(restarted.initialize(STORAGE.new("TEST.dialogue-library", FILES.new(before))).ok)
	assert_eq(restarted.get_dialogue_library(), FIXTURE.discovery())

func test_reset_is_separate_and_old_read_history_never_refills_without_new_reading() -> void:
	var f := _fixture()
	assert_true(_read(f.profile).ok)
	assert_true(ARCHIVE.ending(f.profile, "ending.alone", "TEST.library:ending").ok)
	var before: Dictionary = f.profile.get_profile_snapshot().duplicate()
	watch_signals(f.profile)
	assert_true(f.profile.reset_dialogue_library().ok)
	assert_signal_emit_count(f.profile, "dialogue_library_changed", 1)
	var after: Dictionary = f.profile.get_profile_snapshot().duplicate()
	before.erase("dialogue_library")
	after.erase("dialogue_library")
	assert_eq(after, before, "library reset changes neither Skip, Artwork, endings nor preferences")
	assert_eq(CATALOGUE.reached_passages(f.profile.get_dialogue_library()), [])
	assert_true(f.profile.is_caption_variant_witnessed(FIXTURE.beat()))
	assert_true(_read(f.profile).ok, "already-read text must rediscover after explicit reset")
	assert_eq(f.profile.get_dialogue_library(), FIXTURE.discovery())
	assert_signal_emit_count(f.profile, "dialogue_library_changed", 2)
	for method: String in ["reset_visited_history", "reset_gallery", "reset_preferences", "reset_controls"]:
		assert_true(f.profile.call(method).ok)
		assert_eq(f.profile.get_dialogue_library(), FIXTURE.discovery(), method)
	assert_true(f.profile.reset_entire_profile().ok)
	assert_eq(f.profile.get_dialogue_library(), {"checkpoints": [], "witnesses": {}})

func test_same_line_variant_and_thought_need_their_own_visible_read() -> void:
	var f := _fixture()
	assert_true(_read(f.profile).ok)
	var rows: Array = CATALOGUE.reached_passages(f.profile.get_dialogue_library())
	assert_false(rows[0].entries[1].read)
	assert_false(rows[0].entries[2].read)
	assert_true(_read(f.profile, FIXTURE.beat("read", true)).ok)
	rows = CATALOGUE.reached_passages(f.profile.get_dialogue_library())
	assert_true(rows[0].entries[1].read)
	assert_false(rows[0].entries[2].read)
	assert_true(_read(f.profile, FIXTURE.beat("short")).ok)
	rows = CATALOGUE.reached_passages(f.profile.get_dialogue_library())
	assert_true(rows[0].entries[2].read)
	assert_false(rows[0].entries[3].read)

func test_read_history_without_checkpoint_is_not_backfilled_and_restore_cannot_rewind() -> void:
	var f := _fixture()
	var beat := FIXTURE.beat()
	assert_true(f.profile.mark_caption_variant_witnessed(beat).ok)
	var older: Dictionary = f.profile.get_profile_snapshot()
	assert_eq(f.profile.get_dialogue_library(), {"checkpoints": [], "witnesses": {}})
	assert_true(_read(f.profile).ok)
	assert_false(f.profile.apply_restore_silent({"profile": older}).ok)
	assert_eq(f.profile.get_dialogue_library(), FIXTURE.discovery())

func test_mixed_batch_discovers_only_matching_variants_and_publishes_once() -> void:
	var f := _fixture()
	watch_signals(f.profile)
	var checkpoint := FIXTURE.CHECKPOINT
	var before: Dictionary = f.profile.get_profile_snapshot()
	var beats: Array[Dictionary] = []
	assert_true(f.profile.stage_caption_history(beats, checkpoint).unchanged)
	beats.assign([FIXTURE.beat(), {}])
	assert_false(f.profile.stage_caption_history(beats, checkpoint).ok)
	assert_same(f.profile.get_profile_snapshot(), before)
	beats.assign([FIXTURE.beat("unreached"), FIXTURE.beat(), FIXTURE.beat()])
	assert_true(f.profile.stage_caption_history(beats, checkpoint).ok)
	var discovered: Dictionary = f.profile.get_dialogue_library()
	assert_eq(discovered, FIXTURE.discovery())
	assert_eq(before.dialogue_library, {"checkpoints": [], "witnesses": {}})
	assert_true(f.profile.stage_caption_history(beats, checkpoint).unchanged)
	assert_signal_emit_count(f.profile, "dialogue_library_changed", 1)
	assert_true(f.profile.stage_caption_history(beats, FIXTURE.UNREACHED).ok)
	assert_eq(discovered, FIXTURE.discovery())
	var current: Dictionary = f.profile.get_dialogue_library()
	assert_eq(current.checkpoints, [checkpoint, FIXTURE.UNREACHED])
	assert_eq(current.witnesses.size(), 2)
	assert_true(current.witnesses.has(FIXTURE.key(beats[0])))
	assert_signal_emit_count(f.profile, "dialogue_library_changed", 2)

func test_registered_checkpoint_without_entries_is_still_reached() -> void:
	var passage := {"id": "TEST.empty", "title": {"en": "empty"}, "entries": []}
	assert_true(CATALOGUE.configure([passage], [], {passage.id: true}).ok)
	assert_true(CATALOGUE.checkpoint_witnesses(passage.id).is_read_only())
	var f := _fixture()
	assert_true(FIXTURE.read_checkpoint(f.profile, FIXTURE.beat(), passage.id).ok)
	assert_eq(f.profile.get_dialogue_library(), {"checkpoints": [passage.id], "witnesses": {}})

func test_write_real_profile_for_fresh_process() -> void:
	assert_false(OS.get_environment("DWM_TEST_ROOT").is_empty(), "isolated cloud root required")
	var root := ProjectSettings.globalize_path("user://TEST.dialogue-library-process")
	assert_eq(DirAccess.make_dir_recursive_absolute(root), OK)
	var profile: Node = autofree(PROFILE.new())
	assert_true(profile.initialize(STORAGE.new(root)).ok)
	assert_true(_read(profile).ok)
	assert_eq(profile.get_dialogue_library(), FIXTURE.discovery())

func test_machine_schema_requires_current_library_discovery() -> void:
	var machine: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://schemas/profile.schema.json"))
	var profile := SCHEMA.make_defaults()
	profile.dialogue_library = FIXTURE.discovery()
	assert_true(JSON_RULES.check(profile, machine).ok)
	assert_true(SCHEMA.validate(profile).ok, "library remains independent from Skip history")
	profile.erase("dialogue_library")
	assert_false(JSON_RULES.check(profile, machine).ok)
	assert_false(SCHEMA.validate(profile).ok)
