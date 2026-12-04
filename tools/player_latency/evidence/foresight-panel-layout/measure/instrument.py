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
p=Path('tests/integration/scene_computer_child.gd');s=p.read_text().replace('var timed := not pressed and has_meta("round_action")','var timed := has_meta("round_action")').replace('var offsets: Array = get_meta("round_action")','var offsets: Array = get_meta("round_action") + [int(pressed)]').replace('JSON.stringify(get_meta("round_action"))','JSON.stringify(get_meta("round_action") + [int(pressed)])');p.write_text(s)
p=Path('tests/integration/scene_ordinary_day_child.gd');s=p.read_text().replace('remove_meta("round_action")','''remove_meta("round_action")
		var grid: Control = panel.worksheet.grid
		var names: Array = []
		for node: Control in grid.cell_nodes:
			names.append([node.accessibility_name, node.focused, node.hovered, node.pressed])
		print("ROUND_STATE ", ordinal, " ", step, " ", JSON.stringify([panel.public_view, grid.focused_index, grid.accessibility_name, names], "", true).sha256_text())
		if step % 20 == 0:
			var image: Image = get_viewport().get_texture().get_image()
			var cell: Control = grid.cell_nodes[next]
			var xform := cell.get_global_transform_with_canvas()
			var box := Rect2i(xform * Rect2(Vector2.ZERO, cell.size)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
			if box.has_area():
				var pixels: Image = image.get_region(box)
				print("ROUND_PIXELS ", ordinal, " ", step, " ", box, " ", pixels.get_data().hex_encode().sha256_text())''');p.write_text(s)
