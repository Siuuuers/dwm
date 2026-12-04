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
p=Path('tests/integration/scene_computer_child.gd');s=p.read_text()
s=s.replace('var timed := not pressed and has_meta("round_action")','var timed := has_meta("round_action")')
s=s.replace('var offsets: Array = get_meta("round_action")','var offsets: Array = get_meta("round_action")\n\t\t\toffsets = offsets + [int(pressed)]\n\t\t\tvar draws_before: int = preload("res://scripts/ui/minesweeper/MinesweeperCell.gd").draws\n\t\t\tvar presents_before: int = preload("res://scripts/ui/minesweeper/MinesweeperCell.gd").presents')
s=s.replace('Time.get_ticks_usec() - begin_us), CONNECT_ONE_SHOT)','Time.get_ticks_usec() - begin_us, " ", preload("res://scripts/ui/minesweeper/MinesweeperCell.gd").draws - draws_before, " ", preload("res://scripts/ui/minesweeper/MinesweeperCell.gd").presents - presents_before), CONNECT_ONE_SHOT)')
s=s.replace('JSON.stringify(get_meta("round_action"))','JSON.stringify(get_meta("round_action") + [int(pressed)])')
p.write_text(s)
p=Path('scripts/ui/minesweeper/MinesweeperCell.gd');s=p.read_text().replace('func _draw() -> void:', 'static var draws := 0\nstatic var presents := 0\n\nfunc _draw() -> void:\n\tdraws += 1').replace('func present(cell: Dictionary) -> bool:', 'func present(cell: Dictionary) -> bool:\n\tpresents += 1');p.write_text(s)
p=Path('scripts/ui/minesweeper/MinesweeperPanel.gd');s=p.read_text().replace('_receive(_port.call("dispatch",String(action),index,revision))','var start := Time.get_ticks_usec()\n\tvar response: Variant = _port.call("dispatch",String(action),index,revision)\n\tvar returned := Time.get_ticks_usec()\n\t_receive(response)\n\tprint("GRID_COST ", revision, " ", returned - start, " ", Time.get_ticks_usec() - returned)')
p.write_text(s)
