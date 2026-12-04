extends SceneTree

const PANEL_PATH := "res://scripts/ui/SceneChallengePanel.gd"
const SHEET_PATH := "res://scripts/ui/minesweeper/MinesweeperInformationSheet.gd"

class PreviewPort extends RefCounted:
	func pull_scene_panel(_command: Dictionary) -> Dictionary:
		var cells := []
		for index in 324:
			cells.append({"index":index,"face":"covered","mark":"none","number":0,"bracketed":false,"inspectable":true,"pressable":true,"actions":["reveal"]})
		var board := {"width":18,"height":18,"revision":0,"mine_estimate":36,"terminal":false,"custody":false,"cells":cells}
		return {"ok":true,"value":{"host":"canonical_solo","phase":"never_started","state":"never_started","revision":0,"actions":["reveal"],"board":board}}
	func dispatch_scene_panel_action(_command: Dictionary,_action: String,_index: int,_revision: int) -> Dictionary:
		return {"ok":false}

func _initialize() -> void:
	call_deferred("measure")

func signature(panel: Control) -> String:
	var facts := [panel.public_view,panel.worksheet.grid.accessibility_name,panel.worksheet.grid.focused_index]
	for cell: Control in panel.worksheet.grid.cell_nodes:
		facts.append([cell.public_cell,cell.accessibility_name,cell.position,cell.size])
	var sheet: Control = panel.worksheet.information_sheet
	if sheet != null:
		var entries := [sheet.kind,sheet.return_button.accessibility_name]
		for row: Control in sheet.rows: entries.append([row.public_copy,row.accessibility_name,row.position,row.size,row.has_focus()])
		facts.append(entries)
	return JSON.stringify(facts,"",true).sha256_text()

func pixels(panel: Control) -> String:
	var screenshot := root.get_texture().get_image()
	var region := Rect2i(panel.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,panel.size)).intersection(Rect2i(Vector2i.ZERO,screenshot.get_size()))
	return screenshot.get_region(region).get_data().hex_encode().sha256_text()

func measure() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var port := PreviewPort.new()
	var result := {"engine":Engine.get_version_info().string,"template":OS.has_feature("template"),"compiled":FileAccess.file_exists(PANEL_PATH+".remap"),"cached":ResourceLoader.has_cached(PANEL_PATH)}
	var begin := Time.get_ticks_usec()
	var script := load(PANEL_PATH) as Script
	var loaded := Time.get_ticks_usec()
	if script == null:
		quit(11)
		return
	var panel: Control = script.new()
	var created := Time.get_ticks_usec()
	root.add_child(panel)
	if not panel.bind(port,{"physical_token":"benchmark"}):
		quit(12)
		return
	if not panel.configure_scene("en",125) or not panel.open_panel():
		quit(13)
		return
	var opened := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var drawn := Time.get_ticks_usec()
	if not panel.is_visible_in_tree() or panel.worksheet.grid.cell_nodes.size()!=324:
		quit(14)
		return
	result.load_us = loaded-begin
	result.create_us = created-loaded
	result.present_us = opened-created
	result.open_draw_us = drawn-begin
	result.state = signature(panel)
	result.pixels = pixels(panel)
	var grid: Control = panel.worksheet.grid
	var redraw_samples := []
	for iteration in 41:
		var start := Time.get_ticks_usec()
		for cell: Control in grid.cell_nodes: cell.queue_redraw()
		await RenderingServer.frame_post_draw
		if iteration > 0: redraw_samples.append(Time.get_ticks_usec()-start)
	result.redraw_us = redraw_samples
	result.redraw_pixels = pixels(panel)
	result.rules_cached = ResourceLoader.has_cached(SHEET_PATH)
	for opening in 2:
		var start := Time.get_ticks_usec()
		if not panel.worksheet.open_rules(panel.dock.buttons.rules):
			quit(15)
			return
		var admitted := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var after := Time.get_ticks_usec()
		var sheet: Control = panel.worksheet.information_sheet
		if sheet == null or sheet.kind!="rules" or sheet.rows.is_empty():
			quit(16)
			return
		result["rules_"+str(opening)] = [admitted-start,after-start,signature(panel),pixels(panel)]
		panel.worksheet.close_information()
		await RenderingServer.frame_post_draw
	if result.compiled:
		var paths := [PANEL_PATH,SHEET_PATH,"res://scripts/ui/minesweeper/MinesweeperCell.gd","res://scripts/ui/minesweeper/MinesweeperWorksheet.gd"]
		result.resources = {}
		for path: String in paths:
			var remap := ConfigFile.new()
			if remap.load(path+".remap") != OK:
				quit(18)
				return
			result.resources[path] = FileAccess.get_sha256(remap.get_value("remap","path"))
	var mixed: Dictionary = grid.projection.duplicate(true)
	mixed.revision += 1
	for i in mixed.cells.size():
		var cell: Dictionary = mixed.cells[i]
		match i % 4:
			0:
				cell.mark = "flag"
				cell.actions = ["unflag"]
			1:
				cell.face = "revealed"
				cell.number = (i / 4) % 8 + 1
				cell.actions = ["chord"]
			2:
				cell.face = "revealed"
				cell.pressable = false
				cell.actions = []
	var cases := ["plain","flags","numbers","both"]
	var offset := int(OS.get_environment("DWM_BOARD_ROTATION"))
	result.order = []
	result.cases = {}
	for step in 4:
		var kind: String = cases[(offset + step) % 4]
		var board := mixed.duplicate(true)
		board.revision += step + 1
		for cell: Dictionary in board.cells:
			if cell.mark == "flag" and kind in ["plain","numbers"]:
				cell.mark = "none"
				cell.actions = ["reveal"]
			if cell.number > 0 and kind in ["plain","flags"]:
				cell.number = 0
				cell.pressable = false
				cell.actions = []
		if not grid.present(board):
			quit(19)
			return
		await RenderingServer.frame_post_draw
		var samples := []
		for iteration in 25:
			var start := Time.get_ticks_usec()
			for cell: Control in grid.cell_nodes: cell.queue_redraw()
			await RenderingServer.frame_post_draw
			if iteration > 0: samples.append(Time.get_ticks_usec()-start)
		var counts := [0,0]
		var facts := []
		for cell: Control in grid.cell_nodes:
			var public_cell: Dictionary = cell.public_cell
			if public_cell.mark == "flag": counts[0] += 1
			if public_cell.number > 0: counts[1] += 1
			facts.append([public_cell,cell.accessibility_name,cell.position,cell.size])
		result.order.append(kind)
		result.cases[kind] = {"samples":samples,"pixels":pixels(panel),"facts":JSON.stringify(facts,"",true).sha256_text(),"counts":counts}
	result.retouch = is_same(script,load(PANEL_PATH))
	var out := FileAccess.open(OS.get_environment("DWM_PANEL_TIMING_PATH"),FileAccess.WRITE)
	if out == null:
		quit(17)
		return
	out.store_string(JSON.stringify(result))
	out.close()
	print("PACKAGED_PANEL ",JSON.stringify(result))
	quit(0)
