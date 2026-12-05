extends SceneTree
static var regex := RegEx.create_from_string(r'\s*((")?(?<name>(?(2)[^"\n]*|[^(: \n]*))(?(2)"|)(\W*(?<portrait>\(.*\)))?\s*(?<!\\):)?(?<text>(.|\n)*)')
func _initialize() -> void:
	for cp in [9, 13, 32, 133, 160, 5760, 8192, 8195, 8232, 8233, 8239, 12288]:
		var content: String = String.chr(cp) + "Caption"
		var original: String = regex.search(content).get_string("text").strip_edges()
		if original != content.strip_edges(): print("DIFFERENCE ", cp)
	print("PROBE_DONE")
	quit()
