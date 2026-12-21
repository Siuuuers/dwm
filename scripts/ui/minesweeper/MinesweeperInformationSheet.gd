extends Control

signal return_requested()

const MS_THEME := preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd")
const COPY := preload("res://scripts/ui/minesweeper/MinesweeperChromeCopy.gd")
const ROW := preload("res://scripts/ui/minesweeper/MinesweeperSheetRow.gd")
const RETURN := preload("res://scripts/ui/minesweeper/MinesweeperActionButton.gd")
const RAIL := preload("res://scripts/ui/minesweeper/MinesweeperScrollRail.gd")

var _scene_presentation := false
var rows: Array[Control] = []
var body: Control
var document: Control
var return_button: Button
var rail: Control
var kind := ""
var _claims: Array = []
var _host := "desktop_app"
var _locale := "en"
var _large := false
var _high_contrast := false
var _band := Vector2i(400,246)
var _scroll := 0
var _extent := 0
var _page := 0
var _heading: Label
var _pending_rules := {}
var _restoring_focus := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	clip_contents = true

func configure(host: String = "desktop_app", locale: String = "en", percent: int = 100,
		large: bool = false, palette: StringName = &"after_hours", native_band: Vector2i = Vector2i.ZERO,
		high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: int = 1) -> bool:
	return _configure_context(host, locale, percent, large, palette, native_band, high_contrast, colour_preset, font_style, day, false)

func configure_scene(host: String = "desktop_app", locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours", native_band: Vector2i = Vector2i.ZERO, high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> bool:
	return _configure_context(host, locale, percent, large, palette, native_band, high_contrast, colour_preset, font_style, null, true)

func _configure_context(host: String = "desktop_app", locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours", native_band: Vector2i = Vector2i.ZERO, high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: Variant = 1, scene: bool = false) -> bool:
	if _scene_presentation and not scene: return false
	if host not in ["desktop_app","canonical_solo","canonical_pair"]: return false
	if kind == "assignments" and host != "desktop_app": return false
	locale = locale.replace("_","-")
	var next_theme := MS_THEME._build_context(locale,percent,palette,high_contrast,colour_preset,font_style,day, scene)
	var band := native_band
	if band == Vector2i.ZERO: band = Vector2i(400 if host == "desktop_app" else 480,232 if large else 246)
	if next_theme == null or band.x <= 16 or (host == "desktop_app" and band.x != 400) or band.y <= 0: return false
	var measured := _compose(next_theme,band,large,locale,"rules" if kind.is_empty() else kind,_claims)
	if measured.is_empty(): return false
	_host = host
	_locale = locale
	_large = large
	_high_contrast = high_contrast
	_band = band
	_scene_presentation = scene
	theme = next_theme
	custom_minimum_size = Vector2(band*2)
	size = custom_minimum_size
	if kind.is_empty(): _pending_rules = measured
	else: _install(measured,false)
	queue_redraw()
	return true

func present_rules() -> bool:
	return _present("rules",[])

func present_assignments(claimed: Array) -> bool:
	if _host != "desktop_app": return false
	return _present("assignments",claimed)

static func valid_claims(claimed: Array) -> bool:
	if claimed.size() != 9: return false
	for status: Variant in claimed:
		if typeof(status) != TYPE_BOOL: return false
	return true

func _present(next_kind: String, claimed: Array) -> bool:
	if theme == null: return false
	var measured := _pending_rules if next_kind == "rules" and not _pending_rules.is_empty() else _compose(theme,_band,_large,_locale,next_kind,claimed)
	if measured.is_empty(): return false
	var new_sheet: bool = kind != next_kind
	kind = next_kind
	claimed.make_read_only()
	_claims = claimed
	_pending_rules = {}
	_install(measured,new_sheet)
	return true

static func _compose(next_theme: Theme, band: Vector2i, large: bool, locale: String, next_kind: String,
		claimed: Array, sizes: Variant = null) -> Dictionary:
	var copy: Dictionary = COPY.get_copy(locale)
	var target := 32 if large else 24
	var button := RETURN.measure_button(copy["return"],next_theme,large,128)
	if button.is_empty(): return {}
	var heading_height := maxi(target,ceili((next_theme.default_font.get_height(next_theme.default_font_size)+8)/2.0))
	var footer_height := int(button.minimum.y/2)+8
	var body_top := 8+heading_height+4
	var footer_top := band.y-8-footer_height
	var page := footer_top-4-body_top
	var row_width := (band.x-16)*2
	var text_rows: Array = copy.facts if next_kind == "rules" else []
	if next_kind == "assignments":
		if not valid_claims(claimed): return {}
		for index in 9:
			text_rows.append(copy.requirements[index]+" — "+copy.claimed if claimed[index] else copy.requirements[index]+" — "+copy.unclaimed)
	if page < target: return {}
	var measured_rows: Array[Dictionary] = []
	var extent := 0
	for text_value: String in text_rows:
		var row := _measure_row(text_value,next_theme,row_width,target*2,sizes)
		if row.is_empty(): return {}
		measured_rows.append(row)
		extent += int(row.minimum.y/2)
	var overflow := extent > page
	if overflow:
		row_width -= (24 if large else 12)*2
		extent = 0
		for index in text_rows.size():
			var narrow := _measure_row(text_rows[index],next_theme,row_width,target*2,sizes)
			if not narrow.is_empty(): measured_rows[index] = narrow
			if measured_rows[index].minimum.y > page*2: return {}
			extent += int(measured_rows[index].minimum.y/2)
	return {"rows":measured_rows,"button":button,"title":copy[next_kind],"heading":heading_height,
		"body_top":body_top,"footer_top":footer_top,"page":page,"extent":extent,"row_width":row_width,"overflow":overflow}

static func _measure_row(text: String, next_theme: Theme, width: int, minimum: int, sizes: Variant) -> Dictionary:
	if sizes == null: return ROW.measure_row(text,next_theme,width,minimum)
	if not sizes.has(width): sizes[width] = {}
	var rows_by_text: Dictionary = sizes[width]
	if not rows_by_text.has(text):
		var row := ROW.measure_row(text,next_theme,width,minimum)
		rows_by_text[text] = {} if row.is_empty() else {"minimum":row.minimum}
	return rows_by_text[text]

func _install(measured: Dictionary, reset: bool) -> void:
	if _heading == null:
		_heading = Label.new()
		_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_heading.position = Vector2(16,16)
		_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_heading)
		body = Control.new()
		body.clip_contents = true
		body.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(body)
		document = Control.new()
		document.mouse_filter = Control.MOUSE_FILTER_PASS
		body.add_child(document)
		return_button = RETURN.new()
		add_child(return_button)
		return_button.pressed.connect(func(): return_requested.emit())
	_heading.text = measured.title
	_heading.size = Vector2((_band.x-16)*2,measured.heading*2)
	_heading.add_theme_color_override("font_color",theme.get_color(&"primary_paper_copy",&"Minesweeper"))
	accessibility_name = measured.title
	body.position = Vector2(16,measured.body_top*2)
	body.size = Vector2(measured.row_width,measured.page*2)
	document.size = Vector2(measured.row_width,measured.extent*2)
	while rows.size() > measured.rows.size():
		var extra: Control = rows.pop_back()
		document.remove_child(extra)
		extra.queue_free()
	var y := 0.0
	for index in measured.rows.size():
		if index == rows.size():
			var added: Control = ROW.new()
			rows.append(added)
			document.add_child(added)
			added.focus_entered.connect(_reveal_row.bind(index))
		var row := rows[index]
		row.apply_row(measured.rows[index])
		if not row.is_inside_tree(): row.size.x = (_band.x-16)*2
		row.position = Vector2(0,y)
		y += row.custom_minimum_size.y
	return_button.apply_button(measured.button)
	return_button.position = Vector2((_band.x-72)*2,(measured.footer_top+4)*2)
	_extent = measured.extent
	_page = measured.page
	_scroll = 0 if reset else clampi(_scroll,0,maxi(0,_extent-_page))
	if measured.overflow:
		if rail == null:
			rail = RAIL.new()
			add_child(rail)
			rail.theme_type_variation = &"Minesweeper"
			rail.scroll_requested.connect(set_scroll)
		for pair: Array in [[&"controlled_face",&"paper"],[&"dark_registration",&"paper_structure"],[&"dark_scroll_thumb",&"paper_scroll_thumb"],[&"dark_separation",&"paper_structure"],[&"dark_focus_outer",&"paper_focus_outer"],[&"dark_focus_inner",&"paper_focus_inner"]]:
			rail.add_theme_color_override(pair[0], theme.get_color(pair[1], &"Minesweeper"))
		rail.configure(true,_locale,theme,_large)
	elif rail != null:
		remove_child(rail)
		rail.queue_free()
		rail = null
	_update_scroll()
	var previous: Control = return_button
	for row in rows:
		_link_focus(previous, row)
		previous = row
	if rail != null:
		_link_focus(previous, rail)
		previous = rail
	_link_focus(previous, return_button)
	if is_visible_in_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if reset or focused == null or not is_ancestor_of(focused):
			_restoring_focus = not reset
			rows[0].grab_focus()
			_restoring_focus = false
	queue_redraw()

static func _link_focus(previous: Control, next: Control) -> void:
	previous.focus_next = previous.get_path_to(next)
	previous.focus_neighbor_bottom = previous.focus_next
	next.focus_previous = next.get_path_to(previous)
	next.focus_neighbor_top = next.focus_previous
	next.focus_neighbor_left = next.get_path_to(next)
	next.focus_neighbor_right = next.focus_neighbor_left


func get_scroll() -> int:
	return _scroll

func set_scroll(value: int) -> void:
	if document == null: return
	_scroll = clampi(value,0,maxi(0,_extent-_page))
	_update_scroll()

func _update_scroll() -> void:
	document.position.y = -_scroll*2
	if rail == null: return
	var target := 24 if _large else 12
	var rect := Rect2i(_band.x-8-target,int(body.position.y/2),target,_page)
	var length := maxi(target,floori(float(_page*_page)/_extent))
	var leading := floori(float((_page-length)*_scroll)/(_extent-_page))
	var thumb := Rect2i(rect.position+Vector2i(0,leading),Vector2i(target,length))
	rail.present({"rect":rect,"thumb":thumb},_extent-_page,_scroll,_page,true)

func _reveal_row(index: int) -> void:
	if _restoring_focus: return
	var row := rows[index]
	var leading := int(row.position.y/2)
	var trailing := int((row.position.y+row.size.y)/2)
	if leading < _scroll: set_scroll(leading)
	elif trailing > _scroll+_page: set_scroll(trailing-_page)

func _gui_input(event: InputEvent) -> void:
	if body == null or not event is InputEventMouseButton or not event.pressed: return
	if not Rect2(body.position,body.size).has_point(event.position): return
	var step := 32 if _large else 24
	if event.button_index == MOUSE_BUTTON_WHEEL_UP: set_scroll(_scroll-step)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: set_scroll(_scroll+step)
	else: return
	accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or kind.is_empty() or not event.is_pressed(): return
	if event is InputEventKey and event.echo: return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or not is_ancestor_of(focus): return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_requested.emit()
	elif event.is_action_pressed("ui_page_up") or event.is_action_pressed("ui_page_down"):
		set_scroll(_scroll+(-_page if event.is_action_pressed("ui_page_up") else _page))
		get_viewport().set_input_as_handled()

func _draw() -> void:
	if theme == null: return
	var paper := theme.get_color(&"paper",&"Minesweeper")
	if not _high_contrast: paper.a = 0.82
	draw_rect(Rect2(Vector2.ZERO,size),paper)
