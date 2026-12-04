extends MainLoop

func _initialize() -> void:
	var tags := ["sc","hc","jp","kr"]
	var samples := ["简体消息与阅读", "繁體訊息與閱讀", "日本語のメッセージ", "한글 메시지 읽기"]
	var offset := int(OS.get_environment("FACE_ORDER")) % 4
	for i in 4:
		var idx := (i+offset)%4
		var path := "res://assets/ui/contacts/fonts/source-han-sans-%s-regular.otf" % tags[idx]
		var resident := ResourceLoader.has_cached(path)
		var start := Time.get_ticks_usec()
		var font := load(path) as FontFile
		var loaded := Time.get_ticks_usec()
		if font == null:
			push_error("font unavailable")
			return
		var size := font.get_string_size(samples[idx],HORIZONTAL_ALIGNMENT_LEFT,-1,30)
		var shaped := Time.get_ticks_usec()
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(font.data)
		for glyph in samples[idx]:
			if not font.has_char(glyph.unicode_at(0)):
				push_error("missing sample glyph")
				return
		print("FACE ",JSON.stringify({"tag":tags[idx],"order":i,"cached":resident,"load_us":loaded-start,"shape_us":shaped-loaded,"width":size.x,"height":size.y,"bytes":font.data.size(),"sha256":hash.finish().hex_encode()}))
	print("FACE_PASS")

func _process(_delta: float) -> bool:
	return true
