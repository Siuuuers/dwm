extends GutTest

const PROFILE := preload("res://autoload/ProfileManager.gd")
const GATE := preload("res://scripts/application/transaction/ApplicationMutationGate.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const OPS := preload("res://tests/support/FakeFileOps.gd")

func _profile(storage: RefCounted, gate: RefCounted) -> Node:
	var profile: Node = autofree(PROFILE.new())
	assert_true(profile.initialize(storage).ok)
	assert_true(profile.configure_mutation_gate(gate).ok)
	return profile


func test_archived_pair_witness_and_milestone_survive_gallery_reset_and_reload() -> void:
	var gate: RefCounted = GATE.new()
	var token := "ending:run-one:gallery:ending.priscilla_lavinia.sweet"
	var archived := PROFILE.SCHEMA.make_defaults()
	archived.gallery_unlocks = ["ending.priscilla_lavinia.sweet"]
	archived.gallery_transaction_receipts[token] = {"ending_id": archived.gallery_unlocks[0], "unlocked": true}
	archived.pair_form_witness_receipts["ending:run-one:pair-form:love_sweet"] = "love_sweet"
	var root := "ending-profile/root"
	var storage := STORAGE.new(root, OPS.new({root + "/profile.json": JSON.stringify(archived).to_utf8_buffer()}))
	var profile := _profile(storage, gate)
	assert_true(profile.has_completed_ending())
	assert_eq(profile.get_profile_snapshot().pair_form_witness_receipts.values(), ["love_sweet"])
	assert_true(profile.reset_gallery().ok)
	var reopened := _profile(storage, gate)
	assert_eq(reopened.get_gallery_discovery_snapshot().value.ending_ids, [])
	assert_true(reopened.has_completed_ending())
	assert_eq(reopened.get_profile_snapshot().pair_form_witness_receipts.values(), ["love_sweet"])
	assert_true(reopened.reset_entire_profile().ok)
	assert_false(_profile(storage, gate).has_completed_ending())


func test_legacy_gallery_only_discovery_keeps_its_milestone_when_gallery_is_cleared() -> void:
	var gate: RefCounted = GATE.new()
	var storage: RefCounted = STORAGE.new("ending-legacy/root", OPS.new())
	var profile := _profile(storage, gate)
	var legacy: Dictionary = profile.get_profile_snapshot().duplicate(true)
	legacy.gallery_unlocks = ["ending.alone"]
	assert_true(profile.commit_prepared_profile(legacy).ok)
	assert_true(profile.has_completed_ending())
	assert_true(profile.reset_gallery().ok)
	assert_true(profile.has_completed_ending())
	assert_true(_profile(storage, gate).has_completed_ending())
	assert_true(profile.reset_entire_profile().ok)
	assert_false(profile.has_completed_ending(), "full reset also removes legacy milestone evidence")
