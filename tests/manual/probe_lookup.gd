extends GutTest

const STYLE = preload("res://dialogic/styles/witnessed_caption_style.tres")
const BASE := "res://addons/dialogic/Modules/DefaultLayoutParts/Base_Default/default_layout_base.tscn"

func _measure_lookup(label: String, count: int) -> void:
	var before := ResourceLoader.has_cached(BASE)
	var started := Time.get_ticks_usec()
	var info: Dictionary
	for i in count:
		info = STYLE.get_layer_inherited_info("")
	var elapsed := Time.get_ticks_usec() - started
	assert_eq(info,{"id":"","path":BASE,"overrides":{}})
	print("LAYOUT_LOOKUP ",JSON.stringify({"label":label,"calls":count,"elapsed_us":elapsed,"cached_before":before,"cached_after":ResourceLoader.has_cached(BASE)}))

func test_default_and_custom_paths() -> void:
	_measure_lookup("unretained",24)
	var retained: PackedScene = DialogicStylesUtil.get_default_layout_base()
	assert_not_null(retained)
	assert_eq(retained.resource_path,BASE)
	_measure_lookup("retained",512)
	var style := DialogicStyle.new()
	var custom := preload("res://scenes/ui/witnessed/WitnessedArtLayer.tscn")
	style.layer_info[""] = DialogicStyleLayer.new(custom,{"enabled":false})
	var info := style.get_layer_info("")
	assert_eq(info.path,custom.resource_path)
	assert_eq(info.overrides,{"enabled":false})
	info.overrides.clear()
	assert_eq(style.layer_info[""].overrides,{"enabled":false})
	assert_eq(style.get_layer_info("unused").path,"")
