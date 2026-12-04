extends "res://tests/integration/scene_first_reveal_connected_child.gd"

func test_live_checkpoint_and_save_cost() -> void:
	if not fixture_ready: return
	if not _ok(await fixture.begin_playable_source()): return
	if not _ok(fixture.dispatch()): return
	if not _ok(fixture.admit_challenge()): return
	if not _ok(fixture.reveal()): return
	var first: Dictionary = fixture.challenge_record()
	var cell := -1
	for i in 324:
		if not first.board.revealed_indices.has(i):
			cell = i
			break
	assert_gte(cell,0)
	if cell < 0: return
	var result := {"cell":cell,"flag":[],"unflag":[],"save":[],"states":[]}
	for n in 14:
		var action := "flag" if n%2==0 else "unflag"
		var revision: int = fixture.panel().value.revision
		var start := Time.get_ticks_usec()
		var changed: Dictionary = fixture.physical.dispatch_scene_panel_action(fixture.challenge_token,action,cell,revision)
		var elapsed := Time.get_ticks_usec()-start
		if not _ok(changed): return
		assert_eq(fixture.files.autosave_writes,0)
		assert_false(fixture.storage.exists("autosave.json"))
		var board: Dictionary = fixture.challenge_record().board
		assert_eq(board.revision,revision+1)
		assert_eq(board.flagged_indices.has(cell),action=="flag")
		result.states.append(JSON.stringify([board.revision,board.revealed_indices,board.flagged_indices],"",true).sha256_text())
		if n>=2: result[action].append(elapsed)
	var expected: Dictionary = fixture.challenge_record().duplicate(true)
	var checkpoint: Dictionary = fixture.bridge.capture_reading_checkpoint(false)
	if not _ok(checkpoint): return
	var input: Dictionary = fixture.game.capture_run_snapshot_input().duplicate()
	input.desktop = input.desktop.merged({"board":input.desktop.board.merged({"command_receipts":{}},true)},true)
	var start := Time.get_ticks_usec()
	var recorded: Dictionary = fixture.manager.record_stable_checkpoint({"snapshot_input":input,"route_id":"scene","active_app_id":null,"audio_context":{},"content_version":1,"dialogic_checkpoint":checkpoint.value},&"manual_save")
	var mid := Time.get_ticks_usec()
	if not _ok(recorded): return
	fixture.manager.bench_validation_enabled = true
	var saved: Dictionary = fixture.manager.autosave_latest()
	fixture.manager.bench_validation_enabled = false
	var end := Time.get_ticks_usec()
	if not _ok(saved): return
	result.save = [mid-start,end-mid]
	result.spans = fixture.manager.bench_validation_spans.duplicate(true)
	assert_eq(fixture.files.autosave_writes,1)
	var doc: Dictionary = fixture.read_autosave()
	if not _ok(doc): return
	if not _ok(SAVE_SCHEMA.validate(doc.value)): return
	assert_eq(doc.value.current_snapshot.snapshot.gameplay.route_context.active_dating_challenge,expected)
	result.bytes = str(fixture.storage.read_text("autosave.json").value).to_utf8_buffer().size()
	if "bench_save_phases" in fixture.manager: result.phases = fixture.manager.bench_save_phases.duplicate()
	result.more = {}
	for locator: String in ["slot_1","quicksave","autosave"]:
		var spans := []
		for rep in 3:
			var tick := Time.get_ticks_usec()
			var reply: Dictionary
			match locator:
				"slot_1": reply = fixture.manager.save_latest_to_slot(1)
				"quicksave": reply = fixture.manager.quick_save_latest()
				_: reply = fixture.manager.autosave_latest()
			var took := Time.get_ticks_usec()-tick
			if not _ok(reply): return
			var contents: Dictionary = fixture.storage.read_text(locator+".json")
			if not _ok(contents): return
			var parsed: Dictionary = PARSER.parse_object(contents.value)
			if not _ok(parsed): return
			if not _ok(SAVE_SCHEMA.validate(parsed.value)): return
			assert_eq(parsed.value.current_snapshot.snapshot.gameplay.route_context.active_dating_challenge,expected)
			spans.append(took)
		result.more[locator] = spans
	print("SAVE_COST ",JSON.stringify(result))
