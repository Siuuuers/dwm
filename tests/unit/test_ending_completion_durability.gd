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


func test_causal_completion_commits_gallery_and_pair_witness_atomically_and_keeps_general_guard() -> void:
	var gate: RefCounted = GATE.new()
	var storage: RefCounted = STORAGE.new("ending-profile/root", OPS.new())
	var profile := _profile(storage, gate)
	var token := "ending:run-one:gallery:ending.priscilla_lavinia.sweet"
	assert_false(profile.has_completed_ending())
	assert_true(profile.prepare_ending_unlock("ending.priscilla_lavinia.sweet", token).ok)
	assert_false(profile.has_completed_ending(), "preparation has no achievement")
	assert_false(profile.record_ending_completion("ending.priscilla_lavinia.sweet", token, "love_sweet").ok)
	var lease: Dictionary = gate.acquire(&"causal_transaction")
	assert_true(lease.ok)
	assert_false(profile.set_preference(&"preferences.language.primary_locale_id", "zh-CN").ok,
		"ordinary external Profile writes stay fenced")
	assert_false(profile.record_ending_completion("ending.priscilla_lavinia.sweet", token, "love_dark").ok)
	assert_false(profile.has_completed_ending())
	assert_true(profile.record_ending_completion("ending.priscilla_lavinia.sweet", token, "love_sweet").ok)
	assert_true(profile.has_completed_ending())
	assert_eq(profile.get_pair_form_witnesses().value, ["love_sweet"])
	var revision: int = profile.get_profile_revision()
	assert_true(profile.record_ending_completion("ending.priscilla_lavinia.sweet", token, "love_sweet").ok)
	assert_eq(profile.get_profile_revision(), revision, "exact replay does not rewrite Profile")
	assert_false(profile.record_ending_completion("ending.priscilla_lavinia.sweet", token, "ambiguous_sweet").ok)
	assert_false(profile.record_ending_completion("ending.priscilla_lavinia.sweet", token).ok)
	assert_eq(profile.get_profile_revision(), revision, "changed same-tone form is a refused replay")
	assert_true(gate.release(&"causal_transaction", lease.value.token).ok)
	assert_true(profile.reset_gallery().ok)
	assert_eq(profile.get_profile_snapshot().gallery_unlocks, [])
	assert_true(profile.has_completed_ending(), "Clear Gallery cannot rewind the first-ending milestone")
	var restored := _profile(storage, gate)
	assert_true(restored.has_completed_ending(), "the milestone survives actual storage reload")
	assert_true(restored.reset_entire_profile().ok)
	assert_false(restored.has_completed_ending(), "only full Profile reset removes the milestone")
	assert_false(_profile(storage, gate).has_completed_ending(), "the full-reset exception is durable")
	lease = gate.acquire(&"causal_transaction")
	assert_true(restored.record_ending_completion("ending.alone", "ending:new-run:gallery:ending.alone").ok)
	assert_true(gate.release(&"causal_transaction", lease.value.token).ok)
	assert_true(restored.has_completed_ending(), "a later physical ending earns the milestone again")


func test_legacy_gallery_only_discovery_keeps_its_milestone_when_gallery_is_cleared() -> void:
	var gate: RefCounted = GATE.new()
	var storage: RefCounted = STORAGE.new("ending-legacy/root", OPS.new())
	var profile := _profile(storage, gate)
	var legacy: Dictionary = profile.get_profile_snapshot()
	legacy.gallery_unlocks = ["ending.alone"]
	assert_true(profile.commit_prepared_profile(legacy).ok)
	assert_true(profile.has_completed_ending())
	assert_true(profile.reset_gallery().ok)
	assert_true(profile.has_completed_ending())
	assert_true(_profile(storage, gate).has_completed_ending())
	assert_true(profile.reset_entire_profile().ok)
	assert_false(profile.has_completed_ending(), "full reset also removes legacy milestone evidence")
