extends "res://tests/unit/test_save_manager_checkpoint_port.gd"

func test_scene_autosave_latency() -> void:
	var wired := _isolated_wired()
	if wired.is_empty(): return
	var snapshot := _completion_snapshot()
	assert_true(wired.manager._journal.reset(snapshot.run_id).ok)
	for sample in 36:
		snapshot.gameplay["money"] = sample * 13
		var inputs := _checkpoint_inputs(snapshot)
		var lease: Dictionary = wired.gate.acquire(&"causal_transaction")
		assert_true(lease.ok)
		if not lease.ok: return
		var start := Time.get_ticks_usec()
		var prepared: Dictionary = wired.port.prepare(inputs, &"post_result",
			{"kind": &"autosave", "reason": &"automatic"})
		var midpoint := Time.get_ticks_usec()
		var committed: Dictionary = wired.port.commit(prepared.value.candidate) if prepared.ok else {}
		var end := Time.get_ticks_usec()
		assert_true(wired.gate.release(&"causal_transaction", lease.value.token).ok)
		assert_true(prepared.ok)
		if not prepared.ok: return
		assert_true(committed.ok)
		if not committed.ok: return
		var candidate: Dictionary = prepared.value.candidate
		var bytes := _written_autosave(wired)
		var expected := _canonical_text(candidate.autosave_document) + "\n"
		assert_eq(bytes, expected.to_utf8_buffer())
		print("sample=%d prepare_us=%d commit_us=%d total_us=%d bytes=%d sha256=%s" % [
			sample, midpoint - start, end - midpoint, end - start, bytes.size(), expected.sha256_text()])
