extends Label

const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const NAMES := {"en": "Local time", "zh-CN": "本地时间", "zh-HK": "本地時間",
	"ja": "現地時刻",
	"ko": "현지 시간",
}
const UNAVAILABLE := {"en": "Time unavailable", "zh-CN": "时间不可用", "zh-HK": "時間不可用",
	"ja": "時刻を表示できません",
	"ko": "시간을 표시할 수 없어요",
}

var _reader: Callable = Time.get_time_dict_from_system
var _timer: Timer
var _foreground_eligible := true
var _foreground_configured := false
var _available := false
var _locale := "en"

func _init() -> void:
	text = "--:--"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	set_presentation("en", 100)

func _ready() -> void:
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(refresh_clock)
	add_child(_timer)
	if not _foreground_configured:
		_foreground_eligible = get_window().has_focus()
	refresh_clock()

func configure_clock(reader: Callable) -> void:
	_reader = reader
	if is_node_ready():
		refresh_clock()

func set_presentation(locale: String, percent: int, font_style: String = "pixel") -> void:
	_locale = locale.replace("_", "-")
	if not NAMES.has(_locale):
		_locale = "en"
	var scale_percent := percent if percent in [100, 125, 150] else 100
	var style := font_style if font_style in ["pixel", "readable"] else "pixel"
	add_theme_font_override("font", TYPOGRAPHY.font(_locale, scale_percent, style))
	add_theme_font_size_override("font_size", TYPOGRAPHY.font_size(_locale, scale_percent, 24, style))
	_refresh_description()

func set_foreground_eligible(eligible: bool) -> void:
	_foreground_configured = true
	_foreground_eligible = eligible
	if not is_node_ready():
		return
	if eligible:
		refresh_clock()
	else:
		_timer.stop()

func refresh_clock() -> void:
	if not is_node_ready() or not _foreground_eligible:
		return
	var reading := read_clock(_reader)
	_available = reading.available
	text = reading.text
	_refresh_description()
	_timer.start(reading.wait_seconds)


static func read_clock(reader: Callable, default_second: Variant = null) -> Dictionary:
	var value: Variant = reader.call() if reader.is_valid() else null
	var second: Variant = value.get("second", default_second) if value is Dictionary else null
	if not value is Dictionary or not value.get("hour") is int or not value.get("minute") is int \
			or not second is int or value.hour < 0 or value.hour >= 24 or value.minute < 0 \
			or value.minute >= 60 or second < 0 or second >= 60:
		return {"available": false, "text": "--:--", "wait_seconds": 60}
	return {"available": true, "text": "%02d:%02d" % [value.hour, value.minute], "wait_seconds": 60 - second}


func _refresh_description() -> void:
	accessibility_name = NAMES[_locale]
	accessibility_description = "" if _available else UNAVAILABLE[_locale]

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		set_foreground_eligible(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		set_foreground_eligible(false)
