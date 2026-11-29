extends "res://addons/gut/test.gd"
const PORT := preload("res://scripts/application/run/DatingPresentationPort.gd")
const FAKE_OWNER := preload("res://tests/support/FakeDatingPresentationOwner.gd")
const NARRATIVE_OWNER := preload("res://scripts/application/narrative/DialogicPresentationOwnerAdapter.gd")
const ISSUER := preload("res://scripts/application/desktop/DesktopIdentityNonceIssuer.gd")
const ROOT_STORE := preload("res://scripts/infrastructure/identity/DesktopIssuerRootStore.gd")
const NAMESPACE_SOURCE := preload("res://scripts/infrastructure/identity/CryptoDesktopNamespaceSource.gd")
var _root_counter := 0
var _issuer: RefCounted
var _owner: RefCounted
var _port: RefCounted
func before_each() -> void:
	_root_counter += 1
	var result: Dictionary = TemporaryStorage.create("dating-port-%d" % _root_counter)
	assert_true(result.ok, result.get("message", ""))
	if not result.ok:
		return
	var root: String = result.value
	var store: RefCounted = ROOT_STORE.new()
	assert_true(store.configure(JsonFileStorage.new(root), NAMESPACE_SOURCE.new()).get("ok", false))
	assert_true(store.load_or_create().get("ok", false))
	_issuer = ISSUER.new()
	assert_true(_issuer.configure(store).get("ok", false))
	_owner = FAKE_OWNER.new()
	_port = PORT.new()
	assert_true(_port.configure(_issuer, _owner).get("ok", false))


func test_an_unconfigured_dating_port_fails_closed_before_routing_or_physical_start() -> void:
	var production: RefCounted = PORT.new()
	assert_false(production.is_ready())

	var begun: Dictionary = production.begin(_request())
	assert_false(begun.get("ok", true))
	assert_eq(begun.get("code"), &"dating_physical_owner_unconfigured", str(begun))

	var completed: Dictionary = production.complete({
		"presentation_command": {}, "physical_completion_receipt": {},
	})
	assert_false(completed.get("ok", true))
	assert_eq(completed.get("code"), &"dating_physical_owner_unconfigured")


func test_the_dating_port_refuses_the_narrative_owner() -> void:
	# A date presented by the faint adapter would be a category error. The kinds are disjoint.
	var bridge: Node = load("res://autoload/DialogicBridge.gd").new()
	add_child_autofree(bridge)
	var narrative: RefCounted = NARRATIVE_OWNER.new()
	assert_true(narrative.configure(bridge).get("ok", false))
	var fresh: RefCounted = PORT.new()
	var configured: Dictionary = fresh.configure(_issuer, narrative)
	assert_false(configured.get("ok", true))
	assert_eq(configured.get("code"), &"invalid_physical_owner")


func test_configure_is_idempotent_and_refuses_a_replacement_dependency() -> void:
	var replayed: Dictionary = _port.configure(_issuer, _owner)
	assert_true(replayed.get("ok", false))
	assert_true(bool(replayed["value"]["already_configured"]))
	var replaced: Dictionary = _port.configure(_issuer, FAKE_OWNER.new())
	assert_false(replaced.get("ok", true))
	assert_eq(replaced.get("code"), &"presentation_port_already_configured")


func test_a_hospital_route_is_refused_by_the_dating_port() -> void:
	var request := _request()
	request["route_id"] = "hospital"
	assert_eq(_port.begin(request).get("code"), &"presentation_route_mismatch")


func test_retired_dating_timelines_are_refused_before_physical_admission() -> void:
	assert_eq(_port.begin(_request()).get("code"), &"unregistered_presentation_timeline")
	assert_true(_owner.started_commands.is_empty())


func _request() -> Dictionary:
	return {"resolution_id": "resolution.day3", "resolution_issuer_receipt": {},
		"stage_id": "execute_schedule_dates", "substage_id": "presentation.intent.date.day3",
		"route_id": "dating", "timeline_id": "dating.solo.sylvia.day3.pre_challenge",
		"context": {"kind": "solo", "day": 3, "schedule_entry_id": "entry.sylvia.day3",
			"participants": ["sylvia"]}, "completion_transaction_id": "retired", "completion_transaction_provenance": {}}
