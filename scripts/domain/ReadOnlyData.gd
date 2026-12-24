extends RefCounted


static func freeze(value: Variant, visit_read_only_children: bool = false) -> void:
	if value is Dictionary: _freeze_dict(value, visit_read_only_children)
	elif value is Array: _freeze_array(value, visit_read_only_children)

static func containers_are_read_only(value: Variant) -> bool:
	var children: Array
	if value is Array:
		children = value
		if not children.is_read_only(): return false
		if not _can_have_children(children): return true
	elif value is Dictionary:
		if not value.is_read_only(): return false
		children = value.values()
	else:
		return true
	for child: Variant in children:
		if (child is Array or child is Dictionary) and not containers_are_read_only(child): return false
	return true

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
	if _can_have_children(items):
		for child: Variant in items:
			if child is Dictionary: _freeze_dict(child, visit_read_only_children)
			elif child is Array: _freeze_array(child, visit_read_only_children)
	if not frozen: items.make_read_only()

static func _can_have_children(items: Array) -> bool:
	var element_type := items.get_typed_builtin()
	return element_type == TYPE_NIL or element_type == TYPE_ARRAY or element_type == TYPE_DICTIONARY
