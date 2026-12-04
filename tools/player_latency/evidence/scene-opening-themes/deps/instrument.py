from pathlib import Path
def change(path, old,new):
    p=Path(path);s=p.read_text(encoding='utf-8');assert s.count(old)==1,(p,old);p.write_text(s.replace(old,new),encoding='utf-8')
panel='scripts/ui/SceneChallengePanel.gd'
change(panel,'func refresh() -> bool:\n','''func refresh() -> bool:
	var begin := Time.get_ticks_usec()
	var start_count: int = preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd").bench_calls
	var start_us: int = preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd").bench_us
''')
change(panel,'var value: Variant = response.get("value")','var pulled := Time.get_ticks_usec()\n\tvar value: Variant = response.get("value")')
change(panel,'if not worksheet.present(value.board):','var configured := Time.get_ticks_usec()\n\tif not worksheet.present(value.board):')
change(panel,'public_view = value','var installed := Time.get_ticks_usec()\n\tpublic_view = value')
change(panel,'presentation_changed.emit()','''presentation_changed.emit()
	var finished := Time.get_ticks_usec()
	var theme_builder := preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd")
	print("OPEN_REFRESH ",JSON.stringify([pulled-begin,configured-pulled,installed-configured,finished-installed,finished-begin,theme_builder.bench_calls-start_count,theme_builder.bench_us-start_us]))''')
theme='scripts/ui/minesweeper/MinesweeperTheme.gd'
p=Path(theme);s=p.read_text(encoding='utf-8');sig=next(l for l in s.splitlines() if l.startswith('static func _build_context('))
change(theme,sig,'''static var bench_calls := 0
static var bench_us := 0

'''+sig+'''
	var begin := Time.get_ticks_usec()
	var value := _timed_build(locale, percent, palette, high_contrast, colour_preset, font_style, day, scene)
	bench_calls += 1
	bench_us += Time.get_ticks_usec()-begin
	return value

'''+sig.replace('_build_context','_timed_build'))
p=Path('tests/integration/scene_completion_child.gd');s=p.read_text(encoding='utf-8')
a=s.index('\tvar held_checkpoint:',s.index('func create_completed_scene()'));b=s.index('\nfunc load_completed_scene()',a)
s=s[:a]+'''	var grid: Control = panel.worksheet.grid
	assert_eq(grid.cell_nodes.size(),324)
	assert_true(panel.is_visible_in_tree())
	assert_true(bridge.is_computer_caption_held())
	assert_true(game.capture_dating_challenge_state().value.is_empty())
	var cells := []
	for cell: Control in grid.cell_nodes:
		cells.append([cell.public_cell, cell.accessibility_name, cell.position, cell.size, cell.focused,cell.pressed])
	var region := Rect2i(panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,panel.size))
	var pixels := get_viewport().get_texture().get_image()
	region = region.intersection(Rect2i(Vector2i.ZERO,pixels.get_size()))
	assert_true(region.has_area())
	print("OPEN_STATE ",JSON.stringify([panel.public_view,grid.focused_index,grid.accessibility_name,cells],"",true).sha256_text())
	print("OPEN_PIXELS ",region," ",pixels.get_region(region).get_data().hex_encode().sha256_text())
'''+s[b:];p.write_text(s,encoding='utf-8')
q='tests/integration/scene_computer_child.gd';change(q,'\t\tget_viewport().push_input(event, true)\n\t\tawait get_tree().process_frame','''		var begin := Time.get_ticks_usec()
		RenderingServer.frame_post_draw.connect(func(): print("OPEN_DRAW ",int(pressed)," ",Time.get_ticks_usec()-begin," ",get_tree().current_scene.is_computer_open()),CONNECT_ONE_SHOT)
		get_viewport().push_input(event, true)
		print("OPEN_DISPATCH ",int(pressed)," ",Time.get_ticks_usec()-begin," ",get_tree().current_scene.is_computer_open())
		await get_tree().process_frame''')
p=Path('autoload/ApplicationBootstrap.gd');s=p.read_text(encoding='utf-8');a=s.index('func open_scene_computer(');b=s.index('\nfunc ',a+1);f=s[a:b]
markers=[
 ('if not _scene_host_admitted(host):','enter'),
 ('var cue: Dictionary','runtime_configured'),
 ('var captured: Dictionary','cue_admitted'),
 ('configured = _retained_dating','command_captured'),
 ('var admitted: Dictionary','owner_configured'),
 ('var mount: Control','command_admitted'),
 ('mount.add_child(panel)','panel_constructed'),
 ('panel.bind_view_preferences','panel_mounted_bound'),
 ('var held :=','panel_wired'),
 ('host.set_computer_content_visible','caption_held'),
 ('var profile :=','host_visible'),
 ('panel.configure_scene(','settings_read'),
 ('if not panel.open_panel():','panel_configured'),
 ('return {"ok": true}','panel_open'),
]
for at,label in markers:
 lines=f.splitlines();hits=[i for i,l in enumerate(lines) if l.lstrip().startswith(at)]
 assert len(hits)==1,(at,hits)
 i=hits[0]; indent=lines[i][:len(lines[i])-len(lines[i].lstrip())];lines.insert(i,indent+'var stamp_'+label+' := Time.get_ticks_usec()');f='\n'.join(lines)+'\n'
# panel_constructed and panel_mounted_bound live within the creation block
for label in ['panel_constructed','panel_mounted_bound']:
 f=f.replace('var stamp_'+label+' := Time.get_ticks_usec()', 'stamp_'+label+' = Time.get_ticks_usec()')
 f=f.replace('\tvar stamp_enter','\tvar stamp_'+label+' := 0\n\tvar stamp_enter')
f=f.replace('\treturn {"ok": true}', '\tprint("OPEN_STAGES ", JSON.stringify(['+', '.join('stamp_'+name for _,name in markers)+']))\n\treturn {"ok": true}')
p.write_text(s[:a]+f+s[b:],encoding='utf-8')
p=Path('autoload/ApplicationBootstrap.gd');s=p.read_text(encoding='utf-8')
key='panel = load("res://scripts/ui/SceneChallengePanel.gd").new()'
s=s.replace(key,'''var script_start := Time.get_ticks_usec()
		var panel_script := load("res://scripts/ui/SceneChallengePanel.gd")
		var loaded := Time.get_ticks_usec()
		panel = panel_script.new()
		print("OPEN_LOAD ",loaded-script_start," ",Time.get_ticks_usec()-loaded)''');p.write_text(s,encoding='utf-8')
p=Path('autoload/ApplicationBootstrap.gd');s=p.read_text(encoding='utf-8');old='\t\tvar script_start := Time.get_ticks_usec()'
s=s.replace(old,'''		var resources := []
		for path: String in ["ui/minesweeper/MinesweeperCell","ui/minesweeper/MinesweeperGrid","ui/minesweeper/MinesweeperScrollRail","ui/minesweeper/MinesweeperWorksheetLayout","ui/minesweeper/MinesweeperSheetRow","ui/minesweeper/MinesweeperActionButton","ui/minesweeper/MinesweeperChromeCopy","ui/minesweeper/MinesweeperInformationSheet","ui/minesweeper/MinesweeperWorksheet","ui/minesweeper/MinesweeperDock","ui/desktop/DesktopHomeButton","ui/desktop/DesktopTheme"]:
			var resource_path := "res://scripts/"+path+".gd"
			var cached := ResourceLoader.has_cached(resource_path)
			var t := Time.get_ticks_usec()
			resources.append(load(resource_path))
			print("OPEN_DEP ",path," ",cached," ",Time.get_ticks_usec()-t)
'''+old);p.write_text(s,encoding='utf-8')
