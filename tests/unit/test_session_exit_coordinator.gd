extends GutTest
const EXIT := preload("res://scripts/application/desktop/SessionExitCoordinator.gd")
const GATE := preload("res://scripts/application/transaction/ApplicationMutationGate.gd")

class RunOwner extends RefCounted:
	var gate: Object
	var handle := {"active": true, "generation": 1, "run_id": "run-exit", "owner_id": 12}
	var retire_calls := 0
	func capture_live_session() -> Dictionary: return {"ok": true, "value": handle.duplicate(true)}
	func validate_live_session(expected: Dictionary) -> Dictionary:
		return {"ok": expected == handle and handle.active and gate.guard_external(&"exit").ok}
	func retire_live_session(expected: Dictionary) -> Dictionary:
		if not gate.is_internal_owner_active(&"session_abandonment") or expected != handle: return {"ok": false}
		retire_calls += 1
		handle.active = false
		handle.generation += 1
		return {"ok": true}

class Router extends RefCounted:
	var gate: Object
	var preparations := 0
	var publications := 0
	var fail_preparation := false
	var fail_publication_once := false
	func prepare_return_to_title() -> Dictionary:
		preparations += 1
		return {"ok": not fail_preparation, "value": {"token": "prepared-menu"}}
	func validate_prepared_return_to_title(token: String) -> Dictionary:
		return {"ok": token == "prepared-menu" and gate.is_internal_owner_active(&"session_abandonment")}
	func cancel_prepared_return_to_title(_token: String) -> Dictionary: return {"ok": true}
	func publish_prepared_return_to_title(token: String) -> Dictionary:
		publications += 1
		if fail_publication_once:
			fail_publication_once = false
			return {"ok": false, "code": &"fixture_route_failed"}
		return validate_prepared_return_to_title(token)

func _fixture() -> Dictionary:
	var gate := GATE.new()
	var run := RunOwner.new()
	run.gate = gate
	var router := Router.new()
	router.gate = gate
	var exit := EXIT.new()
	assert_true(exit.configure(run, router, gate).ok)
	return {"run": run, "gate": gate, "router": router, "exit": exit}

func test_exit_retires_without_save_dependencies() -> void:
	var f := _fixture()
	assert_true(f.exit.return_to_title().ok)
	assert_eq(f.run.retire_calls, 1)
	assert_eq(f.router.publications, 1)
	assert_false(f.gate.is_active())
	assert_false(f.run.handle.active)

func test_failed_route_preparation_keeps_live_run_then_retry_is_safe() -> void:
	var f := _fixture()
	f.router.fail_preparation = true
	assert_false(f.exit.return_to_title().ok)
	assert_true(f.run.handle.active)
	assert_eq(f.run.retire_calls, 0)
	assert_eq(f.router.publications, 0)
	assert_false(f.gate.is_active())
	f.router.fail_preparation = false
	assert_true(f.exit.return_to_title().ok)
	assert_eq(f.run.retire_calls, 1)

func test_post_retirement_route_failure_keeps_custody_and_retry_does_not_repeat_retirement() -> void:
	var f := _fixture()
	f.router.fail_publication_once = true
	assert_false(f.exit.return_to_title().ok)
	assert_true(f.gate.is_internal_owner_active(&"session_abandonment"))
	assert_false(f.run.handle.active)
	assert_true(f.exit.return_to_title().ok)
	assert_eq(f.run.retire_calls, 1)
	assert_false(f.gate.is_active())

func test_stale_exit_view_and_foreign_custody_do_not_prepare_or_save() -> void:
	var f := _fixture()
	f.run.handle.generation += 1
	assert_false(f.exit.return_to_title().ok)
	assert_eq(f.router.preparations, 0)
	f = _fixture()
	assert_true(f.gate.acquire(&"restore").ok)
	assert_false(f.exit.return_to_title().ok)
	assert_eq(f.router.preparations, 0)


func test_paused_custody_cleanup_failure_stays_forward_only_before_title_publication() -> void:
	var f := _fixture()
	var calls := [0]
	var run: RunOwner = f.run
	assert_true(f.exit.configure_retirement(func() -> Dictionary:
		calls[0] += 1
		assert_false(run.handle.active)
		assert_true(run.gate.is_internal_owner_active(&"session_abandonment"))
		return {"ok": calls[0] > 1}).ok)
	assert_eq(f.exit.return_to_title().get("code"), &"exit_route_retry_required")
	assert_eq(f.router.publications, 0)
	assert_true(f.gate.is_active())
	assert_true(f.exit.return_to_title().ok)
	assert_eq(f.run.retire_calls, 1)
	assert_eq(f.router.publications, 1)
	assert_eq(calls[0], 2)
	var coordinator := weakref(f.exit) as WeakRef
	f = {}
	assert_null(coordinator.get_ref())
