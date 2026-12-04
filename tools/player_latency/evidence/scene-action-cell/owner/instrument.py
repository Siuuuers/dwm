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
import re
p=Path('scripts/application/run/DatingPhysicalOwner.gd')
s=p.read_text(encoding='utf-8')
names=['_pull_scene',('_project_validated_board' if 'func _project_validated_board(' in s else '_project_board'),'_valid_record','_scene_checkpoint','_store_scene_record','_board_action']
s+='\nstatic var trace_count := [0,0,0,0,0,0]\nstatic var trace_time := [0,0,0,0,0,0]\n'
for i,name in enumerate(names):
    match=re.search(r'^func '+name+r'\(([^)]*)\) -> (\w+):$',s,re.M)
    assert match,name
    args=', '.join(part.split(':',1)[0].strip() for part in match[1].split(',') if part.strip())
    prefix=match[0]+f'\n\tvar begin := Time.get_ticks_usec()\n\tvar result: {match[2]} = _trace{name}({args})\n\ttrace_count[{i}] += 1\n\ttrace_time[{i}] += Time.get_ticks_usec()-begin\n\treturn result\n\n'
    s=s[:match.start()]+prefix+s[match.start():].replace('func '+name+'(', 'func _trace'+name+'(',1)
p.write_text(s,encoding='utf-8')
p=Path('tests/integration/scene_computer_child.gd')
s=p.read_text(encoding='utf-8').replace('var timed := pressed and has_meta("bench_cell")','''var owner := preload("res://scripts/application/run/DatingPhysicalOwner.gd")
		var timed := pressed and has_meta("bench_cell")
		if timed:
			owner.trace_count.fill(0)
			owner.trace_time.fill(0)''').replace('if timed: print("SCENE_PRESS "', 'if timed: print("OWNER_COST ",cell_index," ",JSON.stringify([owner.trace_count,owner.trace_time]))\n\t\tif timed: print("SCENE_PRESS "')
p.write_text(s,encoding='utf-8')
p=Path('scripts/domain/minesweeper/MinesweeperBoardSchema.gd')
s=p.read_text(encoding='utf-8')
signature='static func check_board(board: Dictionary) -> Dictionary:'
assert s.count(signature)==1
s=s.replace(signature,'''static var bench_checks := 0
static var bench_us := 0

static func check_board(board: Dictionary) -> Dictionary:
	var begin := Time.get_ticks_usec()
	var result := _bench_check_board(board)
	bench_checks += 1
	bench_us += Time.get_ticks_usec()-begin
	return result

static func _bench_check_board(board: Dictionary) -> Dictionary:''');p.write_text(s,encoding='utf-8')
p=Path('tests/integration/scene_computer_child.gd');s=p.read_text(encoding='utf-8')
s=s.replace('var owner := preload','var schema := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")\n\t\tvar owner := preload').replace('owner.trace_count.fill(0)','schema.bench_checks = 0\n\t\t\tschema.bench_us = 0\n\t\t\towner.trace_count.fill(0)').replace('if timed: print("OWNER_COST "', 'if timed: print("BOARD_CHECK ", cell_index," ",schema.bench_checks," ",schema.bench_us)\n\t\tif timed: print("OWNER_COST "');p.write_text(s,encoding='utf-8')
p=Path('scripts/application/run/DatingPhysicalOwner.gd')
s=p.read_text(encoding='utf-8')
tag='var result: Dictionary = _trace_project_validated_board(board)'
assert tag in s
s=s.replace(tag,tag+'\n\ttrace_cells_built += result.cells.size()')
s=s.replace('func _project_shell() -> Dictionary:', '''static var trace_cells_built := 0

func _project_shell() -> Dictionary:
	var result := _bench_project_shell()
	trace_cells_built += result.cells.size()
	return result

func _bench_project_shell() -> Dictionary:''')
p.write_text(s,encoding='utf-8')
p=Path('tests/integration/scene_computer_child.gd')
s=p.read_text(encoding='utf-8').replace('owner.trace_count.fill(0)','owner.trace_cells_built = 0\n\t\t\towner.trace_count.fill(0)').replace('if timed: print("BOARD_CHECK "', 'if timed: print("CELLS_BUILT ",cell_index," ",owner.trace_cells_built)\n\t\tif timed: print("BOARD_CHECK "')
p.write_text(s,encoding='utf-8')
