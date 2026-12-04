extends "res://tests/integration/scene_ordinary_day_child.gd"
## Two actual rendered rounds, a selected same-day Save, then a fresh-process
## settled-board Load and Supportz purchase. No day transition or ledger injection.
const SAME_DAY_PROOF := "user://same-day-supportz-proof.json"
const BOARD_STATE := preload("res://scripts/domain/minesweeper/DesktopBoardState.gd")

func _install_content_registration() -> Dictionary:
	# Same-day behavior needs no daily-renewal metadata or abandonment policy.
	return CONTENT.new()._install_registration()

func test_buy_after_same_day_load() -> void:
	assert_ne(DisplayServer.get_name(), "headless")
	if DisplayServer.get_name() == "headless": return
	var parsed: Dictionary = PARSER.parse_object(FileAccess.get_file_as_string(SAME_DAY_PROOF))
	if not _ok(parsed): return
	var proof: Dictionary = parsed.value
	assert_ne(OS.get_process_id(), proof.process_id)
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), proof.slot_sha256)
	if not _start_services(): return
	var backup: RefCounted = preload("res://scripts/application/backup/BackupPresentationPort.gd").new()
	if not _ok(backup.configure(saves, "title")): return
	var prepared: Dictionary = backup.prepare_action("load", "slot:1")
	if not _ok(prepared): return
	var loaded: Dictionary = backup.commit_action(prepared.value.token)
	assert_eq(loaded.get("code"), &"scene_activation_pending", str(loaded))
	if loaded.get("code") != &"scene_activation_pending" or not await _await_ready(): return
	if not await _wait_line("scene.test.b", "line.scene.test.b.one"): return
	var restored: Dictionary = CanonicalJsonWriter.normalize_engine_values(game.capture_run_snapshot_input(), true)
	assert_eq(restored.gameplay, proof.run.gameplay, "Load preserves rewards and daily completion count")
	assert_true(restored.command_receipts.is_empty(), "Load starts a fresh command session")
	assert_eq(restored.desktop.consequence.shop_ledger, proof.run.desktop.consequence.shop_ledger,
		"same authored day retains eligibility and saved identity")
	assert_eq(restored.desktop.board.board, proof.run.desktop.board.board, "settled layout and frozen spec survive")
	assert_true(restored.desktop.board.command_receipts.is_empty(), "Load starts a fresh live board command session")
	assert_false(proof.run.desktop.board.has("terminal_receipts"))
	assert_false(restored.desktop.board.has("terminal_receipts"), "Load does not recreate retired terminal history")
	assert_true(restored.desktop.board.settled_inspection)
	assert_eq(restored.desktop.board.identity.branch_id, proof.run.desktop.board.identity.branch_id)
	assert_true(bootstrap._desktop_board_state.has_settled_inspection())
	var player_reading: Dictionary = preload("res://scripts/narrative/SoloReadingSession.gd").project_player_checkpoint(proof.reading)
	if not _ok(player_reading): return
	var expected_reading: Dictionary = preload("res://scripts/narrative/SoloReadingSession.gd").expand_player_checkpoint(player_reading.value)
	if not _ok(expected_reading): return
	assert_eq(bridge.capture_reading_checkpoint(false).value, expected_reading.value,
		"Load restores the current reading state without saved traversal history")
	var disk: Dictionary = saves._storage.read_text("autosave.json")
	var owner: Object = bootstrap._retained_minesweeper_round_coordinator_app
	var board: Dictionary = bootstrap._desktop_board_state.read_state()
	var request := {"expected_identity": board.identity.duplicate(), "expected_revision": int(board.revision)}
	for revision: int in [board.revision, board.revision - 1]:
		request.expected_revision = revision
		var retried: Dictionary = owner.complete_round(request)
		if not _ok(retried): return
		assert_true(retried.get("already_applied", false), "restored settled board prevents another reward")
	request.expected_revision = board.revision - 2
	assert_eq(owner.complete_round(request).get("code"), &"scene_round_source_changed")
	request.expected_revision = board.revision
	request.expected_identity.app_round_ordinal -= 1
	assert_eq(owner.complete_round(request).get("code"), &"scene_round_source_changed", "earlier board cannot settle")
	assert_eq(CanonicalJsonWriter.normalize_engine_values(game.capture_run_snapshot_input(), true), restored)
	assert_eq(saves._storage.read_text("autosave.json"), disk)
	var host: Control = get_tree().current_scene
	var shell: Control = await _open_apps(host)
	if shell == null or not await _launch_app(shell, &"minesweeper"): return
	var panel: Control = shell._cached_app_windows[&"minesweeper"].panel
	assert_true(panel.public_view.settled)
	await _screenshot("same-day-fresh-load-settled-board")
	if not await _launch_app(shell, &"shop"): return
	var shop: Control = shell._cached_app_windows[&"shop"]
	await _show_supportz_page(shell, shop)
	assert_true(shop._supportz_button.is_visible_in_tree(), "same-day completed rounds remain eligible after Load")
	assert_false(shop._supportz_button.disabled)
	await _screenshot("same-day-fresh-load-supportz-eligible")
	var before_money: int = game.money
	await _measure_click(shop._supportz_button,"open")
	assert_not_null(shop._supportz_confirmation)
	if shop._supportz_confirmation == null: return
	var reading_before: Dictionary = bridge.capture_reading_checkpoint(false).value.duplicate(true)
	var sheet: Control = shop._supportz_confirmation
	var root_store: Object = bootstrap._desktop_issuer_root_store
	var storage: Object = root_store._storage
	var gate: Object = game._mutation_gate
	var previous_hook: Callable = storage._before_write
	var original_issuer := FileAccess.get_sha256("user://desktop-issuer-root.json")
	var original_state: Dictionary = game.capture_run_snapshot_input().duplicate(true)
	storage._before_write = func() -> Dictionary: return {"ok": false, "code": &"test_storage_unavailable"}
	await _measure_click(sheet.confirm_button, "issuer_refusal")
	storage._before_write = previous_hook
	assert_false(shop._provider.has_pending_purchase())
	assert_eq(game.capture_run_snapshot_input(), original_state)
	assert_eq(FileAccess.get_sha256("user://desktop-issuer-root.json"), original_issuer)
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), proof.slot_sha256)
	assert_true(sheet.cancel_button.is_visible_in_tree())
	assert_false(sheet.cancel_button.disabled)
	assert_eq(sheet.confirm_button.accessibility_description, sheet._price_body.text)
	assert_eq(sheet._price_body.text, "$45\n\nUnavailable")
	assert_eq(get_viewport().gui_get_focus_owner(), sheet.confirm_button)
	await _measure_click(sheet.cancel_button, "cancel_refusal")
	assert_false(is_instance_valid(shop._supportz_confirmation))
	await _measure_click(shop._supportz_button, "reopen")
	sheet = shop._supportz_confirmation
	var held := {}
	storage._before_write = func() -> Dictionary:
		if previous_hook.is_valid():
			var admitted: Variant = previous_hook.call()
			if admitted is Dictionary and not admitted.get("ok", false): return admitted
		var locked: Dictionary = gate.acquire(&"causal_transaction")
		held.merge(locked, true)
		return locked
	await _measure_click(sheet.confirm_button, "retained_refusal")
	storage._before_write = previous_hook
	if not _ok(held): return
	var retained: bool = shop._provider.has_pending_purchase()
	assert_true(retained)
	if not retained: return
	var pending_id: String = shop._provider._pending_purchase.issuer_receipt.token
	var issued_hash := FileAccess.get_sha256("user://desktop-issuer-root.json")
	assert_ne(issued_hash, original_issuer)
	assert_eq(game.capture_run_snapshot_input(), original_state)
	assert_eq(saves._storage.read_text("autosave.json"), disk)
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), proof.slot_sha256)
	assert_false(sheet.cancel_button.is_visible_in_tree())
	assert_true(sheet.cancel_button.disabled)
	assert_eq(sheet._price_body.text, "$45\n\nUnable to finish saving. Try again.")
	assert_eq(sheet.confirm_button.accessibility_description, sheet._price_body.text)
	assert_eq(get_viewport().gui_get_focus_owner(), sheet.confirm_button)
	await _measure_click(sheet.confirm_button, "still_busy")
	assert_eq(shop._provider._pending_purchase.issuer_receipt.token, pending_id)
	assert_eq(game.capture_run_snapshot_input(), original_state)
	assert_eq(FileAccess.get_sha256("user://desktop-issuer-root.json"), issued_hash)
	if not _ok(gate.release(&"causal_transaction", held.value.token)): return
	await _measure_click(sheet.confirm_button, "retry")
	assert_false(shop._provider.has_pending_purchase())
	assert_true(game.capture_run_snapshot_input().command_receipts.has(pending_id))
	assert_eq(FileAccess.get_sha256("user://desktop-issuer-root.json"), issued_hash)
	assert_eq(game.money, before_money - 45)
	assert_eq(game.minesweeper_round_floor, -1)
	assert_eq(game.minesweeper_app_rounds_finished_today, 2, "purchase cannot replay completion")
	assert_eq(_shop_receipts().size(), 1)
	assert_false(shop._supportz_button.is_visible_in_tree())
	var after: Dictionary = game.capture_run_snapshot_input()
	assert_eq(after.desktop.consequence.shop_ledger.supportz_branch_purchase_count, 1)
	assert_eq(after.desktop.consequence.shop_ledger.supportz_last_purchase_causal_day_instance, after.lifecycle.causal_day_instance)
	assert_eq(after.gameplay.minesweeper_app_rounds_finished_today, 2)
	await _screenshot("same-day-fresh-load-supportz-purchased")
	_write_json("res://.godot/ci/same-day-supportz-load-proof.json", {"process_id": OS.get_process_id(),
		"creator_process_id": proof.process_id, "run": after, "reading": bridge.capture_reading_checkpoint(false).value})

	assert_eq(bridge.capture_reading_checkpoint(false).value,reading_before)
	await _click(_controls(host,"CheckComputer"))
	assert_false(host.is_computer_open())
	var save_start := Time.get_ticks_usec()
	if not await _save_slot(2): return
	print("ACTUAL_SAVE ",Time.get_ticks_usec()-save_start)
	var committed: Dictionary = PARSER.parse_object(FileAccess.get_file_as_string("user://saves/slot_2.json"))
	if not _ok(committed): return
	var snap: Dictionary = committed.value.current_snapshot.snapshot
	assert_eq(snap.gameplay,after.gameplay)
	assert_eq(snap.desktop.consequence.shop_ledger,after.desktop.consequence.shop_ledger)
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), proof.slot_sha256)
	assert_true(_write_json("user://actual-buy.json",{"snapshot":snap,"sha":FileAccess.get_sha256("user://saves/slot_2.json"),"pid":OS.get_process_id()}))

func _measure_click(button: Control, action: String) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size/2.0)
	for pressed: bool in [true,false]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion,true)
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		await RenderingServer.frame_post_draw
		var start := Time.get_ticks_usec()
		get_viewport().push_input(event,true)
		var dispatch := Time.get_ticks_usec()-start
		await RenderingServer.frame_post_draw
		print("ACTUAL_BUY ",JSON.stringify([action,pressed,dispatch,Time.get_ticks_usec()-start]))
	for frame in 3: await get_tree().process_frame
