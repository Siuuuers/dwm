extends GutTest

const LIFECYCLE := preload("res://scripts/domain/run/RunLifecycle.gd")

# Deliberately injected issuer for lifecycle unit isolation; this is not durable
# identity/Profile acceptance evidence.
class IssuerProbe extends RefCounted:
	var refuse := false
	func verify_issued(receipt: Dictionary, _purpose: StringName) -> Dictionary:
		if refuse: return {"ok": false, "code": &"injected_issuer_refusal"}
		var verified := receipt.duplicate()
		verified.make_read_only()
		return {"ok": true, "value": {"receipt": verified}}
	func validate_child(_provenance: Dictionary, _kind: StringName) -> Dictionary:
		return {"ok": false, "code": &"injected_child_refusal"}

func _scene() -> Dictionary:
	return {"run_id": "test.run", "branch_id": "test.branch", "desktop_timeline_generation": 1,
		"causal_day_instance": "test.day", "causal_day_instance_issuer_receipt": {
			"counter": 1, "namespace": "test", "numeric_value": 1, "purpose": "causal_day_instance",
			"receipt_id": "test.receipt", "token": "test.day"},
		"restore_provenance": null, "state": "PLAYING"}


func test_scene_restore_keeps_identity_and_detached_state() -> void:
	var owner := LIFECYCLE.new()
	var issuer := IssuerProbe.new()
	assert_true(owner.configure_scene_issuer(issuer).ok)
	var source := _scene()
	assert_true(owner.commit_restore(source).ok)
	source.causal_day_instance_issuer_receipt.counter = 2
	var captured := owner.to_dict()
	assert_eq(captured, _scene())
	assert_true(captured.causal_day_instance_issuer_receipt.is_read_only())
	assert_true(is_same(captured.causal_day_instance_issuer_receipt, owner.get_desktop_identity_context().causal_day_instance_issuer_receipt))
	assert_eq(owner.to_dict(), _scene())
	assert_false(owner.to_dict().has("day"))
	assert_false(owner.to_dict().has("dark_mode"))

func test_scene_refuses_legacy_extras_and_unissued_identity_without_mutation() -> void:
	var owner := LIFECYCLE.new()
	var issuer := IssuerProbe.new()
	assert_true(owner.configure_scene_issuer(issuer).ok)
	assert_true(owner.commit_restore(_scene()).ok)
	var before := owner.to_dict()
	var mixed := _scene()
	mixed["day"] = 1
	assert_false(owner.commit_restore(mixed).ok)
	assert_eq(owner.to_dict(), before)
	issuer.refuse = true
	assert_false(owner.commit_restore(_scene()).ok)
	assert_eq(owner.to_dict(), before)

func test_retired_assignment_is_ignored_while_identity_still_requires_issuer() -> void:
	var source := _scene()
	source["scene_assignment"] = {"form": "dark", "retired": true}
	var owner := LIFECYCLE.new()
	assert_true(owner.configure_scene_issuer(IssuerProbe.new()).ok)
	assert_true(owner.commit_restore(source).ok)
	assert_eq(owner.to_dict(), _scene(), "legacy assignment never becomes live state")
	assert_true(owner.is_scene_run())
	assert_false(LIFECYCLE.validate_scene(_scene(), null).ok)

func test_completed_passage_content_provenance_survives_restore_and_clears_for_new_play() -> void:
	var owner := LIFECYCLE.new()
	assert_true(owner.configure_scene_issuer(IssuerProbe.new()).ok)
	var completed := _scene()
	completed.state = "COMPLETED"
	completed["completed_registration_sha256"] = "a".repeat(64)
	assert_true(owner.commit_restore(completed).ok)
	assert_eq(owner.to_dict(), completed)
	assert_true(owner.commit_restore(_scene()).ok)
	assert_false(owner.to_dict().has("completed_registration_sha256"))

func test_completion_content_provenance_cannot_mark_playing_or_terminal_lifecycle() -> void:
	var issuer := IssuerProbe.new()
	var source := _scene()
	source["completed_registration_sha256"] = "a".repeat(64)
	assert_false(LIFECYCLE.validate_scene(source, issuer).ok)
	source.state = "COMPLETED"
	for invalid: Variant in [null, 1, "", "a".repeat(63), "g".repeat(64)]:
		source.completed_registration_sha256 = invalid
		assert_false(LIFECYCLE.validate_scene(source, issuer).ok)
	source.completed_registration_sha256 = "a".repeat(64)
	source["ending_plan"] = {}
	assert_false(LIFECYCLE.validate_scene(source, issuer).ok)
