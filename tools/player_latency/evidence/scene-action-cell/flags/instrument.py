from pathlib import Path
p=Path('scripts/ui/SceneChallengePanel.gd')
s=p.read_text(encoding='utf-8').replace('func refresh() -> bool:\n','func refresh() -> bool:\n\tvar start := Time.get_ticks_usec()\n').replace('if _host != value.host:', 'var was_changed: bool = _host != value.host\n\tvar validated := Time.get_ticks_usec()\n\tif _host != value.host:').replace('if not worksheet.grid.can_present','if not worksheet.grid.can_present')
s=s.replace('if not value is Dictionary or value.get("host")','var pulled := Time.get_ticks_usec()\n\tif not value is Dictionary or value.get("host")')
s=s.replace('public_view = value','var installed := Time.get_ticks_usec()\n\tpublic_view = value')
s=s.replace('presentation_changed.emit()','presentation_changed.emit()\n\tprint("SCENE_REFRESH ",JSON.stringify([value.phase,value.board.revision,was_changed,value.board.is_read_only(),pulled-start,validated-pulled,installed-validated,Time.get_ticks_usec()-start]))')
p.write_text(s,encoding='utf-8')
p=Path('tests/integration/scene_completion_child.gd');s=p.read_text(encoding='utf-8')
for idx in ('323','safe'):
 old=f'await _click(panel.worksheet.grid.cell_nodes[{idx}])';pad='\t' if idx=='323' else '\t\t'
 new=f'set_meta("bench_cell", {idx})\n'+pad+old+'\n'+pad+'remove_meta("bench_cell")'
 s=s.replace(old,new)
p.write_text(s,encoding='utf-8')
p=Path('tests/integration/scene_computer_child.gd');s=p.read_text(encoding='utf-8')
old='\t\tget_viewport().push_input(event, true)\n\t\tawait get_tree().process_frame'
assert s.count(old)==1
s=s.replace(old,'''		var timed := pressed and has_meta("bench_cell")
		var cell_index := int(get_meta("bench_cell",-1))
		var begin := Time.get_ticks_usec()
		if timed:
			RenderingServer.frame_post_draw.connect(func(): print("SCENE_DRAW ",cell_index," ",Time.get_ticks_usec()-begin), CONNECT_ONE_SHOT)
		get_viewport().push_input(event, true)
		if timed: print("SCENE_PRESS ",cell_index," ",Time.get_ticks_usec()-begin)
		await get_tree().process_frame''');p.write_text(s,encoding='utf-8')
p=Path('tests/integration/scene_completion_child.gd')
s=p.read_text(encoding='utf-8')
for pad in ['\t\t','\t']:
 old='\n'+pad+'remove_meta("bench_cell")'
 s=s.replace(old,old+'\n'+pad+'_record_click_state(panel)')
s+='''
func _record_click_state(panel: Control) -> void:
	if not _terminal_record.is_empty():
		print("SCENE_STATE terminal ", JSON.stringify(_terminal_record.board,"",true).sha256_text())
		return
	var grid: Control = panel.worksheet.grid
	var labels := []
	for node: Control in grid.cell_nodes:
		labels.append([node.accessibility_name,node.focused,node.hovered,node.pressed])
	print("SCENE_STATE active ",JSON.stringify([panel.public_view,grid.focused_index,grid.accessibility_name,labels],"",true).sha256_text())
'''
p.write_text(s,encoding='utf-8')
p=Path('tests/integration/scene_completion_child.gd')
s=p.read_text(encoding='utf-8');key='\tfor step: int in 324:'
assert s.count(key)==1
s=s.replace(key,'''	var chosen: Array[int] = []
	for cell: Dictionary in panel.public_view.board.cells:
		if "flag" in cell.actions: chosen.append(cell.index)
		if chosen.size() == 6: break
	assert_eq(chosen.size(), 6)
	for mark_cell: int in chosen:
		assert_true(panel.worksheet.grid.focus_cell(mark_cell))
		await get_tree().process_frame
		for marking: bool in [true, false]:
			var previous_revision: int = panel.public_view.board.revision
			print("MARK_INPUT ", "flag" if marking else "unflag", " ",mark_cell)
			set_meta("bench_mark", true)
			set_meta("bench_cell", mark_cell)
			await _click(panel.worksheet.grid.cell_nodes[mark_cell])
			remove_meta("bench_cell")
			remove_meta("bench_mark")
			assert_eq(panel.public_view.board.revision, previous_revision + 1)
			assert_eq(panel.public_view.board.cells[mark_cell].mark, "flag" if marking else "none")
			_record_click_state(panel)
'''+key)
p.write_text(s,encoding='utf-8')
p=Path('tests/integration/scene_computer_child.gd');s=p.read_text(encoding='utf-8')
a=s.index('func _click(control:');b=s.index('func _keyboard',a);block=s[a:b].replace('for pressed: bool in [true, false]:','var mask := MOUSE_BUTTON_MASK_RIGHT if has_meta("bench_mark") else MOUSE_BUTTON_MASK_LEFT\n\tfor pressed: bool in [true, false]:').replace('else MOUSE_BUTTON_MASK_LEFT\n\t\tget_viewport()', 'else mask\n\t\tget_viewport()').replace('event.button_index = MOUSE_BUTTON_LEFT','event.button_index = MOUSE_BUTTON_RIGHT if has_meta("bench_mark") else MOUSE_BUTTON_LEFT').replace('event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0','event.button_mask = mask if pressed else 0')
s=s[:a]+block+s[b:];p.write_text(s,encoding='utf-8')
