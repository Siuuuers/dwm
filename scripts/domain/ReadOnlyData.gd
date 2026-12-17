extends RefCounted


static func freeze(value: Variant, visit_read_only_children: bool = false) -> void:
	if value is Dictionary:
		var fields: Dictionary = value
		var frozen := fields.is_read_only()
		if frozen and not visit_read_only_children: return
		for child: Variant in fields.values():
			if child is Dictionary or child is Array: freeze(child, visit_read_only_children)
		if not frozen: fields.make_read_only()
	elif value is Array:
		var items: Array = value
		var frozen := items.is_read_only()
		if frozen and not visit_read_only_children: return
		var element_type := items.get_typed_builtin()
		if element_type == TYPE_NIL or element_type == TYPE_ARRAY or element_type == TYPE_DICTIONARY:
			for child: Variant in items:
				if child is Dictionary or child is Array: freeze(child, visit_read_only_children)
		if not frozen: items.make_read_only()
