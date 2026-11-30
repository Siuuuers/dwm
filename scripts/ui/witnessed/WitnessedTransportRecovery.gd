class_name WitnessedTransportRecovery
extends Control

const PRESENTATION := preload("res://scripts/ui/SettingsTheme.gd")
const COPY_KEYS := {
	&"preference": "witnessed.recovery.preference_uncertain",
	&"next": "witnessed.recovery.next_uncertain",
	&"settings": "settings.status.uncertain",
}

@onready var message_label: Label = %RecoveryBody
@onready var _matte: ColorRect = %RecoveryMatte
@onready var _panel: PanelContainer = %RecoveryPanel

var _localization: Object
var _command_kind: StringName = &""


func bind_localization(localization: Object) -> bool:
	if not is_instance_valid(localization) or not localization.has_method("t") or not localization.has_method("get_locale"):
		return false
	_localization = localization
	return true


func configure_presentation(locale: String, percent: int, palette: String,
		high_contrast: bool, colour: String, font_style: String = "pixel") -> bool:
	var normalized := locale.replace("_", "-")
	if not is_instance_valid(_localization) or String(_localization.get_locale()).replace("_", "-") != normalized:
		return false
	var palette_id := palette.to_lower().replace("-", "_")
	if palette_id == "afterhours": palette_id = "after_hours"
	var next_theme := PRESENTATION.build(normalized, percent, palette_id, high_contrast, colour, 1, font_style)
	if next_theme == null: return false
	theme = next_theme
	_matte.color = Color(PRESENTATION.color_for(self, &"habitat"), 0.78)
	_panel.add_theme_stylebox_override(&"panel", PRESENTATION.box(PRESENTATION.color_for(self, &"face"), PRESENTATION.color_for(self, &"structure"), 2))
	message_label.add_theme_color_override(&"font_color", PRESENTATION.color_for(self, &"ink"))
	message_label.language = normalized
	if not _command_kind.is_empty(): present(_command_kind)
	return true


func present(command_kind: StringName = &"preference") -> bool:
	if theme == null or not COPY_KEYS.has(command_kind): return false
	_command_kind = command_kind
	message_label.text = _localization.t(COPY_KEYS[command_kind])
	accessibility_name = message_label.text
	show()
	queue_accessibility_update()
	return true


func dismiss() -> void:
	_command_kind = &""
	hide()
	queue_accessibility_update()


func is_presented() -> bool:
	return not _command_kind.is_empty() and is_visible_in_tree()


func _input(event: InputEvent) -> void:
	if is_presented() and event.is_action(&"ui_cancel"):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what != NOTIFICATION_ACCESSIBILITY_UPDATE or _command_kind.is_empty(): return
	var element := get_accessibility_element()
	if element.is_valid():
		DisplayServer.accessibility_update_set_role(element, DisplayServer.ROLE_DIALOG)
		DisplayServer.accessibility_update_set_flag(element, DisplayServer.FLAG_MODAL, true)
