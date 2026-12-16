extends RefCounted


static func freeze(value: Variant, visit_read_only_children: bool = false) -> void:
	if value is Dictionary:
		if value.is_read_only() and not visit_read_only_children: return
		for key: Variant in value:
			var child: Variant = value[key]
			if child is Dictionary or child is Array: freeze(child, visit_read_only_children)
		if not value.is_read_only(): value.make_read_only()
	elif value is Array:
		if value.is_read_only() and not visit_read_only_children: return
		var element_type: int = value.get_typed_builtin()
		if element_type == TYPE_NIL or element_type == TYPE_ARRAY or element_type == TYPE_DICTIONARY:
			for child: Variant in value:
				if child is Dictionary or child is Array: freeze(child, visit_read_only_children)
		if not value.is_read_only(): value.make_read_only()
