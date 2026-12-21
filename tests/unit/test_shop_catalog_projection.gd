extends "res://addons/gut/test.gd"

const CATALOG_PROJECTION := preload("res://scripts/ui/shop/ShopCatalogProjection.gd")

const ORDER := [
	"crystal_stutters", "inked_silk_string", "letter_with_wax_seal",
	"metronome_keepsake", "pocket_calculator_keepsake", "bookend_keepsake", "lucky_charm",
	"debug_key", "supportz",
]
const SPECS := {
	"crystal_stutters": [45, "money", false],
	"inked_silk_string": [45, "money", false],
	"letter_with_wax_seal": [45, "money", false],
	"lucky_charm": [1, "minesweeper_coin", false],
	"debug_key": [3, "minesweeper_coin", false],
	"bookend_keepsake": [3, "minesweeper_coin", false],
	"metronome_keepsake": [3, "minesweeper_coin", false],
	"pocket_calculator_keepsake": [3, "minesweeper_coin", false],
}


func test_shuffled_owner_rows_are_reordered_and_private_keys_are_removed() -> void:
	var rows := _valid_rows()
	rows.reverse()
	rows[0]["effect_ids"] = ["secret"]
	rows[0]["purchase_count"] = 99
	var result: Dictionary = CATALOG_PROJECTION.project(rows)

	assert_true(result["ok"])
	assert_eq(_ids(result["value"]), ORDER)
	var projected: Dictionary = result["value"][7]
	assert_eq(projected.keys().size(), 10)
	assert_false(projected.has("effect_ids"))
	assert_false(projected.has("purchase_count"))
	var allowed := ["id", "name", "unit_price", "currency", "available", "batchable", "legal_max", "card_art", "inspector_art", "blank"]
	allowed.sort()
	for record: Dictionary in result.value:
		if record.blank: continue
		var keys: Array = record.keys()
		keys.sort()
		assert_eq(keys, allowed)


func test_every_catalog_rotation_preserves_slots_and_rejects_a_repeated_item() -> void:
	var rows := _valid_rows()
	var expected := CATALOG_PROJECTION.project(rows)
	assert_true(expected.ok)
	for index in rows.size():
		rows.push_back(rows.pop_front())
		var result := CATALOG_PROJECTION.project(rows)
		assert_eq(result, expected)
		var duplicate := rows.duplicate()
		duplicate[-1] = rows[0]
		assert_eq(CATALOG_PROJECTION.project(duplicate).code, "duplicate_item_id")


func test_rejects_missing_duplicate_unknown_and_old_keepsake_ids() -> void:
	var missing := _valid_rows()
	missing.pop_back()
	assert_false(CATALOG_PROJECTION.project(missing)["ok"])

	var duplicate := _valid_rows()
	duplicate[7] = duplicate[0].duplicate()
	assert_eq(CATALOG_PROJECTION.project(duplicate)["code"], "duplicate_item_id")

	var unknown := _valid_rows()
	unknown[7]["id"] = "unknown_item"
	assert_eq(CATALOG_PROJECTION.project(unknown)["code"], "unknown_item_id")

	var old_keepsake := _valid_rows()
	old_keepsake[5]["id"] = "priscilla_gift"
	assert_eq(CATALOG_PROJECTION.project(old_keepsake)["code"], "unknown_item_id")


func test_rejects_bad_price_art_and_field_types() -> void:
	var bad_price := _valid_rows()
	bad_price[0]["unit_price"] = 19
	assert_eq(CATALOG_PROJECTION.project(bad_price)["code"], "invalid_unit_price")

	var bad_art := _valid_rows()
	bad_art[0]["card_art"] = _texture(27, 28)
	assert_eq(CATALOG_PROJECTION.project(bad_art)["code"], "invalid_card_art")

	var bad_type := _valid_rows()
	bad_type[0]["legal_max"] = 2.0
	assert_eq(CATALOG_PROJECTION.project(bad_type)["code"], "invalid_legal_max")

	var non_record := _valid_rows()
	non_record[0] = "crystal_stutters"
	assert_eq(CATALOG_PROJECTION.project(non_record)["code"], "invalid_item_type")


func test_sold_out_item_stays_in_its_fixed_slot() -> void:
	var rows := _valid_rows()
	rows[0]["available"] = false
	rows[0]["legal_max"] = 0
	var value: Array = CATALOG_PROJECTION.project(rows)["value"]
	assert_eq(value[0]["id"], "crystal_stutters")
	assert_false(value[0]["available"])
	assert_eq(value[0]["legal_max"], 0)

func test_rejects_contradictory_maximum_but_accepts_unaffordable_available() -> void:
	var rows := _valid_rows()
	var crystal_index := ORDER.find("crystal_stutters")
	rows[crystal_index].available = false
	assert_eq(CATALOG_PROJECTION.project(rows).code, "invalid_legal_max")
	rows[crystal_index].available = true
	rows[crystal_index].legal_max = 0
	var projected: Dictionary = CATALOG_PROJECTION.project(rows)
	assert_true(projected.ok)
	if projected.ok: assert_eq(projected.value[crystal_index].legal_max, 0)

func test_maximum_cannot_overflow_exact_currency_total() -> void:
	var rows := _valid_rows()
	rows[0].legal_max = 9223372036854775807
	assert_eq(CATALOG_PROJECTION.project(rows).code, "invalid_legal_max")


func test_supportz_blank_has_only_public_blank_fields_in_both_states() -> void:
	for eligible: bool in [false, true]:
		var blank: Dictionary = CATALOG_PROJECTION.project(_valid_rows(), eligible)["value"][8]
		assert_eq(blank, {"id": "supportz", "blank": true, "actionable": eligible})


func test_projected_records_are_detached_from_owner_record_mutation() -> void:
	var rows := _valid_rows()
	rows[0]["description"] = "A sealed vending cup."
	var result: Dictionary = CATALOG_PROJECTION.project(rows)
	rows[0]["name"] = "Changed"
	rows[0]["description"] = "Changed"
	rows[0]["private"] = true
	assert_eq(result["value"][0]["name"], "Crystal Stutters")
	assert_eq(result["value"][0]["description"], "A sealed vending cup.")
	assert_false(result["value"][0].has("private"))


func _valid_rows() -> Array:
	var rows: Array = []
	for item_id: String in ORDER:
		if item_id == "supportz":
			continue
		var spec: Array = SPECS[item_id]
		rows.append({
			"id": item_id,
			"name": {"bookend_keepsake": "Bookend", "metronome_keepsake": "Metronome", "pocket_calculator_keepsake": "Pocket Calculator"}.get(item_id, item_id.capitalize()),
			"unit_price": spec[0],
			"currency": spec[1],
			"available": true,
			"batchable": spec[2],
			"legal_max": 1,
			"card_art": _texture(28, 28),
			"inspector_art": _texture(56, 56),
		})
	return rows


func _texture(width: int, height: int) -> ImageTexture:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(image)


func _ids(value: Array) -> Array:
	var result: Array = []
	for item: Dictionary in value:
		result.append(item["id"])
	return result

