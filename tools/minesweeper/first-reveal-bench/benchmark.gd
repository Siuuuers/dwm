extends "res://tests/unit/test_desktop_board_state.gd"

func test_timed_board_moves() -> void:
	for tier: Array in [["beginner",8,10],["intermediate",16,40],["expert",22,99]]:
		for atomic: bool in [true,false]:
			var fixture := _scene_fixture()
			var spec: Dictionary = fixture.input.spec
			spec.difficulty_id = tier[0]
			spec.width = tier[1]
			spec.height = tier[1]
			spec.base_mine_count = tier[2]
			spec.requested_mine_count = tier[2]
			var layout := _layout_for(spec)
			fixture.materialized = {"layout":layout,"board":REDUCER.first_reveal(layout,0).value.board}
			var live := _scene_start(fixture)
			if live.is_empty(): return
			var elapsed := 0
			var index: int = spec.width * spec.height - 1
			for i in 34:
				var flagged := i%2==0
				var tx := "mark-"+str(i)
				var next: Dictionary = REDUCER.set_flag(live.board.board,index,flagged,tx)
				assert_true(next.ok)
				if not next.ok: return
				var input := {"transaction_id":tx,"request_fingerprint":tx,"identity":live.identity,
					"expected_revision":live.revision,"kind":&"set_flag","cell_index":index,"flagged":flagged}
				var reply: Dictionary
				var start := Time.get_ticks_usec()
				if atomic:
					reply = fixture.state.apply_board_command(input,next.value.board,true)
				else:
					var prepared: Dictionary = fixture.state.prepare_board_command(input,next.value.board)
					reply = fixture.state.commit(prepared.value.candidate) if prepared.ok else prepared
				var duration := Time.get_ticks_usec()-start
				if i>=2: elapsed+=duration
				assert_true(reply.ok,str(reply))
				if not reply.ok: return
				live = fixture.state.read_state()
				assert_eq(live.revision,i+2)
				assert_eq(live.board.board.flagged_indices,[index] if flagged else [])
				assert_true(live.round_paid)
			print("MOVES ",JSON.stringify([tier[0],atomic,elapsed,32,JSON.stringify(live.board.board,"",true).sha256_text(),live.command_receipts.size()]))
