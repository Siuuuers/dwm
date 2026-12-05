extends SceneTree
func _initialize() -> void:
	var root_dir := OS.get_environment("COMPANION_FONTS")
	for locale: String in ["ja","ko","zh_hans","zh_hant"]:
		var path := "/fusion-pixel-10px-proportional-%s.res" % locale
		var before := load(root_dir+"/base"+path) as FontFile
		var after := load(root_dir+"/three"+path) as FontFile
		if before == null or after == null or before.data != after.data or before.get_supported_chars() != after.get_supported_chars() or before.get_font_name() != after.get_font_name(): quit(1);return
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(after.data)
		print("FONT ", JSON.stringify([locale,after.get_font_name(),after.get_supported_chars().length(),hash.finish().hex_encode()]))
	quit()
