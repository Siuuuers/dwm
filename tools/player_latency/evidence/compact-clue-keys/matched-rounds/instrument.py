from pathlib import Path
p=Path('tests/integration/scene_ordinary_day_child.gd');s=p.read_text();at='\t\tawait _click(panel.worksheet.grid.cell_nodes[next])'
assert s.count(at)==1
s=s.replace(at,'''		set_meta("round_action", [ordinal, step, next])
		if step == 0:
			print("ROUND_LAYOUT ", ordinal, " ", JSON.stringify(board.mine_indices).sha256_text())
'''+at+'''
		remove_meta("round_action")''')
p.write_text(s)
p=Path('tests/integration/scene_computer_child.gd');s=p.read_text();at='\t\tget_viewport().push_input(event, true)\n\t\tawait get_tree().process_frame'
assert s.count(at)==1
s=s.replace(at,'''		var timed := not pressed and has_meta("round_action")
		var begin_us := Time.get_ticks_usec() if timed else 0
		if timed:
			var offsets: Array = get_meta("round_action")
			RenderingServer.frame_post_draw.connect(func():
				print("ROUND_DRAW ", JSON.stringify(offsets), " ", Time.get_ticks_usec() - begin_us), CONNECT_ONE_SHOT)
		get_viewport().push_input(event, true)
		if timed:
			print("ROUND_DISPATCH ", JSON.stringify(get_meta("round_action")), " ", Time.get_ticks_usec() - begin_us)
		await get_tree().process_frame''')
p.write_text(s)
