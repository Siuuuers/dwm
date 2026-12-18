extends SceneTree


func _initialize() -> void:
	if Engine.get_version_info().hex != 0x040603 or not _pack():
		push_error("Cannot pack the Godot 4.6.3 fallback font")
		quit(1)
		return
	quit()


func _pack() -> bool:
	var file := FileAccess.open("res://input.bin", FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii() != "RSCC": return false
	if file.get_32() != FileAccess.COMPRESSION_ZSTD: return false
	var block := file.get_32()
	var size := file.get_32()
	if block != 4096 or size <= 0 or size > 1024 * 1024: return false
	var lengths := PackedInt32Array()
	for i in floori(float(size) / block) + 1:
		lengths.append(file.get_32())
	var data := PackedByteArray()
	for length in lengths:
		if length <= 0 or length > file.get_length() - file.get_position() - 4: return false
		var expected := mini(block, size - data.size())
		var raw := file.get_buffer(length).decompress(expected, FileAccess.COMPRESSION_ZSTD)
		if raw.size() != expected: return false
		data.append_array(raw)
	if file.get_buffer(4).get_string_from_ascii() != "RSCC" or file.get_position() != file.get_length():
		return false
	var packed := data.compress(FileAccess.COMPRESSION_ZSTD)
	if packed.is_empty() or packed.decompress(size, FileAccess.COMPRESSION_ZSTD) != data: return false
	var output := FileAccess.open("res://output.bin", FileAccess.WRITE)
	if not output: return false
	return output.store_string("RSCC") and output.store_32(FileAccess.COMPRESSION_ZSTD) \
		and output.store_32(size + 1) and output.store_32(size) and output.store_32(packed.size()) \
		and output.store_buffer(packed) and output.store_string("RSCC")
