extends "res://addons/gut/test.gd"

const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")
const MANAGER := preload("res://autoload/ProfileManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const OPS := preload("res://tests/support/FakeFileOps.gd")

func _manager(storage: Object) -> Node:
	var manager := MANAGER.new()
	autofree(manager)
	assert_true(manager.initialize(storage).ok)
	return manager


func test_saved_witnesses_remain_readable_after_reload() -> void:
	var storage := STORAGE.new("profile-pair-form", OPS.new())
	var manager := _manager(storage)
	var candidate: Dictionary = SCHEMA.make_defaults()
	candidate.pair_form_witness_receipts = {"presented-pair-event-1": "love_dark"}
	assert_true(manager.commit_prepared_profile(candidate).ok)
	assert_eq(_manager(storage).get_profile_snapshot().pair_form_witness_receipts.values(), ["love_dark"])

func test_pair_witness_ledger_rejects_unknown_forms_and_empty_receipt_ids() -> void:
	var candidate: Dictionary = SCHEMA.make_defaults()
	candidate["pair_form_witness_receipts"] = {"": "love_dark"}
	assert_false(SCHEMA.validate(candidate).ok)
	candidate.pair_form_witness_receipts = {"event": "invented"}
	assert_false(SCHEMA.validate(candidate).ok)
