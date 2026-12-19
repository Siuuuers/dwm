extends SceneTree

const ART := preload("res://scripts/data/ArtManifest.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paintings := {}
	var paths := ART.get_expected_art_paths()
	for id: String in paths:
		var path: String = paths[id]
		if path.begins_with("res://art/environments/paintings/") and path.ends_with(".jpg"):
			paintings.get_or_add(path, id)
	if paintings.is_empty() or not _verify(paintings):
		push_error("Painting verification failed")
		quit(1)
		return
	for sample in 10:
		var start := Time.get_ticks_usec()
		if not _load_all(paintings):
			push_error("Expected fresh painting textures")
			quit(1)
			return
		print("sample=%d paintings_us=%d" % [sample, Time.get_ticks_usec() - start])
	await root.get_node("ApplicationBootstrap").request_quit()

func _verify(paintings: Dictionary) -> bool:
	for path: String in paintings:
		var id: String = paintings[path]
		var texture := ART.get_texture(id, ART.get_expected_size(path))
		if texture == null or texture.resource_path != path: return false
		if not is_same(texture, ART.get_texture(id)) or ART.get_texture(id, Vector2i.ONE) != null: return false
		var image := texture.get_image()
		if image == null or image.has_mipmaps() or image.get_format() != Image.FORMAT_RGB8: return false
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(image.get_data())
		print("painting=%s size=%s sha256=%s" % [path, image.get_size(), hash.finish().hex_encode()])
	return true

func _load_all(paintings: Dictionary) -> bool:
	for path: String in paintings:
		if ResourceLoader.has_cached(path) or ART.get_texture(paintings[path]) == null: return false
	return true
