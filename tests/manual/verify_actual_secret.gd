extends "res://tests/integration/scene_same_day_supportz_child.gd"

func test_reopen_purchase_slot() -> void:
	var parsed: Dictionary = PARSER.parse_object(FileAccess.get_file_as_string("user://actual-buy.json"))
	if not _ok(parsed): return
	var proof: Dictionary = parsed.value
	assert_ne(OS.get_process_id(),proof.pid)
	assert_eq(FileAccess.get_sha256("user://saves/slot_2.json"),proof.sha)
	if not _start_services(): return
	var backup: RefCounted = preload("res://scripts/application/backup/BackupPresentationPort.gd").new()
	if not _ok(backup.configure(saves,"title")): return
	var prepared: Dictionary = backup.prepare_action("load","slot:2")
	if not _ok(prepared): return
	var loaded: Dictionary = backup.commit_action(prepared.value.token)
	assert_eq(loaded.get("code"),&"scene_activation_pending")
	if not await _await_ready(): return
	if not await _wait_line("scene.test.b","line.scene.test.b.one"): return
	var run: Dictionary = CanonicalJsonWriter.normalize_engine_values(game.capture_run_snapshot_input(),true)
	assert_eq(run.gameplay,proof.snapshot.gameplay)
	assert_eq(run.desktop.consequence.shop_ledger,proof.snapshot.desktop.consequence.shop_ledger)
	assert_eq(run.desktop.board.board,proof.snapshot.desktop.board.board)
	assert_eq(run.desktop.consequence.shop_ledger.supportz_branch_purchase_count,1)
	assert_eq(game.minesweeper_round_floor,-1)
	assert_eq(game.minesweeper_app_rounds_finished_today,2)
	var shell: Control = await _open_apps(get_tree().current_scene)
	if shell == null or not await _launch_app(shell,&"shop"): return
	var shop: Control = shell._cached_app_windows[&"shop"]
	assert_false(shop._supportz_button.is_visible_in_tree())
	assert_eq(FileAccess.get_sha256("user://saves/slot_2.json"),proof.sha)
