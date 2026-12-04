extends Node
const PANEL := preload("res://scripts/ui/SceneChallengePanel.gd")
const FIXTURE := preload("res://measure_scene/SceneChallengeFixture.gd")
const INPUT_FIXTURE := preload("res://measure_scene/MinesweeperInputFixture.gd")

class InjectedPort extends RefCounted:
	var fixture: RefCounted
	var calls: Array[Dictionary] = []
	var pulls := 0
	var refuse_pull := false
	var refuse_action := false
	var malformed := false
	var malformed_host := "canonical_solo"
	func pull_scene_panel(command: Dictionary) -> Dictionary:
		pulls += 1
		if command != fixture.command: return {"ok": false, "code": &"TEST.command_mismatch"}
		if refuse_pull: return {"ok": false, "code": &"TEST.pull_refused"}
		if malformed: return {"ok": true, "value": {"host": malformed_host, "board": {}, "actions": []}}
		return fixture.owner.pull_scene_panel(fixture.token)
	func dispatch_scene_panel_action(command: Dictionary, action: String, index: int, revision: int) -> Dictionary:
		calls.append({"command": command.duplicate(true), "action": action, "index": index, "revision": revision})
		if command != fixture.command: return {"ok": false, "code": &"TEST.command_mismatch"}
		if refuse_action: return {"ok": false, "code": &"TEST.action_refused"}
		return fixture.owner.dispatch_scene_panel_action(fixture.token, action, index, revision)

var _fixture: RefCounted
var _inputs: RefCounted
var _port: InjectedPort
var _panel: Control
var _viewport: SubViewport

func before_each() -> void:
	_fixture = FIXTURE.new()
	check(_fixture.setup("TEST.scene.panel").ok)
	var mines: Array = []
	for index in 33: mines.append(index)
	mines.append_array([288, 289, 307])
	_fixture.generation.arm_materialize({"schema_version": 1, "width": 18, "height": 18,
		"mine_indices": mines, "mine_count": 36})
	check(_fixture.begin().ok)
	_inputs = INPUT_FIXTURE.new()
	_port = InjectedPort.new()
	_port.fixture = _fixture
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1280, 720)
	_viewport.handle_input_locally = true
	add_child(_viewport)
	_panel = PANEL.new()
	_viewport.add_child(_panel)
	check(_inputs.bind_grid(_panel.worksheet.grid, _viewport))
	check(_panel.bind(_port, _fixture.command))
	check(_panel.open_panel())
	await get_tree().process_frame

func after_each() -> void:
	if is_instance_valid(_viewport): _viewport.free()
	await get_tree().process_frame
	if _inputs != null: _inputs.restore_map()
	if _fixture != null: _fixture.dispose()

func _pointer(index: int, pressed: bool) -> void:
	var cell: Control = _panel.worksheet.grid.cell_nodes[index]
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = cell.get_global_transform_with_canvas() * (cell.size / 2.0)
	event.pressed = pressed
	_viewport.push_input(event, true)


var failures := 0

func check(value: bool) -> void:
	if not value:
		failures += 1
		push_error("Scene benchmark assertion failed")
		get_tree().quit(2)

func assert_eq(a: Variant, b: Variant) -> void:
	check(a == b)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	check(OS.has_feature("template") and not OS.has_feature("editor"))
	await before_each()
	await measure()
	await after_each()
	get_tree().quit(0 if failures==0 else 2)

func measure() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	check(_panel.worksheet.set_always_fit(true))
	_panel.worksheet.cell_action_requested.emit(&"reveal", 323, 0)
	assert_eq(_panel.public_view.phase, "active")
	var grid: Control = _panel.worksheet.grid
	var index := -1
	for cell: Control in grid.cell_nodes:
		if "flag" in cell.public_cell.actions:
			index = cell.public_cell.index
			break
	check(index >= 0)
	if index < 0: return
	_panel.dock.action_requested.emit(&"flag")
	await RenderingServer.frame_post_draw
	var result := {"index":index,"flag":[],"unflag":[]}
	var history := []
	for step in 26:
		var before := _port.calls.size()
		var action := "flag" if step%2 == 0 else "unflag"
		var start := Time.get_ticks_usec()
		_pointer(index,true)
		var dispatched := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var drawn := Time.get_ticks_usec()
		assert_eq(_port.calls.size(),before+1)
		assert_eq(_port.calls.back().action,action)
		assert_eq(grid.cell_nodes[index].public_cell.mark,"flag" if action=="flag" else "none")
		if step >= 2: result[action].append([dispatched-start,drawn-start])
		history.append([_port.calls.back(),grid.cell_nodes[index].public_cell,grid.cell_nodes[index].accessibility_name])
		if step < 2:
			result[action+"_pixels"] = _viewport.get_texture().get_image().get_data().hex_encode().sha256_text()
		_pointer(index,false)
		await RenderingServer.frame_post_draw
	result.history = JSON.stringify(history,"",true).sha256_text()
	check(result.flag_pixels != result.unflag_pixels)
	check(grid.cell_nodes.size() == 324)
	if failures > 0: return
	result.template = OS.has_feature("template")
	result.cells = grid.cell_nodes.size()
	var file := FileAccess.open(OS.get_environment("DWM_RELEASE_SCENE"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result))
	file.close()
