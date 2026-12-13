extends Control

const MINESWEEPER_THEME := preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd")
const ORDINARY_APERTURE := Rect2(12,12,24,24)
const LARGE_APERTURE := Rect2(16,16,32,32)
const KEYS := ["index","face","mark","number","bracketed","inspectable","pressable","actions"]
const MARKS := ["none","flag","mine","exploded","correct_flag","incorrect_flag","marked_mine","marked_flag"]
const ACTIONS := ["reveal","chord","flag","unflag","activate"]
const COVERED_ACTIONS := [[], ["reveal"], ["flag"], ["reveal", "flag"]]
const FLAGGED_ACTIONS := [[], ["unflag"]]
const MARKED_ACTIONS := [[], ["activate"]]
const NUMBERED_ACTIONS := [[], ["chord"]]
const A11Y := {
	"en":{"none":"","flag":"Flag","mine":"Mine","exploded":"Exploded mine","correct_flag":"Correct flag","incorrect_flag":"Incorrect flag","marked_mine":"Marked mine","marked_flag":"Marked flag"},
	"zh-CN":{"none":"","flag":"旗帜","mine":"地雷","exploded":"爆炸的地雷","correct_flag":"正确旗帜","incorrect_flag":"错误旗帜","marked_mine":"标记地雷","marked_flag":"标记旗帜"},
	"zh-HK":{"none":"","flag":"旗幟","mine":"地雷","exploded":"爆炸的地雷","correct_flag":"正確旗幟","incorrect_flag":"錯誤旗幟","marked_mine":"標記地雷","marked_flag":"標記旗幟"},
	"ja": {"none": "", "flag": "旗", "mine": "地雷", "exploded": "爆発した地雷", "correct_flag": "正しい旗", "incorrect_flag": "誤った旗", "marked_mine": "印付きの地雷", "marked_flag": "印付きの旗"},
	"ko": {"none": "", "flag": "깃발", "mine": "지뢰", "exploded": "폭발한 지뢰", "correct_flag": "올바른 깃발", "incorrect_flag": "잘못된 깃발", "marked_mine": "표시된 지뢰", "marked_flag": "표시된 깃발"},
}

static var _ordinary_pennant := PackedVector2Array([
	ORDINARY_APERTURE.position + 2 * Vector2(5,2),
	ORDINARY_APERTURE.position + 2 * Vector2(10,4),
	ORDINARY_APERTURE.position + 2 * Vector2(5,6)])
static var _large_pennant := PackedVector2Array([
	LARGE_APERTURE.position + 2 * Vector2(6,2),
	LARGE_APERTURE.position + 2 * Vector2(13,5),
	LARGE_APERTURE.position + 2 * Vector2(6,7)])

var _scene_presentation := false
var public_cell: Dictionary = {}
var focused := false
var hovered := false
var pressed := false
var _locale := "en"
var _large := false

func _ready() -> void:
	set_notify_transform(true)
	get_viewport().size_changed.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_resize()

func configure(locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours",
		high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: int = 1) -> bool:
	return _configure_context(locale, percent, large, palette, high_contrast, colour_preset, font_style, day, false)

func configure_scene(locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> bool:
	return _configure_context(locale, percent, large, palette, high_contrast, colour_preset, font_style, null, true)

func _configure_context(locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: Variant = 1, scene: bool = false) -> bool:
	locale = locale.replace("_","-")
	var candidate: Theme = MINESWEEPER_THEME._build_context(locale,percent,palette,high_contrast,colour_preset,font_style,day, scene)
	return _apply_context(candidate, locale, large, scene)

func _apply_context(candidate: Theme, locale: String, large: bool, scene: bool) -> bool:
	if candidate == null or (_scene_presentation and not scene): return false
	_locale = locale
	_large = large
	_scene_presentation = scene
	theme = candidate
	_resize()
	_update_accessibility()
	queue_redraw()
	return true

func present(cell: Dictionary) -> bool:
	if not validate(cell): return false
	_present_validated(cell)
	return true

func _present_validated(cell: Dictionary) -> void:
	var unchanged := public_cell.is_read_only() and public_cell == cell
	public_cell = cell
	set_contact(focused,hovered,pressed)
	if not unchanged:
		_update_accessibility()
		queue_redraw()

static func validate(cell: Dictionary) -> bool:
	if cell.size() != KEYS.size(): return false
	for key: String in KEYS:
		if not cell.has(key): return false
	if typeof(cell.index) != TYPE_INT or cell.index < 0 or typeof(cell.face) != TYPE_STRING or cell.face not in ["covered","revealed"]: return false
	if typeof(cell.mark) != TYPE_STRING or cell.mark not in MARKS or typeof(cell.number) != TYPE_INT or cell.number < 0 or cell.number > 8: return false
	for key: String in ["bracketed","inspectable","pressable"]:
		if typeof(cell[key]) != TYPE_BOOL: return false
	if typeof(cell.actions) != TYPE_ARRAY or cell.actions.size() > 2 or cell.pressable != not cell.actions.is_empty(): return false
	for action: Variant in cell.actions:
		if typeof(action) != TYPE_STRING or action not in ACTIONS: return false
	if cell.pressable and not cell.inspectable: return false
	return _valid_content(cell)

func set_hovered(value: bool) -> void:
	set_contact(focused,value,pressed)

func set_contact(next_focused: bool, next_hovered: bool, next_pressed: bool) -> void:
	if not (next_focused or next_hovered or next_pressed or focused or hovered or pressed): return
	var inspectable: bool = public_cell.get("inspectable",false)
	var pressable: bool = public_cell.get("pressable",false)
	next_focused = next_focused and inspectable
	next_pressed = next_pressed and pressable
	next_hovered = next_hovered and inspectable and not next_pressed
	if focused == next_focused and pressed == next_pressed and hovered == next_hovered: return
	focused = next_focused
	pressed = next_pressed
	hovered = next_hovered
	queue_redraw()

static func _valid_content(cell: Dictionary) -> bool:
	if cell.face == "covered":
		if cell.number != 0 or cell.mark in ["mine","exploded","marked_mine"]: return false
		if cell.bracketed and cell.mark not in ["none","flag"]: return false
		match cell.mark:
			"none": return cell.actions in COVERED_ACTIONS
			"flag": return cell.actions in FLAGGED_ACTIONS
			"marked_flag": return cell.actions in MARKED_ACTIONS
	else:
		if cell.bracketed or cell.mark in ["flag","correct_flag","incorrect_flag","marked_flag"]: return false
		if cell.mark != "none" and cell.number != 0: return false
		if cell.mark == "none" and cell.number > 0: return cell.actions in NUMBERED_ACTIONS
		if cell.mark == "marked_mine": return cell.actions in MARKED_ACTIONS
	return cell.actions.is_empty()

func _resize() -> void:
	custom_minimum_size = Vector2.ONE*(64 if _large else 48)
	size = custom_minimum_size

func _update_accessibility() -> void:
	var facts: Array[String] = []
	if not public_cell.is_empty():
		if public_cell.number > 0: facts.append(str(public_cell.number))
		if public_cell.mark != "none": facts.append(A11Y[_locale][public_cell.mark])
	accessibility_name = ", ".join(facts)

func _draw() -> void:
	if public_cell.is_empty(): return
	var covered: bool = public_cell.face == "covered"
	var face: Color = _role(&"controlled_face") if covered else _role(&"paper")
	var structure: Color = _role(&"dark_registration") if covered else _role(&"paper_structure")
	draw_rect(Rect2(Vector2.ZERO,size),face)
	var rendered_transform := get_viewport().get_stretch_transform()*get_global_transform_with_canvas()
	var rendered_scale := rendered_transform.get_scale().abs()
	var stroke := maxf(2.0,1.0/maxf(0.001,minf(rendered_scale.x,rendered_scale.y)))
	draw_rect(Rect2(Vector2.ONE*stroke/2.0,size-Vector2.ONE*stroke),structure,false,stroke)
	if covered: draw_rect(Rect2(2,size.y-4,size.x-4,2),_role(&"habitat"))
	if public_cell.mark != "none" or public_cell.number > 0:
		_draw_public_mark(covered)
	if public_cell.bracketed: _draw_brackets(_aperture(),_role(&"dark_mark"))
	if pressed: draw_rect(Rect2(size.x-4,4,2,size.y-8),structure)
	elif hovered: draw_rect(Rect2(2,4,2,size.y-8),structure)
	if focused:
		var outer: Color = _role(&"dark_focus_outer") if covered else _role(&"paper_focus_outer")
		var inner: Color = _role(&"dark_focus_inner") if covered else _role(&"paper_focus_inner")
		draw_rect(Rect2(2,2,size.x-4,size.y-4),outer,false,2)
		draw_rect(Rect2(6,6,size.x-12,size.y-12),inner,false,2)

func _aperture() -> Rect2:
	return LARGE_APERTURE if _large else ORDINARY_APERTURE

func _draw_public_mark(covered: bool) -> void:
	var aperture := _aperture()
	var ink: Color = _role(&"dark_mark") if covered else _role(&"paper_mark")
	var separation: Color = _role(&"dark_separation") if covered else _role(&"paper")
	match public_cell.mark:
		"flag","correct_flag","incorrect_flag","marked_flag": _draw_flag(aperture,ink,separation)
		"mine","exploded","marked_mine": _draw_mine(aperture,ink,public_cell.mark == "exploded")
	if public_cell.mark == "correct_flag": draw_rect(aperture.grow(-2),ink,false,2)
	elif public_cell.mark == "incorrect_flag":
		draw_line(aperture.position+Vector2(2,2),aperture.end-Vector2(2,2),ink,2)
		draw_line(Vector2(aperture.end.x-2,aperture.position.y+2),Vector2(aperture.position.x+2,aperture.end.y-2),ink,2)
	elif public_cell.mark in ["marked_mine","marked_flag"]:
		_draw_marked_frame(aperture,ink)
	if public_cell.number > 0:
		var text: String = str(public_cell.number)
		var font: Font = get_theme_default_font()
		var font_size: int = _numeral_font_size()
		var measure: Vector2 = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)
		var ascent: float = font.get_ascent(font_size)
		var descent: float = font.get_descent(font_size)
		var baseline: Vector2 = aperture.position+Vector2((aperture.size.x-measure.x)/2.0,(aperture.size.y-ascent-descent)/2.0+ascent)
		baseline = (baseline/2.0).round()*2.0
		if font.get_font_name().begins_with("Source Han Sans"): baseline.y -= 2
		draw_string(font,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,ink)

func _numeral_font_size() -> int:
	return get_theme_default_font_size()

func _draw_flag(a: Rect2, ink: Color, separation: Color) -> void:
	var large: bool = a.size.x == 32
	var mast: Rect2 = Rect2(5,2,1,11) if large else Rect2(4,2,1,8)
	draw_rect(_native_rect(a,mast),ink)
	draw_primitive(_large_pennant if large else _ordinary_pennant, PackedColorArray([ink,ink,ink]), PackedVector2Array())
	var cut_a: Vector2 = Vector2(6,3) if large else Vector2(5,3)
	var cut_b: Vector2 = Vector2(10,5) if large else Vector2(8,4)
	draw_line(a.position+cut_a*2,a.position+cut_b*2,separation,2)
	draw_rect(_native_rect(a,Rect2(3,13,7,1) if large else Rect2(2,10,7,1)),ink)

func _draw_mine(a: Rect2, ink: Color, exploded: bool) -> void:
	var n: int = 16 if a.size.x == 32 else 12
	var center: Vector2 = Vector2(n/2,n/2)
	draw_rect(_native_rect(a,Rect2(center-Vector2(2,2),Vector2(4,4))),ink)
	if exploded:
		for direction: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(a.position+(center+direction*3)*2,a.position+(center+direction*(n/2-1))*2,ink,2)

func _draw_brackets(a: Rect2, ink: Color) -> void:
	var n: int = 16 if a.size.x == 32 else 12
	var arm: int = 4 if n == 16 else 3
	for corner: Vector2 in [Vector2(1,1),Vector2(n-1,1),Vector2(n-1,n-1),Vector2(1,n-1)]:
		var inward := Vector2(1 if corner.x == 1 else -1,1 if corner.y == 1 else -1)
		draw_line(a.position+corner*2,a.position+(corner+Vector2(inward.x*arm,0))*2,ink,2)
		draw_line(a.position+corner*2,a.position+(corner+Vector2(0,inward.y*arm))*2,ink,2)

func _draw_marked_frame(a: Rect2, ink: Color) -> void:
	var n: int = 16 if a.size.x == 32 else 12
	draw_rect(_native_rect(a,Rect2(1,1,n-2,n-2)),ink,false,2)
	draw_rect(_native_rect(a,Rect2(3,3,n-6,n-6)),ink,false,2)
	draw_rect(_native_rect(a,Rect2(n-4,1,3,2)),ink)

func _native_rect(aperture: Rect2, native: Rect2) -> Rect2:
	return Rect2(aperture.position+native.position*2,native.size*2)

func _role(role: StringName) -> Color:
	return get_theme_color(role,&"Minesweeper")

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED: queue_redraw()
