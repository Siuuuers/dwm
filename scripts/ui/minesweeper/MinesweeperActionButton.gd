extends Button

const ROW := preload("res://scripts/ui/minesweeper/MinesweeperSheetRow.gd")
const MIN_WIDTH := 80
const MAX_WIDTH := 480
const ROLES := [&"controlled_face",&"primary_dark_copy",&"dark_registration",&"dark_focus_outer",&"dark_focus_inner",&"selected_plane",&"selected_ink",&"filed_focus_outer",&"filed_focus_inner"]

var public_copy := ""
var selected := false
var _paragraph: TextParagraph
var _baselines := PackedFloat32Array()
var _text_height := 0.0
var _inset := 6


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())


func _ready() -> void:
	for event: Signal in [focus_entered,focus_exited,mouse_entered,mouse_exited,button_down,button_up]:
		event.connect(queue_redraw)


func _enter_tree() -> void:
	update_minimum_size()
	size = custom_minimum_size


static func single_line_width(copy: String, next_theme: Theme, large: bool) -> int:
	var padding := 24 if large else 20
	var measured := ROW.measure_copy(copy,next_theme,MAX_WIDTH-padding)
	if measured.is_empty() or measured.paragraph.get_line_count() != 1: return 0
	return maxi(MIN_WIDTH,int(ceilf((measured.paragraph.get_line_width(0)+padding)/2.0))*2)

func configure(copy: String, next_theme: Theme, large: bool, width_logical: int = 128) -> bool:
	var measured := measure_button(copy, next_theme, large, width_logical, toggle_mode)
	if measured.is_empty(): return false
	apply_button(measured)
	return true


static func measure_button(copy: String, next_theme: Theme, large: bool, width_logical: int, toggle: bool = false) -> Dictionary:
	if next_theme == null or width_logical < MIN_WIDTH or width_logical > MAX_WIDTH or width_logical % 2 != 0: return {}
	for role: StringName in ROLES:
		if not next_theme.has_color(role,&"Minesweeper"): return {}
	var inset: int = 8 if large else 6
	var measured: Dictionary = ROW.measure_copy(copy,next_theme,width_logical-inset*2-8)
	if measured.is_empty(): return {}
	var height := 64 if large else 48
	measured.minimum = Vector2(width_logical, height if toggle else maxf(height, measured.height + inset * 2 + 4))
	measured.inset = inset
	measured.copy = copy
	measured.theme = next_theme
	return measured


func apply_button(measured: Dictionary) -> void:
	public_copy = measured.copy
	theme = measured.theme
	_paragraph = measured.paragraph
	_baselines = measured.baselines
	_text_height = measured.height
	_inset = measured.inset
	text = ""
	accessibility_name = public_copy
	custom_minimum_size = measured.minimum
	update_minimum_size()
	size = custom_minimum_size
	queue_redraw()


func present_state(enabled: bool, next_selected: bool) -> void:
	selected = next_selected
	if toggle_mode: set_pressed_no_signal(selected)
	disabled = not enabled
	focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	if not enabled and is_inside_tree(): release_focus()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		accept_event()
	elif event is InputEventMouseButton and event.double_click:
		accept_event()


func _face_rect() -> Rect2:
	return Rect2(Vector2.ONE*_inset,size-Vector2.ONE*_inset*2)


func _draw() -> void:
	if _paragraph == null: return
	var face: Rect2 = _face_rect()
	var ink: Color = _role(&"selected_ink" if selected else &"primary_dark_copy")
	var structure: Color = _role(&"selected_ink" if selected else &"dark_registration")
	draw_rect(face,_role(&"selected_plane" if selected else &"controlled_face"))
	draw_rect(face.grow(-1),structure,false,2)
	if selected:
		draw_rect(Rect2(face.end.x-4,face.position.y+2,2,face.size.y-4),structure)
	if disabled:
		draw_rect(Rect2(face.position.x,size.y-4,face.size.x,2),_role(&"dark_registration"))
	if not disabled:
		if is_pressed():
			draw_rect(Rect2(face.position+Vector2(4,4),Vector2(face.size.x-8,2)),structure)
		elif is_hovered():
			draw_rect(Rect2(face.position+Vector2(2,4),Vector2(2,face.size.y-8)),structure)
	if toggle_mode: _draw_flag(ink)
	else: _draw_copy(ink)
	if has_focus() and not disabled:
		draw_rect(Rect2(Vector2.ONE,size-Vector2(2,2)),_role(&"filed_focus_outer" if selected else &"dark_focus_outer"),false,2)
		draw_rect(Rect2(Vector2(4,4),size-Vector2(8,8)),_role(&"filed_focus_inner" if selected else &"dark_focus_inner"),false,2)


func _draw_copy(ink: Color) -> void:
	var top: float = floorf((size.y-_text_height)/4.0)*2.0
	for line: int in _paragraph.get_line_count():
		var x: float = floorf((size.x-_paragraph.get_line_width(line))/4.0)*2.0
		_paragraph.draw_line(get_canvas_item(),Vector2(x,top+_baselines[line]-_paragraph.get_line_ascent(line)),line,ink)


func _role(role: StringName) -> Color:
	return get_theme_color(role,&"Minesweeper")



func _draw_flag(ink: Color) -> void:
	var origin := Vector2(floorf(size.x / 2.0) - 10, floorf(size.y / 2.0) - 12)
	var flag := PackedVector2Array([origin, origin + Vector2(22, 0), origin + Vector2(16, 8), origin + Vector2(22, 16), origin + Vector2(0, 16)])
	if selected:
		draw_colored_polygon(flag, ink)
	else:
		flag.append(origin)
		draw_polyline(flag, ink, 2.0, true)
	draw_line(origin, origin + Vector2(0, 27), ink, 2.0, true)
	draw_line(origin + Vector2(-5, 27), origin + Vector2(6, 27), ink, 2.0, true)
