extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not catalog is Dictionary:
		quit(1)
		return
	var bytes := var_to_bytes(catalog)
	var packed := bytes.compress(FileAccess.COMPRESSION_GZIP)
	if packed.is_empty() or packed.decompress_dynamic(8 * 1024 * 1024, FileAccess.COMPRESSION_GZIP) != bytes:
		quit(1)
		return
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	if file == null or not file.store_buffer(packed):
		quit(1)
		return
	file.close()
	quit()
