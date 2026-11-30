extends RefCounted


static func freeze(value: Variant, visit_read_only_children: bool = false) -> void:
	if value is Dictionary:
		if value.is_read_only() and not visit_read_only_children: return
		for key: Variant in value: freeze(value[key], visit_read_only_children)
		if not value.is_read_only(): value.make_read_only()
	elif value is Array:
		if value.is_read_only() and not visit_read_only_children: return
		for child: Variant in value: freeze(child, visit_read_only_children)
		if not value.is_read_only(): value.make_read_only()
