extends SceneTree

const ITERATIONS := 20

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var passed: bool
	if args.has("--checkpoint"):
		passed = _measure_checkpoint()
	elif args.has("--saved-frame"):
		passed = _measure_saved_frames()
	else:
		passed = _measure_contracts()
	if not passed:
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

func _measure_saved_frames() -> bool:
	var selected := DialogicEntryManifest.scene_contract_tables()
	if not selected.ok: return false
	var snapshots: Array[Dictionary] = []
	var contexts := []
	var invalid := []
	for binding: Dictionary in selected.bundle.audio_catalogue.bindings:
		var frame := {"registration_sha256": selected.value.fingerprint,
			"active_occurrence_id": binding.entry_id, "entry_id": binding.entry_id,
			"notification": {}, "active_challenge": {}, "return_to": null}
		var snapshot := {"scene": frame}
		var audio := RunSnapshotSchema.derive_scene_audio_context(snapshot, selected.bundle)
		if not audio.ok: return false
		snapshots.append(snapshot)
		contexts.append(audio.value)
		invalid.append(frame.merged({"notification": {"unknown": true}}, true))
	var outcomes := {}
	for challenge: Dictionary in selected.bundle.challenges:
		var id: String = challenge.challenge_id
		outcomes[id.sha256_text()] = {"challenge_id": id, "outcome": "won",
			"physical_slot": "scene.challenge." + id.sha256_text()}
	if snapshots.is_empty() or outcomes.is_empty(): return false
	print("entries=%d outcomes=%d audio=%s" % [snapshots.size(), outcomes.size(), JSON.stringify(contexts).sha256_text()])
	for sample in ITERATIONS:
		var start := Time.get_ticks_usec()
		for snapshot: Dictionary in snapshots:
			if not RunSnapshotSchema.derive_scene_audio_context(snapshot, selected.bundle).ok: return false
		var audio_time := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for frame: Dictionary in invalid:
			if RunSnapshotSchema._validate_current_scene_frame(frame, selected.value).get("code") != &"scene_notification_invalid": return false
		var reject_time := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 100:
			if not RunSnapshotSchema._validate_scene_progress({}, outcomes).is_empty(): return false
		print("sample=%d audio_us=%d reject_us=%d progress_us=%d" % [sample, audio_time, reject_time, Time.get_ticks_usec() - start])
	return true

func _measure_checkpoint() -> bool:
	var port := SaveManagerNarrativeCheckpointPort.new()
	var value := {"checkpoint_id": "run:1", "checkpoint_sequence": 1, "route_id": "scene",
		"flags": [true, false], "scene": {"entry_id": "Day1", "notification": {}, "active_challenge": {}}}
	var copy := value.duplicate(true)
	var changed := value.duplicate(true)
	changed.scene.entry_id = "Day6"
	var reference := port._scene_snapshot_reference(value)
	if reference.is_empty(): return false
	print("reference=", reference.snapshot_sha256)
	for sample in ITERATIONS:
		var start := Time.get_ticks_usec()
		for i in 500:
			if not port._same_checkpoint_value(value, copy): return false
		var equal_time := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 500:
			if port._same_checkpoint_value(value, changed): return false
		var changed_time := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 500:
			if port._scene_snapshot_reference(value) != reference: return false
		print("sample=%d equal_us=%d changed_us=%d reference_us=%d" % [sample, equal_time, changed_time, Time.get_ticks_usec() - start])
	return true
