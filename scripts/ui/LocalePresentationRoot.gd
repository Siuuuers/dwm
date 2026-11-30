class_name LocalePresentationRoot
extends Node

const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")

@export var target_path: NodePath = NodePath("..")

var _localization: Node
var _target: Control
var _registration_result: Dictionary = {}


func _ready() -> void:
	_target = get_node_or_null(target_path) as Control
	if _localization == null:
		_localization = get_node_or_null("/root/LocalizationManager")
	if _localization != null and _localization.has_method("register_presentation_root"):
		_registration_result = _localization.register_presentation_root(self)


func _exit_tree() -> void:
	if _localization != null and _localization.has_method("unregister_presentation_root"):
		_localization.unregister_presentation_root(self)


func prepare_presentation(profile: Dictionary) -> Dictionary:
	var target_result := _resolve_target()
	if not target_result.get("ok", false):
		return target_result
	if not profile.has_all(["locale_id", "font_style", "layout_direction"]):
		return _fail(&"invalid_presentation_profile")
	var direction: String = profile["layout_direction"]
	if direction not in ["ltr", "rtl"]:
		return _fail(&"invalid_layout_direction")
	if profile.font_style not in ["pixel", "readable"]: return _fail(&"invalid_font_style")
	var face := TYPOGRAPHY.font(str(profile.locale_id), int(profile.get("text_size", 100)), str(profile.font_style))
	if face == null: return _fail(&"font_load_failed")
	var theme := _target.theme
	if theme == null or theme.default_font != face:
		theme = theme.duplicate() as Theme if theme != null else Theme.new()
		theme.default_font = face
	return _success({
		"theme": theme,
		"layout_direction": Control.LAYOUT_DIRECTION_LTR if direction == "ltr" else Control.LAYOUT_DIRECTION_RTL,
	})


func capture_presentation_state() -> Dictionary:
	var target_result := _resolve_target()
	if not target_result.get("ok", false):
		return target_result
	return _success({"theme": _target.theme, "layout_direction": _target.layout_direction})


func apply_presentation_silent(plan: Dictionary) -> Dictionary:
	var target_result := _resolve_target()
	if not target_result.get("ok", false):
		return target_result
	if not plan.has_all(["theme", "layout_direction"]) or not plan["theme"] is Theme:
		return _fail(&"invalid_presentation_plan")
	_target.theme = plan["theme"]
	_target.layout_direction = int(plan["layout_direction"]) as Control.LayoutDirection
	return _success()


func rollback_presentation_silent(backup: Dictionary) -> Dictionary:
	var target_result := _resolve_target()
	if not target_result.get("ok", false):
		return target_result
	var value: Dictionary = backup.get("value", backup)
	if not value.has_all(["theme", "layout_direction"]):
		return _fail(&"invalid_presentation_backup")
	_target.theme = value["theme"]
	_target.layout_direction = int(value["layout_direction"]) as Control.LayoutDirection
	return _success()


func finalize_presentation() -> Dictionary:
	return _success()


func _resolve_target() -> Dictionary:
	if _target == null or not is_instance_valid(_target):
		_target = get_node_or_null(target_path) as Control
	if _target == null:
		return _fail(&"invalid_presentation_target")
	return _success()


func _success(value: Variant = {}) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": value, "receipt": {}}


func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "details": {}, "receipt": {}}
