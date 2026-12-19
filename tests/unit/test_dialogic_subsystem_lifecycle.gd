extends "res://addons/gut/test.gd"

## DialogicGameHandler exposes installed subsystem children through typed convenience accessors.
## Constructing a handler must not also allocate an unused, unparented subsystem graph.

const HANDLER := preload("res://addons/dialogic/Core/DialogicGameHandler.gd")
const UTIL := preload("res://addons/dialogic/Core/DialogicUtil.gd")
const SAMPLE_SUBSYSTEM_PATH := "res://addons/dialogic/Modules/Core/subsystem_animation.gd"

const SUBSYSTEM_NAMES: Array[String] = [
	"Animations", "Audio", "Backgrounds", "Choices", "Expressions", "Glossary",
	"History", "Inputs", "Jump", "PortraitContainers", "Portraits", "Save",
	"Settings", "Styles", "Text", "TextInput", "VAR", "Voice",
]

var _original_runtime: Node
var _original_runtime_index := -1
var _isolated_runtime: DialogicGameHandler


func after_each() -> void:
	_restore_original_runtime()


func test_editor_controls_release_their_undo_histories_on_deletion() -> void:
	var owners := {
		"res://addons/dialogic/Editor/TimelineEditor/VisualEditor/timeline_editor_visual.gd": "TimelineUndoRedo",
		"res://addons/dialogic/Modules/Variable/variables_editor/variable_tree.gd": "undo",
	}
	for path: String in owners:
		var control: Control = load(path).new()
		var history: UndoRedo = control.get(owners[path])
		assert_true(is_instance_valid(history), path)
		control.free()
		assert_false(is_instance_valid(history), path)


func test_bare_constructor_and_free_leave_no_new_orphan_nodes() -> void:
	var before := _orphan_ids()
	var handler: DialogicGameHandler = HANDLER.new()
	handler.free()
	var leaked := _new_ids(before, _orphan_ids())
	assert_eq(leaked.size(), 0,
		"a bare Dialogic handler constructor/free cycle leaves no unused subsystem graph; leaked IDs: "
		+ str(leaked))


func test_tree_owned_subsystems_are_the_typed_accessors_and_die_with_the_handler() -> void:
	_detach_original_runtime()
	var orphan_before := _orphan_ids()
	_mount_isolated_runtime()
	assert_not_null(_isolated_runtime)
	if _isolated_runtime == null:
		return

	var accessors: Dictionary = {
		"Animations": _isolated_runtime.Animations,
		"Audio": _isolated_runtime.Audio,
		"Backgrounds": _isolated_runtime.Backgrounds,
		"Choices": _isolated_runtime.Choices,
		"Expressions": _isolated_runtime.Expressions,
		"Glossary": _isolated_runtime.Glossary,
		"History": _isolated_runtime.History,
		"Inputs": _isolated_runtime.Inputs,
		"Jump": _isolated_runtime.Jump,
		"PortraitContainers": _isolated_runtime.PortraitContainers,
		"Portraits": _isolated_runtime.Portraits,
		"Save": _isolated_runtime.Save,
		"Settings": _isolated_runtime.Settings,
		"Styles": _isolated_runtime.Styles,
		"Text": _isolated_runtime.Text,
		"TextInput": _isolated_runtime.TextInput,
		"VAR": _isolated_runtime.VAR,
		"Voice": _isolated_runtime.Voice,
	}
	assert_eq(accessors.keys(), SUBSYSTEM_NAMES,
		"the explicit typed-accessor proof covers the complete generated subsystem set")
	var owned_ids := _descendant_ids(_isolated_runtime)
	for subsystem_name: String in SUBSYSTEM_NAMES:
		var installed: Node = _isolated_runtime.get_subsystem(subsystem_name)
		assert_same(accessors[subsystem_name], installed,
			subsystem_name + " resolves to its installed tree-owned subsystem")
		assert_same(installed.get_parent(), _isolated_runtime,
			subsystem_name + " is owned by the handler tree")

	_isolated_runtime.free()
	_isolated_runtime = null
	for instance_id: int in owned_ids:
		assert_false(is_instance_id_valid(instance_id),
			"freeing the handler releases installed subsystem " + str(instance_id))
	assert_eq(_new_ids(orphan_before, _orphan_ids()), [] as Array[int],
		"the complete ready/free lifecycle leaves no unused subsystem descendants")


func test_editor_generated_accessor_is_typed_lazy_and_resolves_the_installed_identity() -> void:
	var declaration: String = UTIL._subsystem_access_declaration({
		"name": "LifecycleProbe", "script": SAMPLE_SUBSYSTEM_PATH,
	})
	var generated_script := GDScript.new()
	generated_script.source_code = "extends Node\n%s\nvar installed: Node\nfunc get_subsystem(_name: String):\n\treturn installed\nfunc typed_probe() -> bool:\n\treturn LifecycleProbe.is_animating()\n" % declaration
	var compiled := generated_script.reload()
	assert_eq(compiled, OK,
		"the exact editor-generated declaration retains its subsystem-specific static API")
	if compiled != OK:
		return

	var orphan_before := _orphan_ids()
	var generated: Node = generated_script.new()
	var installed: Node = load(SAMPLE_SUBSYSTEM_PATH).new()
	generated.installed = installed
	generated.add_child(installed)
	assert_same(generated.get("LifecycleProbe"), installed,
		"the generated accessor resolves the installed tree-owned subsystem")
	assert_false(bool(generated.call("typed_probe")),
		"compiled code calls a concrete API through the typed generated accessor")
	generated.free()
	assert_eq(_new_ids(orphan_before, _orphan_ids()), [] as Array[int],
		"constructing and freeing generated accessor code allocates no unused default subsystem")


func _detach_original_runtime() -> void:
	var root := get_tree().root
	_original_runtime = root.get_node_or_null("Dialogic")
	assert_not_null(_original_runtime, "the project Dialogic autoload is present")
	if _original_runtime == null:
		return
	_original_runtime_index = _original_runtime.get_index()
	root.remove_child(_original_runtime)


func _mount_isolated_runtime() -> void:
	if _original_runtime == null:
		return
	_isolated_runtime = HANDLER.new()
	_isolated_runtime.name = "Dialogic"
	get_tree().root.add_child(_isolated_runtime)


func _restore_original_runtime() -> void:
	var root := get_tree().root
	if is_instance_valid(_isolated_runtime):
		_isolated_runtime.free()
	_isolated_runtime = null
	if is_instance_valid(_original_runtime) and _original_runtime.get_parent() == null:
		root.add_child(_original_runtime)
		root.move_child(_original_runtime, _original_runtime_index)
	_original_runtime = null
	_original_runtime_index = -1


func _orphan_ids() -> Dictionary:
	var ids: Dictionary = {}
	for instance_id: int in Node.get_orphan_node_ids():
		ids[instance_id] = true
	return ids


func _new_ids(before: Dictionary, after: Dictionary) -> Array[int]:
	var added: Array[int] = []
	for instance_id: int in after:
		if not before.has(instance_id):
			added.append(instance_id)
	added.sort()
	return added


func _descendant_ids(owner: Node) -> Array[int]:
	var ids: Array[int] = []
	for child: Node in owner.get_children():
		ids.append(child.get_instance_id())
		ids.append_array(_descendant_ids(child))
	return ids


func test_runtime_portrait_container_skips_the_editor_sample() -> void:
	var container := DialogicNode_PortraitContainer.new()
	assert_null(container.default_debug_character)
	assert_null(container._get_debug_character())
	assert_true(ResourceLoader.exists(container.default_portrait_scene))
	container.free()


func test_registered_formats_round_trip_characters_and_timelines_on_demand() -> void:
	var root := TemporaryStorage.create("dialogic-formats")
	assert_true(root.ok)
	if not root.ok: return
	var character := DialogicCharacter.new()
	character.display_name = "Format probe"
	var timeline := DialogicTimeline.new()
	timeline.from_text("First line\nSecond line")
	timeline.set_meta("timeline_not_saved", true)
	var character_path: String = root.value.path_join("probe.dch")
	var timeline_path: String = root.value.path_join("probe.dtl")
	assert_eq(ResourceSaver.save(character, character_path), OK)
	assert_eq(ResourceSaver.save(timeline, timeline_path), OK)
	var restored_character := ResourceLoader.load(character_path, "", ResourceLoader.CACHE_MODE_IGNORE) as DialogicCharacter
	var restored_timeline := ResourceLoader.load(timeline_path, "", ResourceLoader.CACHE_MODE_IGNORE) as DialogicTimeline
	assert_not_null(restored_character)
	assert_not_null(restored_timeline)
	if restored_character and restored_timeline:
		assert_eq(restored_character.display_name, character.display_name)
		assert_eq(restored_timeline.events, timeline.events)


func test_indexer_reload_preserves_builtin_order_and_discovers_uncached_extensions() -> void:
	var setting := "dialogic/extensions_folder"
	var old_folder: Variant = ProjectSettings.get_setting(setting, null)
	var previous := UTIL.get_indexers()
	var folder := "user://dialogic_test_%d" % get_instance_id()
	var custom := folder.path_join("Custom")
	var path := custom.path_join("index.gd")
	assert_eq(DirAccess.make_dir_recursive_absolute(custom),OK)
	var source := FileAccess.open(path,FileAccess.WRITE)
	assert_not_null(source)
	if source == null: return
	source.store_string("extends DialogicIndexer\n")
	source.close()
	ProjectSettings.set_setting(setting,folder)
	var builtin := UTIL.get_indexers(false,true)
	assert_false(ResourceLoader.has_cached(path))
	var found := UTIL.get_indexers(true,true)
	assert_same(UTIL.get_indexers(),found)
	assert_eq(found.size(),builtin.size()+1)
	assert_eq(found.back().this_folder,custom)
	assert_same(UTIL.module_script(path),found.back().get_script())
	assert_null(UTIL.module_script(custom.path_join("absent.gd")))
	for i in builtin.size():
		assert_same(found[i].get_script(),builtin[i].get_script())
		assert_not_same(found[i],builtin[i])
	ProjectSettings.set_setting(setting,old_folder)
	get_tree().set_meta("dialogic_indexers",previous)
	assert_eq(DirAccess.remove_absolute(path),OK)
	assert_eq(DirAccess.remove_absolute(custom),OK)
	assert_eq(DirAccess.remove_absolute(folder),OK)


func test_special_resources_expose_loadable_public_scripts_in_export_order() -> void:
	var background := preload("res://addons/dialogic/Modules/Background/index.gd").new()
	var character := preload("res://addons/dialogic/Modules/Character/index.gd").new()
	var transitions: Dictionary = background._get_special_resources().BackgroundTransition
	var animations: Dictionary = character._get_special_resources().PortraitAnimation
	assert_eq(transitions.size(),8)
	assert_eq(animations.size(),28)
	var names := transitions.keys()
	var sorted := names.duplicate()
	sorted.sort()
	assert_eq(names,sorted)
	for resource in transitions.values() + animations.values():
		assert_true(resource.path.ends_with(".gd"))
		assert_not_null(UTIL.module_script(resource.path))
	await get_tree().process_frame


func test_special_lookup_preserves_filtered_name_alias_and_path_precedence() -> void:
	var registry := DialogicResourceUtil.special_resources
	var first := {"type":1,"path":"res://Shared.gd"}
	var second := {"type":2,"path":"res://Shared.gd"}
	var third := {"type":2,"path":"res://Other.gd"}
	var kind := "TestTransition"
	DialogicResourceUtil.special_resources = {kind:{"fade left":first,"fade left out":second,"fade out left":third}}
	var filter := {"type":[2,3]}
	var ignored := PackedStringArray(["out"])
	assert_same(DialogicResourceUtil.guess_special_resource(kind,"FADE LEFT",{},filter,ignored),second)
	assert_same(DialogicResourceUtil.guess_special_resource(kind,"FADE OUT LEFT",{},filter,ignored),third)
	assert_same(DialogicResourceUtil.guess_special_resource(kind,first.path,{},filter),second)
	assert_same(DialogicResourceUtil.guess_special_resource(kind,first.path),first)
	assert_same(DialogicResourceUtil.guess_special_resource(kind,"",third),third)
	second.type = 1
	assert_same(DialogicResourceUtil.guess_special_resource(kind,"fade left",{},filter,ignored),third)
	DialogicResourceUtil.special_resources = registry


func test_portrait_lookup_keeps_type_defaults_separate_across_calls() -> void:
	var registry := DialogicResourceUtil.special_resources
	DialogicResourceUtil.special_resources = {"PortraitAnimation":{
		"fade in":{"type":1,"path":"enter"},
		"fade out":{"type":2,"path":"leave"},
		"fade cross":{"type":4,"path":"cross"},
		"fade":{"type":3,"path":"action"},
	}}
	const Animation := DialogicPortraitAnimationUtil.AnimationType
	for i in 2:
		assert_eq(DialogicPortraitAnimationUtil.guess_animation("fade",Animation.IN),"enter")
		assert_eq(DialogicPortraitAnimationUtil.guess_animation("fade",Animation.OUT),"leave")
		assert_eq(DialogicPortraitAnimationUtil.guess_animation("fade",Animation.CROSSFADE),"cross")
		assert_eq(DialogicPortraitAnimationUtil.guess_animation("fade",Animation.ACTION),"action")
		assert_eq(DialogicPortraitAnimationUtil.guess_animation("fade"),"action")
		assert_eq(DialogicPortraitAnimationUtil.guess_animation("",Animation.OUT),"")
	var fallback := DialogicResourceUtil.guess_special_resource("PortraitAnimation","")
	fallback.path = "temporary"
	assert_true(DialogicResourceUtil.guess_special_resource("PortraitAnimation","").is_empty())
	DialogicResourceUtil.special_resources = registry


func test_default_fade_skips_discovery_and_tracks_replaced_transition_paths() -> void:
	var registry := DialogicResourceUtil.special_resources
	DialogicResourceUtil.special_resources = {}
	var bg := preload("res://addons/dialogic/Modules/Background/subsystem_backgrounds.gd").new()
	var fade := bg.default_transition
	var push := fade.get_base_dir().path_join("push_left.gd")
	var script := bg._transition_script(fade)
	assert_eq(script.resource_path,fade)
	assert_same(bg._transition_script(""),script)
	assert_true(DialogicResourceUtil.special_resources.is_empty())
	bg.default_transition = push
	assert_eq(bg._transition_script("").resource_path,push)
	assert_eq(bg._transition_script(push).resource_path,push)
	assert_true(DialogicResourceUtil.special_resources.is_empty())
	DialogicResourceUtil.special_resources = {"BackgroundTransition":{"custom":{"path":fade}}}
	assert_same(bg._transition_script("custom"),script)
	DialogicResourceUtil.special_resources.BackgroundTransition.custom.path = push
	assert_eq(bg._transition_script("custom").resource_path,push)
	DialogicResourceUtil.special_resources = registry
	bg.free()
