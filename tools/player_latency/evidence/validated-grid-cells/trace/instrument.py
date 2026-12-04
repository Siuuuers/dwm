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
p=Path('scripts/ui/minesweeper/MinesweeperCell.gd')
s=p.read_text().replace('static func validate(cell: Dictionary) -> bool:', '''static var validation_us := 0
static var validation_count := 0

static func validate(cell: Dictionary) -> bool:
	var started := Time.get_ticks_usec()
	var result := _traced_validate(cell)
	validation_us += Time.get_ticks_usec() - started
	validation_count += 1
	return result

static func _traced_validate(cell: Dictionary) -> bool:''')
p.write_text(s)
p=Path('scripts/ui/minesweeper/MinesweeperPanel.gd')
s=p.read_text()
a=s.index('func present(accepted:');b=s.index('func _valid',a)
body=s[a:b]
body=body.replace('\n\tif not _valid','\n\tvar started := Time.get_ticks_usec()\n\tvar cell_script := preload("res://scripts/ui/minesweeper/MinesweeperCell.gd")\n\tvar prior_count: int = cell_script.validation_count\n\tvar prior_us: int = cell_script.validation_us\n\tif not _valid')
for before,name in [('var measured :=','checked'),('register.present(accepted.register)','composed'),('worksheet.present(accepted.board)','registered'),('public_view = accepted','installed'),('presentation_changed.emit()','available')]:
 body=body.replace('\n\t'+before,'\n\tvar '+name+' := Time.get_ticks_usec()\n\t'+before)
body=body.replace('\n\treturn true','\n\tprint("PANEL_COST ", accepted.board.revision, " ", JSON.stringify([checked-started,composed-checked,registered-composed,installed-registered,available-installed,cell_script.validation_count-prior_count,cell_script.validation_us-prior_us]))\n\treturn true')
p.write_text(s[:a]+body+s[b:])
