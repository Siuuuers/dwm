extends RefCounted


static func read(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() <= 4: return null
	var size := file.get_32()
	if size == 0 or size > 8 * 1024 * 1024: return null
	var packed := file.get_buffer(file.get_length() - 4)
	var bytes := packed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != size: return null
	return bytes_to_var(bytes)
