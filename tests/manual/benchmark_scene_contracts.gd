extends SceneTree

const ITERATIONS := 20

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if not _measure_contracts():
		push_error("Scene validation failed")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()

func _measure_contracts() -> bool:
	var selected := DialogicEntryManifest.scene_contract_tables()
	if not selected.ok: return false
	var issuer := DesktopIdentityNonceIssuer.new()
	var bundle: Dictionary = selected.bundle
	var receipts := {}
	var identity := {"run_id": "run.01", "branch_id": "branch.02",
		"desktop_timeline_generation": 7, "causal_day_instance": "day.03"}
	var board := {"identity": identity.duplicate()}
	print("fingerprint=", selected.value.fingerprint)
	for sample in ITERATIONS:
		var start := Time.get_ticks_usec()
		for i in 500:
			var checked := SceneEventContract.validate_bundle_structure(bundle)
			if not checked.ok or not is_same(checked.value, selected.value): return false
		var lookup := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 500:
			if not SceneEventContract.validate_selected_scene_receipts(receipts, issuer).ok: return false
		var receipt_time := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 500:
			if not RunSnapshotSchema._validate_scene_board_identity(board, identity).ok: return false
		print("sample=%d bundle_us=%d receipts_us=%d board_us=%d" % [sample, lookup, receipt_time, Time.get_ticks_usec() - start])
	return true
