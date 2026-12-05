extends "res://addons/gut/test.gd"

func test_default_and_explicit_base_paths_follow_style_inheritance() -> void:
	var style := DialogicStyle.new()
	var default_path := DialogicStylesUtil.get_default_layout_base().resource_path
	assert_eq(style.get_layer_info("").path, default_path)
	assert_eq(style.get_layer_info("missing").path, "")
	var parent := DialogicStyle.new()
	var custom: PackedScene = load("res://addons/dialogic/Modules/DefaultLayoutParts/Base_TextBubble/text_bubble_base.tscn")
	parent.layer_info[""] = DialogicStyleLayer.new(custom, {"parent": 1})
	style.layer_info[""].overrides = {"child": 2}
	style.inherits = parent
	assert_eq(parent.get_layer_info("").path, custom.resource_path)
	assert_eq(style.get_layer_info("").path, default_path)
	assert_eq(style.get_layer_inherited_info("").path, custom.resource_path)
	assert_eq(style.get_layer_inherited_info("").overrides, {"parent": 1, "child": 2})
