extends SceneTree

const BINDING := preload("res://scripts/ui/LocalizedBinding.gd")
const PRESENTATION := preload("res://scripts/ui/LocalePresentationRoot.gd")


class Messages extends Node:
	func has_key(key: String) -> bool: return key == "test"
	func t(_key: String, _params: Dictionary) -> String: return "Example"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().has("--roots"):
		for count in [1, 8]:
			if not _measure_roots(count):
				push_error("Presentation root benchmark failed")
				quit(1)
				return
		await root.get_node("ApplicationBootstrap").request_quit()
		return
	var messages := Messages.new()
	var host := Control.new()
	root.add_child(host)
	var presentation := PRESENTATION.new()
	presentation._localization = messages
	host.add_child(presentation)
	var profile := {"locale_id": "en", "font_style": "pixel", "layout_direction": "ltr"}
	var controls := [Button.new(), LineEdit.new(), Button.new(), Button.new()]
	var bindings: Array[Node] = []
	for i in controls.size():
		var control: Control = controls[i]
		host.add_child(control)
		var binding := BINDING.new()
		binding._localization = messages
		binding.key = "test"
		binding.target_property = BINDING.TARGET_PROPERTIES[i]
		control.add_child(binding)
		bindings.append(binding)
	if OS.get_cmdline_user_args().has("--installed"):
		var initial := presentation.prepare_presentation(profile)
		if not initial.ok or not presentation.apply_presentation_silent(initial.value).ok:
			quit(1)
			return
	var passed := _measure(bindings, presentation, profile)
	host.free()
	messages.free()
	if not passed:
		push_error("Localized binding benchmark failed")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure(bindings: Array[Node], presentation: Node, profile: Dictionary) -> bool:
	for sample in 19:
		var elapsed := PackedInt64Array()
		for binding in bindings:
			var start := Time.get_ticks_usec()
			for i in (500 if binding.target_property == "text" else 20):
				if not binding.refresh().ok: return false
			elapsed.append(Time.get_ticks_usec() - start)
			if binding.get_parent().get(binding.target_property) != "Example": return false
		var start := Time.get_ticks_usec()
		for i in 200:
			var prepared: Dictionary = presentation.prepare_presentation(profile)
			var backup: Dictionary = presentation.capture_presentation_state()
			if not prepared.ok or not backup.ok: return false
			if not presentation.apply_presentation_silent(prepared.value).ok: return false
			if not presentation.rollback_presentation_silent(backup.value).ok: return false
		elapsed.append(Time.get_ticks_usec() - start)
		print("sample=", sample, " text_us=", elapsed[0], " placeholder_us=", elapsed[1],
			" tooltip_us=", elapsed[2], " accessibility_us=", elapsed[3], " cycle_us=", elapsed[4])
	return true


func _measure_roots(count: int) -> bool:
	var manager := preload("res://autoload/LocalizationManager.gd").new()
	var host := Control.new()
	var profile := {"locale_id": "en", "font_style": "pixel", "layout_direction": "ltr"}
	for i in count:
		var target := Control.new()
		host.add_child(target)
		var presentation := PRESENTATION.new()
		target.add_child(presentation)
		presentation._target = target
		if not manager.register_presentation_root(presentation).ok: return false
	var initial := manager._prepare_root_plans(profile)
	if not initial.ok or not manager._apply_root_plans(initial.value).ok: return false
	for sample in 19:
		var start := Time.get_ticks_usec()
		for i in 100:
			var plans := manager._prepare_root_plans(profile)
			if not plans.ok or plans.value.size() != count: return false
		var prepared := Time.get_ticks_usec()
		for i in 100:
			var backup := manager.capture_restore_state()
			if not backup.ok or backup.value.root_states.size() != count: return false
		var captured := Time.get_ticks_usec()
		for i in 100:
			var applied := manager._apply_root_plans(initial.value)
			if not applied.ok or applied.applied.size() != count: return false
			manager._rollback_applied_roots(applied.applied)
		print("roots=", count, " sample=", sample, " prepare_us=", prepared - start,
			" capture_us=", captured - prepared, " apply_rollback_us=", Time.get_ticks_usec() - captured)
	host.free()
	manager.free()
	return true
