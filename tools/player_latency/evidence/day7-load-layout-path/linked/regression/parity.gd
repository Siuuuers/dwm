extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var boot = root.get_node("ApplicationBootstrap")
	while not boot.runtime_ready: await process_frame
	await RenderingServer.frame_post_draw
	var style := DialogicStyle.new()
	var inherited := DialogicStyle.new()
	inherited.inherits=style
	var path := "res://addons/dialogic/Modules/DefaultLayoutParts/Base_Default/default_layout_base.tscn"
	for item in [style,inherited]:
		if item.get_layer_inherited_info("").path!=path:quit(2);return
	if style.get_layer_info("missing").path!="":quit(3);return
	var explicit: PackedScene=load("res://scenes/ui/witnessed/WitnessedCaptionLayer.tscn")
	style.layer_info[""]=DialogicStyleLayer.new(explicit,{"test_override":42})
	var result:=style.get_layer_info("")
	if result.path!=explicit.resource_path or result.overrides!={"test_override":42}:quit(4);return
	result.overrides.clear()
	if style.get_layer_info("").overrides!={"test_override":42}:quit(5);return
	var scene:=DialogicStylesUtil.get_default_layout_base()
	if scene.resource_path!=path:quit(6);return
	var base:=scene.instantiate()
	if not base is DialogicLayoutBase:quit(7);return
	base.free()
	print("STYLE_PARITY default inherited explicit missing detached-overrides instantiated-base")
	await boot.request_quit()
