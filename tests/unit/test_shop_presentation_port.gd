extends "res://addons/gut/test.gd"

const PORT := preload("res://scripts/application/shop/ShopPresentationPort.gd")
const DATA_CATALOG := preload("res://scripts/data/DataCatalog.gd")
const GATE := preload("res://scripts/application/transaction/ApplicationMutationGate.gd")
const ITEM_ART := preload("res://scripts/ui/shop/ShopItemArt.gd")
const ART_MANIFEST := preload("res://scripts/data/ArtManifest.gd")

const PUBLIC_ORDER := [
	"crystal_stutters", "inked_silk_string", "letter_with_wax_seal",
	"metronome_keepsake", "pocket_calculator_keepsake", "bookend_keepsake", "lucky_charm", "debug_key",
]


const SCENE := preload("res://tests/unit/test_scene_shop_presentation_port.gd")

var _gate: RefCounted
var _game_state: SCENE.SceneOwner
var _issuer: SCENE.Issuer
var _port: RefCounted


func before_each() -> void:
	_gate = GATE.new()
	_game_state = SCENE.SceneOwner.new(_gate)
	_issuer = SCENE.Issuer.new()
	_port = PORT.new()
	var configured: Dictionary = _port.configure_scene(_game_state, DATA_CATALOG.new(), _issuer, _gate)
	assert_true(configured.get("ok", false), JSON.stringify(configured))


func test_catalog_projects_all_current_items_from_the_authoritative_nine_templates() -> void:
	var result: Dictionary = _port.get_catalog("zh_CN")
	assert_true(result.get("ok", false), JSON.stringify(result))
	var rows: Array = result["value"]
	assert_eq(rows.size(), 8, "Supportz remains the secret structural position")
	var ids: Array = []
	var art_signatures: Array[String] = []
	for row: Dictionary in rows:
		ids.append(row["id"])
		assert_eq((row["card_art"] as Texture2D).get_size(), Vector2(28, 28))
		assert_eq((row["inspector_art"] as Texture2D).get_size(), Vector2(56, 56))
		var card: Image = row.card_art.get_image()
		var inspector: Image = row.inspector_art.get_image()
		var opaque := 0
		var partial_alpha := 0
		var mismatched := 0
		for y: int in range(28):
			for x: int in range(28):
				var pixel := card.get_pixel(x,y)
				if pixel.a == 1.0: opaque += 1
				elif pixel.a != 0.0: partial_alpha += 1
				for offset: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
					if inspector.get_pixelv(Vector2i(x,y)*2+offset) != pixel: mismatched += 1
		assert_gt(opaque,0,row.id+": visible object")

		assert_lt(opaque,28*28,row.id+": transparent surround")
		assert_eq(partial_alpha,0,row.id+": crisp pixel edges")

		assert_eq(mismatched,0,row.id+": inspector is the same object at exact double coverage")
		var signature := card.get_data().hex_encode().sha256_text()
		assert_false(art_signatures.has(signature),row.id+": distinct item artwork")
		art_signatures.append(signature)
	assert_eq(ids, PUBLIC_ORDER)
	assert_null(ITEM_ART.texture("supportz",28),"The secret position gains no public artwork")
	assert_null(ITEM_ART.texture("supportz",56))
	assert_eq(rows[0]["name"], preload("res://scripts/ui/shop/ShopCopy.gd").item_name("zh_CN", "crystal_stutters"))
	assert_eq(rows[0]["unit_price"], 45)
	assert_eq(rows[0]["legal_max"], 1)
	assert_eq(rows[5]["id"], "bookend_keepsake")
	assert_eq(rows[5]["unit_price"], 3)


func test_item_art_cache_survives_locale_reconfiguration_and_sold_out_facts() -> void:
	var original: Array = _port.get_catalog("en").value
	assert_true(_port.configure_scene(_game_state, _port._data_catalog, _issuer, _gate).ok)
	for language: String in ["zh_CN","zh_HK","ja","ko","en"]:
		var localized: Array = _port.get_catalog(language).value
		for index: int in original.size():
			assert_same(localized[index].card_art,original[index].card_art)
			assert_same(localized[index].inspector_art,original[index].inspector_art)
			for key: String in ["id","unit_price","currency","available","batchable","legal_max"]:
				assert_eq(localized[index][key],original[index][key],language+": art does not change "+key)
	_game_state.inventory["lucky_charm"] = 1
	var sold_out: Array = _port.get_catalog("en").value
	assert_false(sold_out[PUBLIC_ORDER.find("lucky_charm")].available)
	assert_eq(sold_out[PUBLIC_ORDER.find("lucky_charm")].legal_max,0)
	for index: int in original.size():
		assert_same(sold_out[index].card_art,original[index].card_art)
		assert_same(sold_out[index].inspector_art,original[index].inspector_art)
		var expected: Dictionary = original[index].duplicate()
		if expected.id == "lucky_charm":
			expected.available = false
			expected.legal_max = 0
		assert_eq(sold_out[index],expected,"Only the owner's availability facts change")
	assert_eq(_issuer.next,0,"Art and catalog queries do not issue purchase identities")
	assert_true(_game_state.commits.is_empty())


func test_valid_authored_item_pair_takes_precedence_over_code_art() -> void:
	# Resource cache fixtures exercise the real manifest without writing imported assets.
	var authored: Array[Texture2D] = []
	for size: int in [28,56]:
		var image := Image.create(size,size,false,Image.FORMAT_RGBA8)
		image.fill(Color("e9bb65"))
		var texture := ImageTexture.create_from_image(image)
		var path := "res://tests/fixtures/shop-authored-%d.png" % size
		texture.take_over_path(path)
		authored.append(texture)
		ART_MANIFEST.set_overlay_info("shop","crystal_stutters."+("card" if size == 28 else "inspector"),
			path,Vector2i(size,size),"test fixture")
	var rows: Array = _port.get_catalog("en").value
	assert_same(rows[0].card_art,authored[0])
	assert_same(rows[0].inspector_art,authored[1])
	var repeated: Array = _port.get_catalog("en").value
	assert_same(repeated[0].card_art,authored[0])
	assert_same(repeated[0].inspector_art,authored[1])
	ART_MANIFEST.reload_placements()


func test_retired_direct_purchase_commands_have_no_side_effects() -> void:
	for item_id: String in ["coffee", "pep_note", "bandage_pack", "healthy_meal", "protein_box"]:
		assert_eq(_port.can_purchase(item_id).code, &"unregistered_shop_item")
		assert_eq(_port.purchase(item_id, 1).code, &"unregistered_shop_item")
	assert_eq(_issuer.next, 0)
	assert_true(_game_state.previews.is_empty())
	assert_true(_game_state.commits.is_empty())

class ForgedRetiredCatalog extends RefCounted:
	func get_shop_items() -> Array:
		return []

	func get_shop_item(item_id: String) -> Dictionary:
		return {"id": item_id, "price": 1, "currency": "money", "max_purchases": 1,
			"effect_ids": ["pressure:-1"]}

func test_forged_catalog_cannot_revive_retired_purchase() -> void:
	var port := PORT.new()
	assert_true(port.configure_scene(_game_state, ForgedRetiredCatalog.new(), _issuer, _gate).ok)
	for item_id: String in ["coffee", "pep_note", "bandage_pack", "healthy_meal", "protein_box"]:
		assert_eq(port.purchase(item_id, 1).code, &"unregistered_shop_item")
	assert_eq(_issuer.next, 0)
	assert_true(_game_state.previews.is_empty())
	assert_true(_game_state.commits.is_empty())


class ChangingCatalog extends DataCatalog:
	var price := 45

	func get_shop_items() -> Array:
		var items := super.get_shop_items()
		items[0].price = price
		return items


func test_refresh_isolates_returned_rows_and_rechecks_owner_and_session() -> void:
	var first: Dictionary = _port.get_catalog("en")
	first.value[0].unit_price = 0
	first.value[0].name = "changed"
	first.value.pop_back()
	_game_state.inventory["priscilla_gift"] = 1
	_game_state.money = 17
	_game_state.coins = 2
	var next: Dictionary = _port.get_catalog("ja")
	assert_eq(next.value.size(), 8)
	assert_eq(next.value[0].unit_price, 45)
	assert_eq(next.value[0].name, preload("res://scripts/ui/shop/ShopCopy.gd").item_name("ja", "crystal_stutters"))
	assert_false(next.value[5].available)
	assert_eq(next.balances, {"money": 17, "coins": 2})
	_game_state.generation += 1
	assert_eq(_port.get_catalog("en").code, &"stale_live_session")


func test_injected_catalog_subclasses_can_change_between_refreshes() -> void:
	var catalog := ChangingCatalog.new()
	var port := PORT.new()
	assert_true(port.configure_scene(_game_state, catalog, _issuer, _gate).ok)
	assert_eq(port.get_catalog("en").value[0].unit_price, 45)
	catalog.price = 46
	assert_eq(port.get_catalog("en").value[0].unit_price, 46)
