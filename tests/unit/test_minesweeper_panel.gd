extends GutTest

const INPUT_FIXTURE := preload("res://tests/support/MinesweeperInputFixture.gd")
var _input_fixture: RefCounted


const PANEL := preload("res://scripts/ui/minesweeper/MinesweeperPanel.gd")
const BOARD_QUERY := preload("res://scripts/application/minesweeper/MinesweeperBoardPresentationQuery.gd")
const STATE := preload("res://scripts/domain/minesweeper/DesktopBoardState.gd")

class PublicPort extends RefCounted:
	var view: Dictionary = {}
	var next_view: Dictionary = {}
	var calls: Array[Dictionary] = []
	var pull_count := 0
	var refused := false
	func pull() -> Dictionary:
		pull_count += 1
		return {"ok":true,"value":view.duplicate(true)}

	func select_difficulty(difficulty: String, revision: int) -> Dictionary:
		calls.append({"difficulty":difficulty,"revision":revision})
		if not next_view.is_empty():
			view = next_view.duplicate(true)
			next_view = {}
		return {"ok":not refused,"value":view.duplicate(true)}
	func dispatch(action: String, index: int, revision: int) -> Dictionary:
		calls.append({"action":action,"index":index,"revision":revision})
		if not next_view.is_empty():
			view = next_view.duplicate(true)
			next_view = {}
		return {"ok":not refused,"value":view.duplicate(true)}

class ViewProfile extends RefCounted:
	signal preference_changed(path: StringName, value: Variant)
	var refuse := true
	var writes := 0
	func get_preference(_path: StringName, default_value: Variant = null) -> Variant:
		return default_value
	func set_preferences(_changes: Dictionary) -> Dictionary:
		writes += 1
		return {"ok": false, "code": &"injected_view_write_failure"} if refuse else {"ok": true}

func _view(difficulty: String = "beginner") -> Dictionary:
	var board: Dictionary = BOARD_QUERY.desktop(STATE.empty_snapshot(),difficulty,true).value
	return {"board":board,"register":{"difficulty":difficulty,"rounds":2,"mine_estimate":null,
		"foresight":null,"no_flag":"intact","custody":false,"difficulty_enabled":[]},
		"assignments":[true,false,false,false,false,false,false,false,false],
		"actions":["reveal","flag","drag","assignments","rules"],"settled":false}

func _port(difficulty: String = "beginner") -> PublicPort:
	var port := PublicPort.new()
	port.view = _view(difficulty)
	return port

func _settled_view() -> Dictionary:
	var value := _view()
	value.board.terminal = true
	value.board.custody = true
	for cell: Dictionary in value.board.cells:
		cell.bracketed = false
		cell.inspectable = false
		cell.pressable = false
		cell.actions = []
	value.register.custody = true
	value.actions = ["new_board","assignments","rules"]
	value.settled = true
	return value

func _panel(port: PublicPort) -> Control:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280,720)
	add_child_autofree(viewport)
	var panel: Control = PANEL.new()
	viewport.add_child(panel)
	assert_true(_input_fixture.bind_grid(panel.worksheet.grid,viewport))
	assert_true(panel.configure())
	assert_true(panel.bind(port))
	assert_true(panel.refresh())
	return panel

func _key(panel: Control, code: Key, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	panel.get_viewport().push_input(event,true)

func test_dock_mode_and_real_f_shortcut_share_selection_without_board_commands() -> void:
	var port := _port()
	var panel := _panel(port)
	panel.dock.buttons.flag.grab_focus()
	_key(panel,KEY_ENTER)
	_key(panel,KEY_ENTER,false)
	assert_eq(panel.worksheet.grid.mode,&"flag")
	assert_true(panel.dock.buttons.flag.selected)
	assert_false(panel.dock.buttons.has("reveal"))
	panel.worksheet.grid.grab_focus()
	_key(panel,KEY_F)
	_key(panel,KEY_F,false)
	assert_eq(panel.worksheet.grid.mode,&"reveal")
	assert_false(panel.dock.buttons.flag.selected)
	panel.dock.buttons.drag.pressed.emit()
	assert_eq(panel.worksheet.grid.mode,&"drag")
	_key(panel,KEY_F)
	_key(panel,KEY_F,false)
	assert_eq(panel.worksheet.grid.mode,&"flag")
	assert_true(panel.dock.buttons.flag.selected)
	assert_true(port.calls.is_empty())

func test_switchable_information_preserves_board_mode_cell_scroll_and_facts() -> void:
	var port := _port("expert")
	var panel := _panel(port)
	panel.dock.buttons.flag.pressed.emit()
	panel.worksheet.grid._set_focused(200)
	panel.worksheet.set_scroll(Vector2i(80,140))
	var before: Dictionary = panel.public_view.duplicate(true)
	var retained_scroll: Vector2i = panel.worksheet.get_scroll()
	for action: String in ["rules","assignments"]:
		var source: Button = panel.dock.buttons[action]
		source.grab_focus()
		source.pressed.emit()
		var sheet: Control = panel.worksheet.information_sheet
		assert_not_null(sheet)
		if sheet == null: return
		assert_true(sheet.rows[0].has_focus())
		assert_true(panel.register.visible)
		assert_true(panel.dock.visible)
		assert_true(panel.worksheet.well.visible)
		assert_true(panel.worksheet.grid.is_visible_in_tree())
		assert_false(panel.dock.buttons.has("board"))
		for action_name: String in ["flag","drag","new_board"]:
			assert_true(panel.dock.buttons[action_name].disabled)
		for action_name: String in ["rules","assignments"]:
			assert_false(panel.dock.buttons[action_name].disabled)
			assert_eq(panel.dock.buttons[action_name].focus_mode,Control.FOCUS_ALL)
		panel.dock.buttons.drag.pressed.emit()
		_key(panel,KEY_F)
		_key(panel,KEY_F,false)
		assert_eq(panel.worksheet.grid.mode,&"flag")
		assert_true(port.calls.is_empty())
		_key(panel,KEY_ESCAPE)
		_key(panel,KEY_ESCAPE,false)
		assert_null(panel.worksheet.information_sheet)
		assert_true(source.has_focus())
		assert_false(source.disabled)
		assert_eq(panel.worksheet.grid.focused_index,200)
		assert_eq(panel.worksheet.get_scroll(),retained_scroll)
		assert_eq(panel.public_view,before)
	panel.dock.buttons.rules.pressed.emit()
	panel.dock.buttons.assignments.pressed.emit()
	assert_eq(panel.worksheet.information_sheet.kind,"assignments")
	panel.dock.buttons.rules.pressed.emit()
	assert_eq(panel.worksheet.information_sheet.kind,"rules")
	panel.worksheet.information_sheet.return_button.pressed.emit()
	assert_null(panel.worksheet.information_sheet)
	assert_true(panel.dock.buttons.rules.has_focus(), "Return restores the last document source.")
	assert_eq(panel.worksheet.grid.mode,&"flag")
	assert_eq(panel.worksheet.grid.focused_index,200)
	assert_eq(panel.worksheet.get_scroll(),retained_scroll)
	assert_eq(panel.public_view,before)
	assert_true(port.calls.is_empty(),"Switching views never dispatches a board command.")

func test_invalid_composite_preserves_facts_blocks_input_and_refresh_recovers() -> void:
	var port := _port()
	var panel := _panel(port)
	panel.worksheet.grid.grab_focus()
	var before: Dictionary = panel.public_view.duplicate(true)
	var cell: Control = panel.worksheet.grid.cell_nodes[0]
	var malformed: Dictionary = before.duplicate(true)
	malformed.board.mine_indices = [1]
	watch_signals(panel)
	assert_false(panel.present(malformed))
	assert_eq(panel.public_view,before)
	assert_eq(panel.worksheet.grid.projection,before.board)
	assert_same(panel.worksheet.grid.cell_nodes[0],cell)
	assert_eq(panel.worksheet.grid.focus_mode,Control.FOCUS_NONE)
	for button: Button in panel.dock.buttons.values(): assert_true(button.disabled)
	panel.dock.buttons.flag.pressed.emit()
	_key(panel,KEY_ENTER)
	_key(panel,KEY_ENTER,false)
	assert_true(port.calls.is_empty())
	assert_signal_emitted(panel,"presentation_failed")
	assert_true(panel.refresh())
	assert_false(panel.dock.buttons.flag.disabled)
	assert_eq(panel.worksheet.grid.focus_mode,Control.FOCUS_ALL)
	panel.worksheet.grid.grab_focus()
	_key(panel,KEY_ENTER)
	_key(panel,KEY_ENTER,false)
	assert_eq(port.calls,[{"action":"reveal","index":0,"revision":0}])

func test_same_size_dispatch_refreshes_public_facts_without_replacing_cells() -> void:
	var port := _port()
	var panel := _panel(port)
	var retained: Array = panel.worksheet.grid.cell_nodes.duplicate()
	port.next_view = port.view.duplicate(true)
	port.next_view.board.revision = 1
	port.next_view.board.cells[0].face = "revealed"
	port.next_view.board.cells[0].number = 1
	port.next_view.board.cells[0].actions = []
	port.next_view.board.cells[0].pressable = false
	panel.worksheet.grid.grab_focus()
	_key(panel,KEY_ENTER)
	_key(panel,KEY_ENTER,false)
	assert_eq(port.calls,[{"action":"reveal","index":0,"revision":0}])
	assert_eq(panel.public_view.board.revision,1)
	assert_eq(panel.worksheet.grid.projection.cells[0].number,1)
	for index in retained.size(): assert_same(panel.worksheet.grid.cell_nodes[index],retained[index])

func test_all_locale_scale_and_target_tuples_close_fixed_body_without_shrinking_fonts() -> void:
	var panel := _panel(_port())
	for locale: String in ["en","zh-CN","zh-HK"]:
		for percent: int in [100,125,150]:
			for large: bool in [false,true]:
				assert_true(panel.configure(locale,percent,large,&"midnight"),"%s %d large=%s" % [locale,percent,large])
				assert_eq(panel.size,Vector2(800,656))
				assert_eq(panel.worksheet.position,Vector2(0,panel.register.size.y))
				assert_eq(panel.dock.position.y,panel.worksheet.position.y+panel.worksheet.size.y)
				assert_eq(panel.dock.position.y+panel.dock.size.y,panel.size.y)
				assert_gte(panel.worksheet.size.y,128.0 if large else 96.0)
				assert_eq(fmod(panel.worksheet.size.y,2.0),0.0)
				for button: Button in panel.dock.buttons.values():
					assert_eq(button.theme.default_font_size,24*percent/100)
					assert_gte(button.size.y,64.0 if large else 48.0)

func test_replacement_and_difficulty_remain_disabled_and_unpublished_actions_are_rejected() -> void:
	var port := _port()
	var panel := _panel(port)
	assert_true(panel.dock.buttons.new_board.disabled)
	for button: Button in panel.register.difficulties.values():
		assert_true(button.disabled)
		assert_eq(button.focus_mode,Control.FOCUS_NONE)
		button.pressed.emit()
	panel.dock.buttons.new_board.pressed.emit()
	panel.worksheet.grid.grab_focus()
	_key(panel,KEY_SPACE)
	_key(panel,KEY_SPACE,false)
	assert_true(port.calls.is_empty())
	var bad: Dictionary = panel.public_view.duplicate(true)
	bad.actions.append("new_board")
	assert_false(panel.present(bad))
	bad = port.view.duplicate(true)
	bad.register.difficulty_enabled = ["unknown-tier"]
	assert_false(panel.present(bad))
	bad = port.view.duplicate(true)
	bad.actions = ["reveal","drag","assignments","rules"]
	assert_false(panel.present(bad),"A mode subset cannot leave F able to choose an unpublished action.")
	assert_eq(panel.public_view,port.view)
	assert_true(port.calls.is_empty())

func test_settled_terminal_enables_real_new_board_and_returns_to_unpaid_view() -> void:
	var port := _port()
	var panel := _panel(port)
	assert_true(panel.present(_settled_view()))
	assert_false(panel.dock.buttons.new_board.disabled)
	assert_eq(panel.worksheet.grid.focus_mode,Control.FOCUS_NONE)
	port.next_view = _view()
	panel.dock.buttons.new_board.pressed.emit()
	assert_eq(port.calls,[{"action":"new_board","index":-1,"revision":0}])
	assert_false(panel.public_view.settled)
	assert_false(panel.public_view.board.terminal)
	assert_true(panel.dock.buttons.new_board.disabled)


func test_binding_is_idempotent_and_cannot_redirect_to_a_replacement_port() -> void:
	var first := _port()
	var panel := _panel(first)
	var replacement := _port("expert")
	assert_true(panel.bind(first))
	assert_false(panel.bind(replacement))
	assert_false(panel.bind(RefCounted.new()))
	assert_false(panel.bind(null))
	var reads_before: int = first.pull_count
	assert_true(panel.refresh())
	assert_eq(first.pull_count,reads_before+1)
	assert_eq(replacement.pull_count,0)
	assert_eq(panel.public_view.register.difficulty,"beginner")

func test_real_tab_visits_manual_grid_rails_zoom_and_dock_then_exits_to_the_host() -> void:
	var panel := _panel(_port("expert"))
	var after := Button.new()
	after.text = "Host action after Minesweeper"
	after.position = Vector2(900,650)
	panel.get_viewport().add_child(after)
	var before := Button.new()
	before.text = "Host action before Minesweeper"
	panel.get_viewport().add_child(before)
	assert_true(panel.connect_host_focus(before,after))
	assert_false(panel.connect_host_focus(panel.worksheet.grid,after))
	assert_true(panel.refresh(),"A publication preserves the host boundary connections.")
	assert_not_null(panel.worksheet.vertical_rail)
	assert_not_null(panel.worksheet.horizontal_rail)
	panel.worksheet.grid.grab_focus()
	var order: Array[Control] = [panel.worksheet.vertical_rail,panel.worksheet.horizontal_rail,
		panel.worksheet.zoom_controls[0],panel.worksheet.zoom_controls[1],
		panel.dock.buttons.flag,panel.dock.buttons.drag,
		panel.dock.buttons.assignments,panel.dock.buttons.rules,after]
	for target: Control in order:
		_key(panel,KEY_TAB)
		_key(panel,KEY_TAB,false)
		assert_same(panel.get_viewport().gui_get_focus_owner(),target,"Tab must follow public reading order and leave the panel after Rules.")
	assert_true(after.has_focus(),"The panel is a composite, not a modal focus trap.")
	panel.worksheet.grid.grab_focus()
	var backwards := InputEventKey.new()
	backwards.keycode = KEY_TAB
	backwards.pressed = true
	backwards.shift_pressed = true
	panel.get_viewport().push_input(backwards,true)
	assert_true(before.has_focus())

func test_synchronous_long_press_publication_retains_touch_gate_and_all_cell_nodes() -> void:
	var port := _port()
	# Active public fixture: all covered cells allow Reveal and Flag; no hidden layout enters the panel.
	port.view.board.mine_estimate = 10
	port.view.register.mine_estimate = 10
	port.view.register.rounds = 1
	for cell: Dictionary in port.view.board.cells: cell.actions = ["reveal","flag"]
	var panel := _panel(port)
	var retained: Array = panel.worksheet.grid.cell_nodes.duplicate()
	port.next_view = port.view.duplicate(true)
	port.next_view.board.revision = 1
	port.next_view.board.cells[2].mark = "flag"
	port.next_view.board.cells[2].actions = ["unflag"]
	port.next_view.board.mine_estimate = 9
	port.next_view.register.mine_estimate = 9
	port.next_view.register.no_flag = "lost"
	panel.worksheet.grid.set_process(false)
	var touch := InputEventScreenTouch.new()
	touch.index = 4
	touch.position = panel.worksheet.position+panel.worksheet.grid.position+Vector2(122,26)*panel.worksheet.grid.scale
	touch.pressed = true
	panel.get_viewport().push_input(touch,true)
	assert_true(panel.worksheet.grid.has_held_touch())
	panel.worksheet.grid._update_long_press(panel.worksheet.grid._long_press_at_usec - 1000)
	assert_true(port.calls.is_empty())
	panel.worksheet.grid._update_long_press(panel.worksheet.grid._long_press_at_usec)
	assert_eq(port.calls,[{"action":"flag","index":2,"revision":0}])
	assert_eq(panel.public_view.board.cells[2].mark,"flag")
	assert_eq(panel.public_view.register.no_flag,"lost")
	assert_true(panel.worksheet.grid.has_held_touch(),"Whole-panel publication must preserve the same finger's release gate.")
	for index in retained.size(): assert_same(panel.worksheet.grid.cell_nodes[index],retained[index])
	touch.pressed = false
	panel.get_viewport().push_input(touch,true)
	assert_false(panel.worksheet.grid.has_held_touch())
	assert_eq(port.calls.size(),1,"Release cannot Reveal or Unflag after a committed long press.")
	assert_eq(panel.public_view.board.revision,1)

func test_locale_configuration_during_sheet_restores_rebuilt_semantic_source_and_pan() -> void:
	var panel := _panel(_port("expert"))
	panel.dock.buttons.flag.pressed.emit()
	panel.worksheet.grid._set_focused(200)
	panel.worksheet.set_scroll(Vector2i(80,140))
	var old_source: Button = panel.dock.buttons.rules
	var retained_scroll: Vector2i = panel.worksheet.get_scroll()
	old_source.grab_focus()
	old_source.pressed.emit()
	assert_not_null(panel.worksheet.information_sheet)
	assert_true(panel.configure("zh-HK",150,true,&"midnight"))
	assert_true(panel.worksheet.information_sheet.rows[0].has_focus())
	assert_null(old_source.get_parent(),"The configured dock has new localized controls.")
	assert_eq(panel.worksheet.get_scroll(),retained_scroll)
	panel.worksheet.information_sheet.return_button.pressed.emit()
	assert_null(panel.worksheet.information_sheet)
	assert_true(panel.dock.buttons.rules.has_focus(),"Return resolves the source by semantic action after locale rebuilding.")
	assert_eq(panel.worksheet.grid.mode,&"flag")
	assert_eq(panel.worksheet.grid.focused_index,200)
	assert_eq(panel.worksheet.get_scroll(),retained_scroll)

func test_unchanged_assignment_refresh_preserves_scrolled_rail_identity_and_focus() -> void:
	var port := _port()
	var panel := _panel(port)
	panel.dock.buttons.assignments.pressed.emit()
	var sheet: Control = panel.worksheet.information_sheet
	assert_not_null(sheet)
	if sheet == null: return
	var retained_rail: Control = sheet.rail
	assert_not_null(retained_rail)
	if retained_rail == null: return
	sheet.set_scroll(37)
	var retained_scroll: int = sheet.get_scroll()
	assert_gt(retained_scroll,0)
	retained_rail.grab_focus()
	assert_true(panel.refresh())
	assert_same(panel.worksheet.information_sheet,sheet)
	assert_same(sheet.rail,retained_rail)
	assert_true(retained_rail.has_focus())
	assert_eq(sheet.get_scroll(),retained_scroll)
	assert_true(port.calls.is_empty())

func before_each() -> void:
	_input_fixture = INPUT_FIXTURE.new()

func after_each() -> void:
	_input_fixture.restore_map()
	_input_fixture = null


func test_real_difficulty_buttons_dispatch_frozen_revision_and_reset_mode_only_on_success() -> void:
	var port := _port()
	port.view.register.difficulty_enabled = ["beginner","intermediate","expert"]
	var panel := _panel(port)
	assert_false(panel.register.difficulties.expert.disabled)
	assert_eq(panel.register.difficulties.expert.focus_mode,Control.FOCUS_ALL)
	panel.dock.buttons.flag.pressed.emit()
	panel.register.difficulties.beginner.pressed.emit()
	assert_true(port.calls.is_empty(),"Same-tier selection is a no-op.")
	assert_eq(panel.worksheet.grid.mode,&"flag")
	port.next_view = _view("expert")
	port.next_view.register.difficulty_enabled = ["beginner","intermediate","expert"]
	panel.register.difficulties.expert.pressed.emit()
	assert_eq(port.calls,[{"difficulty":"expert","revision":0}])
	assert_eq(panel.public_view.register.difficulty,"expert")
	assert_eq(panel.public_view.board.width,22)
	assert_eq(panel.worksheet.grid.mode,&"reveal")
	panel.dock.buttons.rules.pressed.emit()
	assert_false(panel.register.difficulties.beginner.disabled)
	port.next_view = _view("beginner")
	port.next_view.register.difficulty_enabled = ["beginner", "intermediate", "expert"]
	panel.register.difficulties.beginner.pressed.emit()
	assert_eq(port.calls.size(), 2, "A published difficulty remains available over information.")
	assert_null(panel.worksheet.information_sheet)
	assert_eq(panel.public_view.register.difficulty, "beginner")


func test_difficulty_change_waits_for_pending_view_preference_write() -> void:
	var port := _port()
	port.view.register.difficulty_enabled = ["beginner", "intermediate", "expert"]
	var panel := _panel(port)
	var profile := ViewProfile.new()
	assert_true(panel.worksheet.bind_view_preferences(profile, "app_beginner"))
	panel.worksheet.cell_size = 38
	panel.worksheet._view_dirty = true
	port.next_view = _view("expert")
	port.next_view.register.difficulty_enabled = port.view.register.difficulty_enabled.duplicate()
	panel.register.difficulties.expert.pressed.emit()
	assert_eq(profile.writes, 1)
	assert_true(port.calls.is_empty(), "a failed view write must not dispatch a difficulty change")
	assert_eq(panel.public_view.register.difficulty, "beginner")
	profile.refuse = false
	panel.register.difficulties.expert.pressed.emit()
	assert_eq(port.calls, [{"difficulty": "expert", "revision": 0}])
	assert_eq(panel.public_view.register.difficulty, "expert")


func test_touched_space_and_new_board_share_dispatch_while_untouched_space_is_inert() -> void:
	var port := _port()
	var panel := _panel(port)
	panel.worksheet.grid.grab_focus()
	_key(panel,KEY_SPACE)
	_key(panel,KEY_SPACE,false)
	assert_true(port.calls.is_empty())
	var active := _view()
	active.board.cells[0].face = "revealed"
	active.board.cells[0].actions = []
	active.board.cells[0].pressable = false
	active.actions.append("new_board")
	assert_true(panel.present(active))
	panel.dock.buttons.flag.pressed.emit()
	assert_false(panel.dock.buttons.new_board.disabled)
	panel.worksheet.grid.grab_focus()
	port.next_view = _view()
	_key(panel,KEY_SPACE)
	_key(panel,KEY_SPACE,false)
	assert_eq(port.calls,[{"action":"new_board","index":-1,"revision":0}])
	assert_true(panel.dock.buttons.new_board.disabled)
	assert_eq(panel.worksheet.grid.mode,&"reveal")

func test_settled_space_uses_new_board_even_when_grid_has_no_focus() -> void:
	var port := _port()
	port.view = _settled_view()
	var panel := _panel(port)
	port.next_view = _view()
	_key(panel,KEY_SPACE)
	_key(panel,KEY_SPACE,false)
	assert_eq(port.calls,[{"action":"new_board","index":-1,"revision":0}])
	assert_false(panel.public_view.settled)

func test_settled_difficulty_uses_only_authoritative_capability() -> void:
	var port := _port()
	port.view = _settled_view()
	port.view.register.difficulty_enabled = ["beginner","intermediate","expert"]
	var panel := _panel(port)
	port.next_view = _view("expert")
	assert_false(panel.register.difficulties.expert.disabled)
	panel.register.difficulties.expert.pressed.emit()
	assert_eq(port.calls,[{"difficulty":"expert","revision":0}])
	assert_eq(panel.public_view.board.width,22)
	assert_false(panel.public_view.settled)

func test_measure_retains_one_result_until_layout_inputs_change() -> void:
	var panel := _panel(_port())
	var view: Dictionary = panel.public_view
	var base: Dictionary = panel._measure(view,"en",100,false,&"after_hours",false,"standard")
	assert_false(base.is_empty())
	assert_same(panel._measure(view,"en",100,false,&"after_hours",false,"standard"),base,
		"an unchanged configuration must reuse the retained measurement, not rebuild three probes")
	for tuple: Array in [["zh-CN",100,false,&"after_hours",false,"standard"],["en",125,false,&"after_hours",false,"standard"],
			["en",100,true,&"after_hours",false,"standard"],["en",100,false,&"midnight",false,"standard"],
			["en",100,false,&"after_hours",true,"standard"],["en",100,false,&"after_hours",false,"tritan"]]:
		var retained: Dictionary = panel._measure(view,"en",100,false,&"after_hours",false,"standard")
		var changed: Dictionary = panel._measure(view,tuple[0],tuple[1],tuple[2],tuple[3],tuple[4],tuple[5])
		assert_false(changed.is_empty(),str(tuple))
		assert_not_same(changed,retained,str(tuple))
	var other_register: Dictionary = view.duplicate(true)
	other_register.register.rounds = 1
	var other_assignments: Dictionary = view.duplicate(true)
	other_assignments.assignments[4] = true
	for altered: Dictionary in [other_register,other_assignments]:
		var retained: Dictionary = panel._measure(view,"en",100,false,&"after_hours",false,"standard")
		assert_not_same(panel._measure(altered,"en",100,false,&"after_hours",false,"standard"),retained,
			"a changed register fact or assignment must measure again")

func test_footer_move_reuses_measurements_with_the_correct_board_band() -> void:
	var panel := _panel(_port())
	var view: Dictionary = panel.public_view
	var internal: Dictionary = panel._measure(view,"en",100,false,&"after_hours")
	var footer := Control.new()
	panel.get_parent().add_child(footer)
	panel.worksheet.set_footer_host(footer)
	var external: Dictionary = panel._measure(view,"en",100,false,&"after_hours")
	assert_eq(external.register_height,internal.register_height)
	var footer_height: int = panel.worksheet.view_controls_height("en",panel.dock.theme,false)
	assert_eq(external.band,internal.band+Vector2i(0,footer_height/2))
	assert_same(panel._measure(view,"en",100,false,&"after_hours"),external)
	panel.worksheet.view_controls_external = false
	assert_same(panel._measure(view,"en",100,false,&"after_hours"),internal)
	panel.worksheet.view_controls_external = true
	panel.layout_height = 20
	assert_true(panel._measure(view,"en",100,false,&"after_hours").is_empty())
	panel.layout_height = 656
	assert_eq(panel._measure(view,"en",100,false,&"after_hours"),external)

func test_grid_and_cells_consume_the_published_board() -> void:
	var panel := _panel(_port())
	var value := _view()
	assert_true(panel.present(value))
	assert_same(panel.public_view, value)
	assert_same(value.board, panel.worksheet.grid.projection)
	assert_same(panel.worksheet.grid.projection.cells[0],panel.worksheet.grid.cell_nodes[0].public_cell,
		"each cell reads its own slice of that copy")
	assert_eq(panel.worksheet.grid.cell_nodes[0].public_cell.index,0)


func test_information_new_board_closes_only_after_an_admitted_owner_result() -> void:
	var port := _port()
	port.view.board.cells[0].face = "revealed"
	port.view.board.cells[0].actions = []
	port.view.board.cells[0].pressable = false
	port.view.actions.append("new_board")
	var panel := _panel(port)
	panel.dock.buttons.flag.pressed.emit()
	panel.dock.buttons.rules.pressed.emit()
	var sheet: Control = panel.worksheet.information_sheet
	assert_not_null(sheet)
	assert_false(panel.dock.buttons.new_board.disabled)
	var original: Dictionary = panel.public_view.duplicate(true)
	port.refused = true
	panel.dock.buttons.new_board.pressed.emit()
	assert_eq(port.calls, [{"action":"new_board", "index":-1, "revision":0}])
	assert_same(panel.worksheet.information_sheet, sheet)
	assert_eq(panel.public_view, original)
	assert_eq(panel.worksheet.grid.mode, &"flag")
	port.refused = false
	port.next_view = _view()
	panel.dock.buttons.new_board.pressed.emit()
	assert_eq(port.calls.size(), 2)
	assert_null(panel.worksheet.information_sheet)
	assert_null(sheet.get_parent(), "The successful action detaches information immediately.")
	assert_true(panel.dock.buttons.new_board.disabled)
	assert_eq(panel.worksheet.grid.mode, &"reveal")
	assert_eq(panel.public_view, port.view)


func test_information_difficulty_refusal_preserves_overlay_and_same_tier_dismisses_without_dispatch() -> void:
	var port := _port("expert")
	port.view.register.difficulty_enabled = ["beginner", "intermediate", "expert"]
	var panel := _panel(port)
	assert_true(panel.worksheet.set_always_fit(false))
	panel.dock.buttons.flag.pressed.emit()
	panel.worksheet.grid._set_focused(200)
	panel.worksheet.set_scroll(Vector2i(80, 140))
	var pan: Vector2i = panel.worksheet.get_scroll()
	assert_gt(pan.y, 0)
	panel.dock.buttons.assignments.pressed.emit()
	var sheet: Control = panel.worksheet.information_sheet
	panel.register.difficulties.expert.pressed.emit()
	assert_true(port.calls.is_empty(), "The enabled current difficulty dismisses without resetting the board.")
	assert_null(panel.worksheet.information_sheet)
	assert_null(sheet.get_parent())
	assert_true(panel.worksheet.grid.has_focus())
	assert_eq(panel.worksheet.grid.mode, &"flag")
	assert_eq(panel.worksheet.grid.focused_index, 200)
	assert_eq(panel.worksheet.get_scroll(), pan)
	assert_eq(panel.public_view, port.view)
	panel.dock.buttons.assignments.pressed.emit()
	sheet = panel.worksheet.information_sheet
	assert_not_null(sheet)
	port.refused = true
	panel.register.difficulties.beginner.pressed.emit()
	assert_eq(port.calls, [{"difficulty":"beginner", "revision":0}])
	assert_same(panel.worksheet.information_sheet, sheet)
	assert_eq(panel.worksheet.grid.mode, &"flag")
	assert_eq(panel.worksheet.grid.focused_index, 200)
	assert_eq(panel.worksheet.get_scroll(), pan)
	port.refused = false
	port.next_view = _view("beginner")
	port.next_view.register.difficulty_enabled = ["beginner", "intermediate", "expert"]
	panel.register.difficulties.beginner.pressed.emit()
	assert_eq(port.calls.size(), 2)
	assert_null(panel.worksheet.information_sheet)
	assert_null(sheet.get_parent())
	assert_eq(panel.public_view.register.difficulty, "beginner")
	assert_eq(panel.worksheet.grid.mode, &"reveal")


func test_open_information_does_not_bypass_new_custody_or_unpublished_actions() -> void:
	var port := _port()
	var panel := _panel(port)
	panel.dock.buttons.rules.pressed.emit()
	var sheet: Control = panel.worksheet.information_sheet
	panel.dock.buttons.new_board.pressed.emit()
	panel.register.difficulties.expert.pressed.emit()
	assert_true(port.calls.is_empty())
	assert_same(panel.worksheet.information_sheet, sheet)
	var custody := port.view.duplicate(true)
	custody.board.custody = true
	custody.register.custody = true
	custody.actions = []
	for cell: Dictionary in custody.board.cells:
		cell.actions = []
		cell.inspectable = false
		cell.pressable = false
	assert_true(panel.present(custody))
	assert_same(panel.worksheet.information_sheet, sheet)
	assert_true(panel.dock.buttons.new_board.disabled)
	for button: Button in panel.register.difficulties.values():
		assert_true(button.disabled)
		button.pressed.emit()
	panel.dock.buttons.new_board.pressed.emit()
	assert_true(port.calls.is_empty())
	sheet.return_button.pressed.emit()
	assert_null(panel.worksheet.information_sheet)
	assert_eq(panel.public_view, custody)
	assert_eq(panel.worksheet.grid.focus_mode, Control.FOCUS_NONE)

func test_both_font_styles_keep_full_size_labels_and_board_reachable_across_120_presentations() -> void:
	var port := _port()
	var panel := _panel(port)
	var footer := Control.new()
	panel.get_parent().add_child(footer)
	var typography := preload("res://scripts/ui/UiTypography.gd")
	var original: Dictionary = port.view.duplicate(true)
	for external_footer: bool in [false,true]:
		panel.worksheet.set_footer_host(footer if external_footer else null)
		for font_style: String in ["pixel","readable"]:
			for locale: String in ["en","zh-CN","zh-HK","ja","ko"]:
				for percent: int in [100,125,150]:
					for large: bool in [false,true]:
						var context := "%s %s %d%% large=%s external=%s" % [font_style,locale,percent,large,external_footer]
						assert_true(panel.configure(locale,percent,large,&"after_hours",false,"standard",font_style),context)
						assert_true(panel.refresh(),context)
						var expected: Font = typography.font(locale,percent,font_style)
						assert_same(panel.register.theme.default_font,expected,context)
						assert_same(panel.dock.theme.default_font,expected,context)
						assert_same(panel.worksheet.grid.theme.default_font,expected,context)
						for button: Button in panel.register.difficulties.values():
							assert_eq(button._paragraph.get_line_count(),1,context)
							assert_true(Rect2(Vector2.ZERO,panel.register.size).encloses(Rect2(button.position,button.size)),context)
						for metric: Control in panel.register.metrics.values():
							assert_eq(metric.label_shape.paragraph.get_line_count(),1,context)
							assert_true(Rect2(Vector2.ZERO,panel.register.size).encloses(Rect2(metric.position,metric.size)),context)
						assert_gte(panel.worksheet.position.y,panel.register.size.y,context)
						assert_gt(panel.worksheet.size.y,0.0,context)
						assert_lte(panel.dock.position.y+panel.dock.size.y,float(panel.layout_height),context)
						await get_tree().process_frame
	assert_eq(port.view,original,"Changing reading presentation never changes the round.")
	assert_true(port.calls.is_empty())

func test_same_height_register_change_keeps_the_assignment_snapshot_and_rejects_invalid_facts() -> void:
	var panel := _panel(_port())
	var changed: Dictionary = panel.public_view.duplicate(true)
	changed.register.rounds = 1
	var measured: Dictionary = panel._measure(changed,"en",100,false,&"after_hours")
	assert_false(measured.is_empty())
	assert_true(changed.assignments.is_read_only())
	assert_true(changed.register.is_read_only())
	assert_same(panel._measure(changed,"en",100,false,&"after_hours"),measured)
	var invalid: Dictionary = changed.duplicate(true)
	invalid.register.rounds = "1"
	assert_true(panel._measure(invalid,"en",100,false,&"after_hours").is_empty())
	assert_eq(panel._measure(changed,"en",100,false,&"after_hours"),measured)

func test_foresight_updates_keep_panel_geometry_and_reject_invalid_values() -> void:
	var panel := _panel(_port())
	var measured: Dictionary = panel._measured_bands[panel.worksheet.view_controls_external]
	for score: Variant in [0, 12, null]:
		var view: Dictionary = panel.public_view.duplicate(true)
		view.register.foresight = score
		assert_true(panel.present(view))
		assert_same(panel._measured_bands[panel.worksheet.view_controls_external], measured)
		assert_eq(panel.register.public_view.foresight, score)
	for invalid: Variant in [-1, 0.0, "12"]:
		var view: Dictionary = panel.public_view.duplicate(true)
		view.register.foresight = invalid
		assert_false(panel.present(view))
		assert_null(panel.register.public_view.foresight)

func test_panel_applies_measured_dock_without_publishing_during_measurement() -> void:
	var panel := _panel(_port())
	var dock: Control = panel.dock
	var before: Button = dock.buttons.rules
	before.grab_focus()
	var next: Dictionary = panel._measure(panel.public_view,"ja",125,true,&"midnight")
	assert_false(next.is_empty())
	var plan: Dictionary = panel._measured_dock
	assert_same(dock.buttons.rules, before)
	assert_true(before.has_focus())
	assert_eq(dock.get_child_count(), 5)
	assert_true(panel.configure("ja",125,true,&"midnight"))
	assert_true(dock.buttons.rules.has_focus())
	assert_eq(dock.size, plan.size)
	for key: String in dock.buttons:
		assert_same(dock.buttons[key]._paragraph, plan.shapes[key].paragraph)
		assert_eq(dock.buttons[key].size.y, float(plan.height))
	var current: Button = dock.buttons.rules
	assert_false(panel.configure("ja", 175, true, &"midnight"))
	assert_same(dock.buttons.rules, current)
	assert_true(current.has_focus())
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(before))

func test_assignment_preflight_preserves_visible_sheet_and_last_valid_layout() -> void:
	var panel := _panel(_port())
	panel.dock.buttons.assignments.pressed.emit()
	var sheet: Control = panel.worksheet.information_sheet
	var previous: Array = sheet._claims
	var dock_plan: Dictionary = panel._measured_dock
	var changed: Dictionary = panel.public_view.duplicate(true)
	changed.assignments[3] = true
	var measured: Dictionary = panel._measure(changed,"en",100,false,&"after_hours")
	assert_false(measured.is_empty())
	assert_true(changed.assignments.is_read_only())
	assert_same(panel._measured_dock,dock_plan)
	for invalid: Array in [[true],[true,false,false,1,false,false,false,false,false]]:
		var rejected := {"assignments":invalid,"register":changed.register}
		assert_true(panel._measure(rejected,"en",100,false,&"after_hours").is_empty())
		assert_false(invalid.is_read_only())
		assert_same(panel._measure(changed,"en",100,false,&"after_hours"),measured)
		assert_false(sheet.present_assignments(invalid))
	assert_same(sheet._claims,previous)
	assert_true(panel.present(changed))
	assert_same(sheet._claims,changed.assignments)

func test_register_preflight_matches_published_height_without_changing_live_controls() -> void:
	var panel := _panel(_port())
	for locale: String in ["en","zh_CN","zh_HK","ja","ko"]:
		for percent: int in [100,125,150]:
			var register: Control = panel.register
			var previous: Theme = register.theme
			var before: Vector2 = register.size
			var view: Dictionary = panel.public_view.duplicate(true)
			var preview: Dictionary = panel._measure(view,locale,percent,true,&"midnight")
			assert_false(preview.is_empty())
			assert_true(view.register.is_read_only())
			assert_true(view.register.difficulty_enabled.is_read_only())
			assert_same(register.theme,previous)
			assert_eq(register.size,before)
			assert_true(panel.configure(locale,percent,true,&"midnight"))
			assert_eq(register.size.y,preview.register_height)
			assert_not_same(register.theme,panel.dock.theme)

func test_assignment_preflight_keeps_only_sizes_and_replaces_them_on_scale_change() -> void:
	var panel := _panel(_port())
	var view: Dictionary = panel.public_view
	assert_true(panel.configure("ko",125,true,&"midnight"))
	var sizes: Dictionary = panel._assignment_sizes
	assert_eq(sizes.size(),2)
	var changed: Dictionary = view.duplicate(true)
	changed.assignments[3] = true
	assert_false(panel._measure(changed,"ko",125,true,&"midnight").is_empty())
	assert_same(panel._assignment_sizes,sizes)
	assert_false(panel._measure(view,"ko",125,true,&"midnight").is_empty())
	for rows: Dictionary in sizes.values():
		assert_eq(rows.size(),10)
		for row: Dictionary in rows.values():
			assert_eq(row.keys(),["minimum"])
			assert_eq(typeof(row.minimum),TYPE_VECTOR2)
	assert_false(panel._measure(view,"ko",150,true,&"midnight").is_empty())
	assert_not_same(panel._assignment_sizes,sizes)
	assert_true(panel._measure(view,"ko",175,true,&"midnight").is_empty())
	assert_true(panel.configure("ko",125,true,&"midnight"))
	assert_not_same(panel._assignment_sizes,sizes)
