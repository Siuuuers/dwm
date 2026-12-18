extends RefCounted


static func freeze(value: Variant, visit_read_only_children: bool = false) -> void:
	if value is Dictionary: _freeze_dict(value, visit_read_only_children)
	elif value is Array: _freeze_array(value, visit_read_only_children)

static func _freeze_dict(fields: Dictionary, visit_read_only_children: bool) -> void:
	var frozen := fields.is_read_only()
	if frozen and not visit_read_only_children: return
	for child: Variant in fields.values():
		if child is Dictionary: _freeze_dict(child, visit_read_only_children)
		elif child is Array: _freeze_array(child, visit_read_only_children)
	if not frozen: fields.make_read_only()

static func _freeze_array(items: Array, visit_read_only_children: bool) -> void:
	var frozen := items.is_read_only()
	if frozen and not visit_read_only_children: return
	var element_type := items.get_typed_builtin()
	if element_type == TYPE_NIL or element_type == TYPE_ARRAY or element_type == TYPE_DICTIONARY:
		for child: Variant in items:
			if child is Dictionary: _freeze_dict(child, visit_read_only_children)
			elif child is Array: _freeze_array(child, visit_read_only_children)
	if not frozen: items.make_read_only()
