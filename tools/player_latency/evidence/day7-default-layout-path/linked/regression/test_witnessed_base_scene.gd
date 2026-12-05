extends "res://addons/gut/test.gd"

func test_witnessed_style_resolves_the_default_base_and_independent_layouts() -> void:
	var style: DialogicStyle = load("res://dialogic/styles/witnessed_caption_style.tres")
	var default_scene := DialogicStylesUtil.get_default_layout_base()
	var base_info := style.get_layer_inherited_info("")
	assert_eq(base_info.path, default_scene.resource_path)
	assert_eq(base_info.overrides, {})
	var resolved: PackedScene = load(base_info.path)
	var first: DialogicLayoutBase = resolved.instantiate()
	var second: DialogicLayoutBase = resolved.instantiate()
	assert_eq(first.get_script(), second.get_script())
	assert_false(is_same(first, second))
	assert_eq(style.get_layer_inherited_list(), ["12", "13", "15"])
	first.free()
	second.free()
