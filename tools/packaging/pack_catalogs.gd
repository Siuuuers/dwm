extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for index in range(0, args.size(), 2):
		if not _encode(args[index], args[index + 1]):
			push_error("Cannot pack " + args[index])
			quit(1)
			return
	quit()

func _encode(source: String, destination: String) -> bool:
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
	if not catalog is Dictionary:
		return false
	var bytes := var_to_bytes(catalog)
	if bytes.size() > 8 * 1024 * 1024: return false
	var packed := bytes.compress(FileAccess.COMPRESSION_ZSTD)
	if packed.is_empty() or packed.decompress(bytes.size(), FileAccess.COMPRESSION_ZSTD) != bytes:
		return false
	var file := FileAccess.open(destination, FileAccess.WRITE)
	if file == null or not file.store_32(bytes.size()) or not file.store_buffer(packed):
		return false
	file.close()
	return true
