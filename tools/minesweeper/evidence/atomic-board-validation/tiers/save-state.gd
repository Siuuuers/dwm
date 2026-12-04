extends "res://tests/integration/scene_desktop_first_reveal_child.gd"

func test_cross_version_flagged_board() -> void:
	var tier:=OS.get_environment("BOARD_TIER")
	var width:=16 if tier=="intermediate" else 22
	if OS.get_environment("BOARD_STEP")=="create":
		if not _start_services():return
		var audio:Node=get_node("/root/AudioManager")
		var started:Dictionary=saves.start_scene_new_run("target_a",{"route_id":"scene","content_version":1,"audio_context":audio.get_semantic_audio_context()})
		assert_eq(started.get("code"),&"scene_activation_pending")
		if not await _await_ready() or not await _line_ready():return
		var port:RefCounted=_desktop_port()
		if port==null:return
		var before:Dictionary=game.capture_run_snapshot_input()
		var view:Dictionary=port.pull("beginner")
		if not _ok(view):return
		view=port.select_difficulty(tier,view.value.revision)
		if not _ok(view):return
		assert_eq(view.value.width,width)
		view=port.dispatch("reveal",0,view.value.revision)
		if not _ok(view):return
		var flags:=[]
		for c:Dictionary in view.value.cells:
			if not "flag" in c.actions:continue
			view=port.dispatch("flag",c.index,view.value.revision)
			if not _ok(view):return
			flags.append(c.index)
			if flags.size()==6:break
		var live:Dictionary=game.capture_run_snapshot_input()
		assert_eq(flags.size(),6)
		assert_eq(live.desktop.board.board.board.flagged_indices,flags)
		assert_eq(live.desktop.board.board.spec.difficulty_id,tier)
		assert_eq(live.gameplay.minesweeper_rounds_left,before.gameplay.minesweeper_rounds_left-1)
		var reading:Dictionary=bridge.capture_reading_checkpoint(false)
		if not _ok(reading) or not _save_live_slot(1):return
		var saved:Dictionary=CanonicalJsonWriter.normalize_engine_values(live,true)
		assert_true(_write_json(PROOF,{"board":saved.desktop.board.board,"revision":saved.desktop.board.revision,"gameplay":saved.gameplay,"file_hashes":_file_hashes(),"profile":profile.get_profile_snapshot(),"entry_id":reading.value.reading_session.entry_id,"pid":OS.get_process_id()}))
		print("FLAG_SAVE ",tier," ",JSON.stringify(flags))
	else:
		var decoded:Dictionary=PARSER.parse_object(FileAccess.get_file_as_string(PROOF))
		if not _ok(decoded):return
		var witness:Dictionary=decoded.value
		assert_ne(OS.get_process_id(),witness.pid)
		_same_files(witness.file_hashes)
		if not _start_services():return
		var backup:RefCounted=preload("res://scripts/application/backup/BackupPresentationPort.gd").new()
		if not _ok(backup.configure(saves,"title")):return
		var prepared:Dictionary=backup.prepare_action("load","slot:1")
		if not _ok(prepared):return
		var loaded:Dictionary=backup.commit_action(prepared.value.token)
		assert_eq(loaded.get("code"),&"scene_activation_pending")
		if not await _await_ready() or not await _line_ready():return
		var current:Dictionary=CanonicalJsonWriter.normalize_engine_values(game.capture_run_snapshot_input(),true)
		assert_eq(current.desktop.board.board,witness.board)
		assert_eq(current.desktop.board.revision,witness.revision)
		assert_eq(current.desktop.board.command_receipts,{})
		assert_eq(current.gameplay,witness.gameplay)
		assert_eq(profile.get_profile_snapshot(),witness.profile)
		var reading:Dictionary=bridge.capture_reading_checkpoint(false)
		if not _ok(reading):return
		assert_eq(reading.value.reading_session.entry_id,witness.entry_id)
		var port:RefCounted=_desktop_port()
		if port==null:return
		var view:Dictionary=port.pull(tier)
		if not _ok(view):return
		assert_eq(view.value.width,width)
		var flags:Array=current.desktop.board.board.board.flagged_indices
		assert_eq(flags.size(),6)
		for index:int in flags:assert_eq(view.value.cells[index].mark,"flag")
		_same_files(witness.file_hashes)
		print("FLAG_LOAD ",tier," ",JSON.stringify(flags))
