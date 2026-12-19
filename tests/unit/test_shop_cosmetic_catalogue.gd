extends GutTest

const CATALOG := preload("res://scripts/data/DataCatalog.gd")
const COPY := preload("res://scripts/ui/shop/ShopCopy.gd")
const ART := preload("res://scripts/ui/shop/ShopItemArt.gd")
const KEEPSAKES := ["crystal_stutters", "inked_silk_string", "letter_with_wax_seal"]

func test_nine_items_keep_inventory_only_effects_and_requested_order() -> void:
	var catalog := CATALOG.new()
	var ids: Array = []
	for item in catalog.get_shop_items(): ids.append(item.id)
	assert_eq(ids, ["crystal_stutters", "inked_silk_string", "letter_with_wax_seal",
		"lavinia_gift", "sylvia_gift", "priscilla_gift", "lucky_charm", "debug_key", "supportz"])
	for id: String in KEEPSAKES:
		var item: Dictionary = catalog.get_shop_item(id)
		assert_eq(item.price, 45)
		assert_eq(item.currency, "money")
		assert_eq(item.max_purchases, 1)
		assert_eq(item.effect_ids, ["inventory:add:" + id])
		for locale: String in ["en", "zh_CN", "zh_HK", "ja", "ko"]:
			assert_false(COPY.item_name(locale, id).is_empty())
			assert_false(COPY.item_description(locale, id).is_empty())
		for size: int in [28, 56]: assert_not_null(ART.texture(id, size))

func test_all_shop_icons_match_original_pixels_at_both_sizes() -> void:
	# Original 8630b25b RGBA signatures, including Godot's transparent-white surround.
	var signatures := {
		"lucky_charm": "cd8b20a974cf74a9550aa7b168a5d03fc2461206942716cc75f5573c64331c7e",
		"debug_key": "ba911428ff291657d9118437e9152747b818199ae43f8afb2f462445f9b379ba",
	}
	signatures.merge({
		"crystal_stutters": "f4d2267d568b4c346a1dc13b36a108b7d96771bef0c4acd40c5a290864e6f90d",
		"inked_silk_string": "8aff331aa9d15bb6b397114f5a94cff88a583da9629c36f1f37384e3d4ab61d2",
		"letter_with_wax_seal": "dbe03da0af131bd9da93e6aedf8bd0fdab4f51bc763f754a9ddf6ce6b79d6b79",
		"metronome_keepsake": "e2c7e9d9cb0d5f1abb9b76e03249dcb517b4c4bf7ff3b0ddf2105c1c8237babe",
		"pocket_calculator_keepsake": "1061b88b5077361975d1376597379556c3862c3fffd5134ee40294035c8d1b7e",
		"bookend_keepsake": "3032081b386f4e174db9bd7033799aaf68c15dcab9a93c34563875a38891b713",
	})
	for id: String in signatures:
		var actual: Image = ART.texture(id, 28).get_image()
		assert_eq(actual.get_data().hex_encode().sha256_text(), signatures[id], id)
		actual.resize(56, 56, Image.INTERPOLATE_NEAREST)
		var inspector: Image = ART.texture(id, 56).get_image()
		assert_eq(inspector.get_data(), actual.get_data(), id)
	assert_null(ART.texture("unknown", 28))
	assert_null(ART.texture("debug_key", 42))
