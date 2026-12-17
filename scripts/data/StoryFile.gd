extends RefCounted

static func read_text(path: String) -> String:
	if FileAccess.file_exists(path): return FileAccess.get_file_as_string(path)
	var compressed := path + ".br"
	if not FileAccess.file_exists(compressed): return ""
	var packed := FileAccess.get_file_as_bytes(compressed)
	return packed.decompress_dynamic(8 * 1024 * 1024, FileAccess.COMPRESSION_BROTLI).get_string_from_utf8()
