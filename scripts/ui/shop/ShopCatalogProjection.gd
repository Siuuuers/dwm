class_name ShopCatalogProjection
extends RefCounted


const _ORDER := [
	"crystal_stutters", "inked_silk_string", "letter_with_wax_seal",
	"metronome_keepsake", "pocket_calculator_keepsake", "bookend_keepsake", "lucky_charm",
	"debug_key", "supportz",
]

const _CATALOG := {
	"crystal_stutters": [45, "money", false],
	"inked_silk_string": [45, "money", false],
	"letter_with_wax_seal": [45, "money", false],
	"lucky_charm": [1, "minesweeper_coin", false],
	"debug_key": [3, "minesweeper_coin", false],
	"bookend_keepsake": [3, "minesweeper_coin", false],
	"metronome_keepsake": [3, "minesweeper_coin", false],
	"pocket_calculator_keepsake": [3, "minesweeper_coin", false],
}


static func project(items: Array, supportz_eligible: bool = false) -> Dictionary:
	if items.size() != _CATALOG.size():
		return _failure("invalid_item_count")

	var value: Array = []
	value.resize(_ORDER.size())
	for candidate: Variant in items:
		if not candidate is Dictionary:
			return _failure("invalid_item_type")
		var item: Dictionary = candidate
		var validation_code := _validate_item(item)
		if not validation_code.is_empty():
			return _failure(validation_code)
		var slot := _ORDER.find(item.id)
		if value[slot] != null:
			return _failure("duplicate_item_id")
		value[slot] = _public_item(item)

	value[_ORDER.find("supportz")] = {
		"id": "supportz",
		"blank": true,
		"actionable": supportz_eligible,
	}
	return {"ok": true, "code": "", "value": value}


static func _validate_item(item: Dictionary) -> String:
	const REQUIRED := [
		"id", "name", "unit_price", "currency", "available", "batchable",
		"legal_max", "card_art", "inspector_art",
	]
	if not item.has_all(REQUIRED):
		return "missing_field"
	if not item.id is String:
		return "invalid_id"
	var expected: Variant = _CATALOG.get(item.id)
	if expected == null:
		return "unknown_item_id"
	if not item.name is String or item.name.is_empty():
		return "invalid_name"
	if not item.unit_price is int:
		return "invalid_unit_price"
	if not item.currency is String:
		return "invalid_currency"
	if not item.available is bool:
		return "invalid_available"
	if not item.batchable is bool:
		return "invalid_batchable"
	var maximum: Variant = item.legal_max
	if not maximum is int or maximum < 0:
		return "invalid_legal_max"
	if not item.available and maximum != 0:
		return "invalid_legal_max"
	if not item.batchable and maximum > 1:
		return "invalid_legal_max"
	if item.has("description") and not item.description is String:
		return "invalid_description"

	if item.unit_price != expected[0]:
		return "invalid_unit_price"
	@warning_ignore("integer_division")
	var largest_quantity: int = 9223372036854775807 / int(item.unit_price)
	if maximum > largest_quantity:
		return "invalid_legal_max"
	if item.currency != expected[1]:
		return "invalid_currency"
	if item.batchable != expected[2]:
		return "invalid_batchable"
	if not _valid_texture(item.card_art, Vector2(28, 28)):
		return "invalid_card_art"
	if not _valid_texture(item.inspector_art, Vector2(56, 56)):
		return "invalid_inspector_art"
	return ""


static func _valid_texture(value: Variant, expected_size: Vector2) -> bool:
	return value is Texture2D and (value as Texture2D).get_size() == expected_size


static func _public_item(item: Dictionary) -> Dictionary:
	var result := {
		"id": item.id,
		"name": item.name,
		"unit_price": item.unit_price,
		"currency": item.currency,
		"available": item.available,
		"batchable": item.batchable,
		"legal_max": item.legal_max,
		"card_art": item.card_art,
		"inspector_art": item.inspector_art,
		"blank": false,
	}
	if item.has("description"):
		result["description"] = item.description
	return result


static func _failure(code: String) -> Dictionary:
	return {"ok": false, "code": code, "value": []}

