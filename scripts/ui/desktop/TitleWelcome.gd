extends Control

const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const BUSY_COPY := {
	"en": {"loading": "Loading", "preparing": "Preparing your account", "starting": "Starting the story", "retrying": "Resuming startup"},
	"zh-CN": {"loading": "正在加载", "preparing": "正在准备账户", "starting": "正在开始故事", "retrying": "正在恢复启动"},
	"zh-HK": {"loading": "正在載入", "preparing": "正在準備帳戶", "starting": "正在開始故事", "retrying": "正在恢復啟動"},
	"ja": {"loading": "読み込み中", "preparing": "アカウントを準備中", "starting": "物語を開始中", "retrying": "起動を再試行中"},
	"ko": {"loading": "불러오는 중", "preparing": "계정 준비 중", "starting": "이야기 시작 중", "retrying": "시작 다시 시도 중"},
}
const COMPLETION := {
	"en": "Story complete.", "zh-CN": "故事已完结。", "zh-HK": "故事已完結。",
	"ja": "物語が完結しました。", "ko": "이야기가 끝났습니다.",
}
var _completed := false
var wordmark: Label
var welcome: Label
var status: Label
var _locale := "en"
var _stage := ""
var _dot_started_us := 0
var _dot_count := 1

func _ready() -> void:
	# The title is mounted afresh after Finish. Never infer completion from
	# a saved slot, a Gallery unlock or an abandoned playthrough.
	var game := get_node_or_null("/root/GameState")
	if game != null:
		var lifecycle: Dictionary = game.capture_run_lifecycle()
		_completed = lifecycle.get("state") == "COMPLETED" and RunLifecycle.is_scene(lifecycle)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	wordmark = _label("Wordmark", Vector2(104, 140), Vector2(752, 204))
	wordmark.text = "DWM"
	welcome = _label("Welcome", Vector2(112, 344), Vector2(744, 84))
	welcome.text = "Welcome! :)"
	status = _label("StartupStatus", Vector2(112, 472), Vector2(744, 120))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	set_presentation(_locale, 100)

func _label(node_name: String, at: Vector2, extent: Vector2) -> Label:
	var label := Label.new()
	label.name = node_name
	label.position = at
	label.size = extent
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func set_presentation(locale: String, percent: int, font_style: String = "pixel") -> void:
	_locale = locale if BUSY_COPY.has(locale) else "en"
	if not is_instance_valid(wordmark): return
	wordmark.add_theme_font_override("font", TYPOGRAPHY.font("en", 100, font_style))
	wordmark.add_theme_font_size_override("font_size", 144)
	welcome.text = {"zh-CN": "欢迎！ :)", "zh-HK": "歡迎！ :)", "ja": "ようこそ！ :)", "ko": "환영해요! :)"}.get(_locale, "Welcome! :)")
	welcome.add_theme_font_override("font", TYPOGRAPHY.font(_locale, percent, font_style))
	welcome.add_theme_font_size_override("font_size", TYPOGRAPHY.font_size(_locale, percent, 32, font_style))
	status.add_theme_font_override("font", TYPOGRAPHY.font(_locale, percent, font_style))
	status.add_theme_font_size_override("font_size", TYPOGRAPHY.font_size(_locale, percent, 24, font_style))
	wordmark.add_theme_color_override("font_color", get_theme_color("ink", "Desktop"))
	welcome.add_theme_color_override("font_color", get_theme_color("ink", "Desktop"))
	status.add_theme_color_override("font_color", get_theme_color("ink", "Desktop"))
	set_busy(_stage)
	queue_redraw()

func set_busy(stage: String) -> void:
	if _stage != stage:
		_dot_started_us = Time.get_ticks_usec()
		_dot_count = 1
	_stage = stage
	set_process(not stage.is_empty())
	_refresh_status()

func _process(_delta: float) -> void:
	var count := 1 + int((Time.get_ticks_usec() - _dot_started_us) / 350000.0) % 3
	if count != _dot_count:
		_dot_count = count
		_refresh_status()

func _refresh_status() -> void:
	if not is_instance_valid(status): return
	var copy: String = BUSY_COPY[_locale].get(_stage, "")
	status.visible = not copy.is_empty() or _completed
	status.text = copy + ".".repeat(_dot_count) if not copy.is_empty() else (COMPLETION[_locale] if _completed else "")

func _draw() -> void:
	draw_rect(Rect2(112, 444, 144, 2), get_theme_color("focus", "Desktop"))
	draw_rect(Rect2(260, 444, 484, 2), get_theme_color("structure", "Desktop"))
