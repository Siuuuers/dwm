extends Control

signal difficulty_requested(difficulty: StringName)

const BUTTON := preload("res://scripts/ui/minesweeper/MinesweeperActionButton.gd")
const TEXT := preload("res://scripts/ui/minesweeper/MinesweeperSheetRow.gd")
const MS_THEME := preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd")
const COPY := preload("res://scripts/ui/minesweeper/MinesweeperChromeCopy.gd")
const TIERS := ["beginner","intermediate","expert"]
const COMMON := ["mine_estimate","foresight","no_flag","custody"]
const DESKTOP := ["difficulty","rounds","difficulty_enabled"]

class Metric extends Control:
	var label_shape: Dictionary
	var value_shape: Dictionary
	var value_font: FontVariation
	var label_copy := ""
	var value_copy := ""
	var trailing_rule := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	static func measure(label: String, value: String, next_theme: Theme, width: int, previous: Metric) -> Dictionary:
		var label_result: Dictionary
		var font: FontVariation
		if previous != null:
			label_result = previous.label_shape
			font = previous.value_font
		else:
			label_result = TEXT.measure_copy(label,next_theme,width-16)
			if label_result.is_empty(): return {}
			font = FontVariation.new()
			font.base_font = next_theme.default_font
			if font.base_font is FontVariation:
				font.variation_face_index = (font.base_font as FontVariation).variation_face_index
			elif font.base_font is FontFile:
				font.variation_face_index = (font.base_font as FontFile).get_face_index(0)
			font.opentype_features = {"tnum":1}
		var value_result: Dictionary = TEXT.measure_copy(value,next_theme,width-16,font)
		if value_result.is_empty(): return {}
		return {"label":label,"value":value,"theme":next_theme,"width":width,
			"font":font,"label_shape":label_result,"value_shape":value_result,
			"height":label_result.height+value_result.height+16}

	func apply(measured: Dictionary) -> void:
		theme = measured.theme
		value_font = measured.font
		label_shape = measured.label_shape
		value_shape = measured.value_shape
		label_copy = measured.label
		value_copy = measured.value
		custom_minimum_size = Vector2(measured.width,measured.height)
		size = custom_minimum_size
		queue_redraw()

	func content_height() -> float:
		return label_shape.height+value_shape.height+16

	func _draw_shape(shape: Dictionary, y: float, color: Color) -> void:
		var paragraph: TextParagraph = shape.paragraph
		for line in paragraph.get_line_count():
			var x := floorf((size.x-paragraph.get_line_width(line))/4.0)*2.0
			paragraph.draw_line(get_canvas_item(),Vector2(x,y+shape.baselines[line]-paragraph.get_line_ascent(line)),line,color)

	func _draw() -> void:
		if label_shape.is_empty(): return
		draw_rect(Rect2(Vector2.ZERO,size),theme.get_color(&"controlled_face",&"Minesweeper"))
		var top := floorf((size.y-label_shape.height-value_shape.height-4)/4.0)*2.0
		_draw_shape(label_shape,top,theme.get_color(&"secondary_dark_copy",&"Minesweeper"))
		_draw_shape(value_shape,top+label_shape.height+4,theme.get_color(&"primary_dark_copy",&"Minesweeper"))
		var rule := theme.get_color(&"dark_registration",&"Minesweeper")
		draw_rect(Rect2(0,size.y-2,size.x,2),rule)
		if trailing_rule: draw_rect(Rect2(size.x-2,0,2,size.y),rule)

var _scene_presentation := false
var difficulties: Dictionary = {}
var metrics: Dictionary = {}
var public_view: Dictionary = {}
var _pending_layout: Dictionary = {}
var _host := "desktop_app"
var _locale := "en"
var _large := false

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

func configure(host: String = "desktop_app", locale: String = "en", percent: int = 100,
		large: bool = false, palette: StringName = &"after_hours",
		high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: int = 1) -> bool:
	return _configure_context(host, locale, percent, large, palette, high_contrast, colour_preset, font_style, day, false)

func configure_scene(host: String = "desktop_app", locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel") -> bool:
	return _configure_context(host, locale, percent, large, palette, high_contrast, colour_preset, font_style, null, true)

func _configure_context(host: String = "desktop_app", locale: String = "en", percent: int = 100, large: bool = false, palette: StringName = &"after_hours", high_contrast: bool = false, colour_preset: String = "standard", font_style: String = "pixel", day: Variant = 1, scene: bool = false) -> bool:
	if _scene_presentation and not scene: return false
	if host not in ["desktop_app","canonical_solo","canonical_pair"]: return false
	var next_theme := MS_THEME._build_context(locale,percent,palette,high_contrast,colour_preset,font_style,day, scene)
	if next_theme == null or (not public_view.is_empty() and (host == "desktop_app") != (_host == "desktop_app")): return false
	var measured: Dictionary = {}
	if not public_view.is_empty():
		measured = _compose(public_view,next_theme,host,locale,large)
		if measured.is_empty(): return false
	_pending_layout = {}
	_host = host
	_locale = locale.replace("_","-")
	_large = large
	_scene_presentation = scene
	theme = next_theme
	if not measured.is_empty(): _install(measured)
	return true

func present(view: Dictionary) -> bool:
	var measured := _prepare(view)
	if measured.is_empty(): return false
	public_view = view
	if measured.get("reuse", false):
		for key: String in difficulties:
			_present_difficulty(key, difficulties[key])
	else:
		_install(measured)
	return true

func measure_height(view: Dictionary) -> int:
	var measured := _prepare(view)
	if measured.is_empty(): return 0
	if not measured.get("reuse", false):
		measured["view"] = view
		measured["theme"] = theme
		_pending_layout = measured
	return measured.height

func _prepare(view: Dictionary) -> Dictionary:
	if theme == null or not _valid(view): return {}
	if is_same(view, _pending_layout.get("view")) and theme == _pending_layout.theme: return _pending_layout
	var measured: Dictionary
	if not public_view.is_empty() and metrics.mine_estimate.theme == theme \
			and public_view.mine_estimate == view.mine_estimate and public_view.get("rounds") == view.get("rounds"):
		measured = {"reuse": true, "height": int(custom_minimum_size.y)}
	else:
		measured = _compose(view,theme,_host,_locale,_large)
	if not measured.is_empty(): _freeze(view)
	return measured

func _freeze(view: Dictionary) -> void:
	if _host == "desktop_app": view.difficulty_enabled.make_read_only()
	view.make_read_only()

func _valid(view: Dictionary) -> bool:
	var keys: Array = COMMON+DESKTOP if _host == "desktop_app" else COMMON
	if view.size() != keys.size(): return false
	for key: String in keys:
		if not view.has(key): return false
	for key: String in ["mine_estimate","foresight"]:
		if view[key] != null and typeof(view[key]) != TYPE_INT: return false
	if view.foresight != null and view.foresight < 0: return false
	if view.no_flag not in ["intact","lost"] or typeof(view.custody) != TYPE_BOOL: return false
	if _host != "desktop_app": return true
	if view.difficulty not in TIERS or typeof(view.rounds) != TYPE_INT or not view.difficulty_enabled is Array: return false
	var seen: Array = []
	for tier: Variant in view.difficulty_enabled:
		if typeof(tier) != TYPE_STRING or tier not in TIERS or tier in seen: return false
		seen.append(tier)
	return true

func _compose(view: Dictionary, next_theme: Theme, host: String, locale: String, large: bool) -> Dictionary:
	var copy := COPY.get_copy(locale)
	var compact: Dictionary = COPY.COMPACT_METRICS.get(locale.replace("_","-"),{})
	var candidate_buttons: Dictionary = {}
	var candidate_metrics: Dictionary = {}
	var height := 72 if large else 56
	var stacked := false
	var tier_band := 480
	var allocations: Array = []
	if host == "desktop_app":
		var widths: Array[int] = []
		if large == _large and metrics.has("rounds") and metrics.rounds.theme == next_theme:
			for key: String in TIERS:
				var button: Button = difficulties.get(key)
				if button == null or button.theme != next_theme or button.public_copy != copy[key]:
					widths.clear()
					break
				widths.append(int(button.custom_minimum_size.x))
		if not widths.is_empty():
			stacked = metrics.rounds.position.y > 0
		else:
			var minimums: Array[int] = []
			var minimum_width := 0
			for key: String in TIERS:
				var width := BUTTON.single_line_width(copy[key],next_theme,large)
				minimums.append(width)
				minimum_width += width
			var status_widths: Array[int] = []
			for key: String in ["rounds","mine_estimate"]:
				var label: String = compact.get(key,copy[key])
				var measured := TEXT.measure_copy(label,next_theme,784)
				if measured.is_empty() or measured.paragraph.get_line_count() != 1: return {}
				var width := int(ceilf((measured.paragraph.get_line_width(0)+16)/2.0))*2
				status_widths.append(width)
				minimum_width += width
			stacked = minimum_width > 800
			if stacked:
				widths.assign([266,268,266])
			else:
				var mines: int = status_widths[1]
				if status_widths[0]+mines > 320:
					tier_band = 800-status_widths[0]-mines
				else:
					mines = maxi(176,mines)
				allocations = [["rounds",tier_band,800-tier_band-mines],["mine_estimate",800-mines,mines]]
				widths.assign([160,160,160])
				var excess := 480-tier_band
				for index in TIERS.size():
					if minimums[index] == 0: return {}
					widths[index] = maxi(160,minimums[index])
					excess += widths[index]-160
				while excess > 0:
					var reduced := false
					for index in TIERS.size():
						if excess == 0: break
						if widths[index]-2 >= minimums[index]:
							widths[index] -= 2
							excess -= 2
							reduced = true
					if not reduced: return {}
		var left := 0
		for index in TIERS.size():
			var key: String = TIERS[index]
			var button: Button = difficulties.get(key)
			var shape: Dictionary = {}
			if button == null or button.theme != next_theme or button.public_copy != copy[key] or large != _large \
					or int(button.custom_minimum_size.x) != widths[index]:
				shape = BUTTON.measure_button(copy[key],next_theme,large,widths[index])
				if shape.is_empty(): return {}
			candidate_buttons[key] = {"measured":shape,"x":left}
			left += widths[index]
			height = maxi(height,int(button.custom_minimum_size.y if shape.is_empty() else shape.minimum.y)+8)
	var status_y := height if stacked else 0
	if stacked:
		allocations = [["rounds",0,400],["mine_estimate",400,400]]
	elif allocations.is_empty():
		if metrics.has("mine_estimate") and metrics.mine_estimate.theme == next_theme:
			for key: String in metrics:
				var metric: Metric = metrics[key]
				allocations.append([key,int(metric.position.x),int(metric.custom_minimum_size.x)])
		else:
			var measured := TEXT.measure_copy(compact.get("mine_estimate",copy.mine_estimate),next_theme,304)
			var width := 176
			if not measured.is_empty() and measured.paragraph.get_line_count() == 1:
				width = maxi(width,int(ceilf((measured.paragraph.get_line_width(0)+16)/2.0))*2)
			allocations = [["mine_estimate",960-width,width]]
	for allocation: Array in allocations:
		var key: String = allocation[0]
		var value := ""
		match key:
			"rounds": value = str(view.rounds)+"/2"
			"mine_estimate": value = "—" if view.mine_estimate == null else str(view.mine_estimate)
		var width: int = allocation[2]
		var label: String = compact.get(key,copy[key])
		var metric: Metric = metrics.get(key)
		if metric != null and (metric.theme != next_theme or metric.label_copy != label or int(metric.custom_minimum_size.x) != width):
			metric = null
		var retained := metric != null and metric.value_copy == value
		var measured: Dictionary = {} if retained else Metric.measure(label,value,next_theme,width,metric)
		if not retained and measured.is_empty(): return {}
		candidate_metrics[key] = {"measured":measured,"x":allocation[1],"trailing_rule":key != "mine_estimate", "accessible_name":copy[key]+": "+value}
		height = maxi(height,status_y+int(metric.content_height() if retained else measured.height))
	return {"buttons":candidate_buttons,"metrics":candidate_metrics,"height":height,"status_y":status_y}

func _present_difficulty(key: String, button: Button) -> void:
	var selected: bool = key == public_view.difficulty
	button.present_state(key in public_view.difficulty_enabled, selected)
	button.accessibility_description = COPY.get_copy(_locale).selected if selected else ""

func _install(measured: Dictionary) -> void:
	_pending_layout = {}
	custom_minimum_size = Vector2(800 if _host == "desktop_app" else 960,measured.height)
	size = custom_minimum_size
	for key: String in measured.buttons:
		var plan: Dictionary = measured.buttons[key]
		var button: Button = difficulties.get(key)
		if button == null:
			button = BUTTON.new()
			difficulties[key] = button
		if not plan.measured.is_empty(): button.apply_button(plan.measured)
		var button_band: float = measured.status_y if measured.status_y > 0 else size.y
		button.position = Vector2(plan.x,floorf((button_band-button.custom_minimum_size.y)/4.0)*2.0)
		_present_difficulty(key, button)
		if button.get_parent() == null:
			add_child(button)
			button.pressed.connect(_request.bind(key))
	for key: String in measured.metrics:
		var plan: Dictionary = measured.metrics[key]
		var metric: Metric = metrics.get(key)
		if metric == null:
			metric = Metric.new()
			metrics[key] = metric
		if not plan.measured.is_empty(): metric.apply(plan.measured)
		metric.accessibility_name = plan.accessible_name
		metric.position = Vector2(plan.x,measured.status_y)
		metric.trailing_rule = plan.trailing_rule
		metric.custom_minimum_size.y = size.y-measured.status_y
		metric.size = metric.custom_minimum_size
		if metric.get_parent() == null: add_child(metric)
	queue_redraw()

func _request(tier: String) -> void:
	if tier in public_view.difficulty_enabled:
		difficulty_requested.emit(StringName(tier))

func _draw() -> void:
	if theme == null or public_view.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO,size),theme.get_color(&"controlled_face" if _host == "desktop_app" else &"habitat",&"Minesweeper"))
	if _host == "desktop_app":
		var status_y: float = metrics.rounds.position.y
		var button_band: float = status_y if status_y > 0 else size.y
		for key: String in TIERS:
			var x: float = difficulties[key].position.x+difficulties[key].size.x
			draw_rect(Rect2(x-2,0,2,button_band),theme.get_color(&"dark_registration",&"Minesweeper"))
		draw_rect(Rect2(metrics.mine_estimate.position.x-2,status_y,2,size.y-status_y),theme.get_color(&"dark_registration",&"Minesweeper"))
		if status_y > 0:
			draw_rect(Rect2(0,status_y-2,size.x,2),theme.get_color(&"dark_registration",&"Minesweeper"))
	draw_rect(Rect2(0,size.y-2,size.x,2),theme.get_color(&"dark_registration",&"Minesweeper"))
