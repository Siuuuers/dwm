extends RefCounted


static func freeze(value: Variant) -> void:
	if value is Dictionary:
		if value.is_read_only(): return
		for key: Variant in value: freeze(value[key])
		value.make_read_only()
	elif value is Array:
		if value.is_read_only(): return
		for child: Variant in value: freeze(child)
		value.make_read_only()


static func is_frozen_tree(container: Variant) -> bool:
	if not container.is_read_only(): return false
	for item: Variant in container:
		var child: Variant = container[item] if container is Dictionary else item
		if (child is Dictionary or child is Array) and not is_frozen_tree(child): return false
	return true
