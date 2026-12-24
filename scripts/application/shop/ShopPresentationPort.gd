class_name ShopPresentationPort
extends RefCounted
const ART_MANIFEST := preload("res://scripts/data/ArtManifest.gd")
const ITEM_ART := preload("res://scripts/ui/shop/ShopItemArt.gd")


signal catalog_changed

const _COPY := preload("res://scripts/ui/shop/ShopCopy.gd")
const _PUBLIC_ORDER: Array[String] = [
	"crystal_stutters", "inked_silk_string", "letter_with_wax_seal",
	"metronome_keepsake", "pocket_calculator_keepsake", "bookend_keepsake",
	"lucky_charm", "debug_key",
]
const _SOURCE_TO_PUBLIC := {
	"priscilla_gift": "bookend_keepsake",
	"lavinia_gift": "metronome_keepsake",
	"sylvia_gift": "pocket_calculator_keepsake",
}
const _PUBLIC_TO_SOURCE := {
	"bookend_keepsake": "priscilla_gift",
	"metronome_keepsake": "lavinia_gift",
	"pocket_calculator_keepsake": "sylvia_gift",
}
const _FIXED_CATALOG := preload("res://scripts/data/DataCatalog.gd")

var _game_state: Object
var _data_catalog: Object
var _identity_issuer: Object
var _mutation_gate: Object
var _art: Dictionary = {28: {}, 56: {}}
var _fixed_rows := []
var _fixed_locale := ""
var _ownership := {}
var _pending_purchase: Dictionary = {}
var _session_handle: Dictionary = {}


func configure_scene(game_state: Object, data_catalog: Object, identity_issuer: Object,
		mutation_gate: Object) -> Dictionary:
	if not _has_methods(game_state, ["get_mutation_gate_instance_id", "capture_live_session",
			"validate_live_session", "capture_scene_shop_context", "preview_scene_shop_purchase", "commit_scene_shop_purchase"]):
		return _fail(&"invalid_shop_game_state")
	if not is_instance_valid(data_catalog) or not data_catalog.has_method("get_shop_items"):
		return _fail(&"invalid_shop_data_catalog")
	if not _has_methods(identity_issuer, ["issue", "verify_issued"]):
		return _fail(&"invalid_shop_identity_issuer")
	if not _has_methods(mutation_gate, ["guard_external"]):
		return _fail(&"invalid_shop_mutation_gate")
	if int(game_state.call(&"get_mutation_gate_instance_id")) != mutation_gate.get_instance_id():
		return _fail(&"shop_mutation_gate_mismatch")
	if _game_state != null:
		if _game_state != game_state or _data_catalog != data_catalog \
				or _identity_issuer != identity_issuer or _mutation_gate != mutation_gate:
			return _fail(&"shop_presentation_port_already_configured")
		return _ok({"already_configured": true})
	var captured: Variant = game_state.call(&"capture_live_session")
	if not captured is Dictionary or not captured.get("ok", false) \
			or not captured.get("value") is Dictionary:
		return _fail(&"shop_session_capture_malformed")
	var admitted: Variant = game_state.call(&"validate_live_session", captured.value)
	if not admitted is Dictionary:
		return _fail(&"shop_session_admission_malformed")
	if not admitted.get("ok", false): return admitted
	_session_handle = captured.value
	_game_state = game_state
	_data_catalog = data_catalog
	_identity_issuer = identity_issuer
	_mutation_gate = mutation_gate
	return _ok({"already_configured": false})


func get_catalog(locale: String) -> Dictionary:
	var admitted := _admit_session()
	if not admitted.get("ok", false):
		return admitted
	var locale_id := _COPY._locale_id(locale)
	if locale_id.is_empty():
		return _fail(&"invalid_shop_locale")
	if not _fixed_rows.is_empty():
		return _current_catalog(_fixed_rows, locale_id)
	var fixed: bool = _data_catalog.get_script() == _FIXED_CATALOG
	var source_items: Variant = (_data_catalog as DataCatalog).get_shop_records() if fixed else _data_catalog.call(&"get_shop_items")
	if typeof(source_items) != TYPE_ARRAY or (source_items as Array).size() != _PUBLIC_ORDER.size() + 1:
		return _fail(&"shop_catalog_unavailable")
	var templates := []
	templates.resize(_PUBLIC_ORDER.size())
	_ownership.clear()
	for item: Variant in source_items:
		if not fixed and not item is ShopItemData:
			return _fail(&"shop_catalog_unavailable")
		var source_id: String = item.id
		if source_id == "supportz":
			continue
		var public_id := str(_SOURCE_TO_PUBLIC.get(source_id, source_id))
		var slot := _PUBLIC_ORDER.find(public_id)
		if slot < 0:
			return _fail(&"shop_catalog_copy_unavailable")
		var maximum: int = item.max_purchases
		var command_cap := 1 if maximum == 0 else maximum
		var row := {
			"id": public_id,
			"name": "",
			"unit_price": item.price,
			"currency": item.currency,
			"available": true,
			"batchable": false,
			"legal_max": command_cap,
			"card_art": _texture(public_id, 28),
			"inspector_art": _texture(public_id, 56),
		}
		if not fixed and not item.description.is_empty():
			row["description"] = item.description
		templates[slot] = row
		_ownership[slot] = _ownership_key(maximum, item.effect_ids)
	if templates.has(null):
		return _fail(&"shop_catalog_unavailable")
	if fixed:
		_fixed_rows = templates
	return _current_catalog(templates, locale_id)


func _current_catalog(templates: Array, locale_id: String) -> Dictionary:
	# Only the fixed catalog retains templates. Custom providers supply fresh rows.
	if _fixed_locale != locale_id:
		var names: Dictionary = _COPY._ITEM_NAMES[locale_id]
		var description: String = _COPY.KEEPSAKE_DESCRIPTION[locale_id]
		for row: Dictionary in templates:
			var name: String = names.get(row.id, "")
			if name.is_empty():
				_fixed_locale = ""
				return _fail(&"shop_catalog_copy_unavailable")
			row.name = name
		for id: String in _COPY.KEEPSAKES:
			templates[_PUBLIC_ORDER.find(id)].description = description
	var rows := templates
	if not _fixed_rows.is_empty():
		_fixed_locale = locale_id
		rows = templates.duplicate(true)
	var inventory: Variant = _game_state.get("inventory")
	if inventory is Dictionary and not inventory.is_empty():
		for slot: int in _ownership:
			var key: Variant = _ownership[slot]
			if key != null and inventory.has(key) and _owns(inventory[key]):
				rows[slot].available = false
				rows[slot].legal_max = 0
	var result := _ok(rows)
	result["balances"] = {"money": int(_game_state.get("money")), "coins": int(_game_state.get("coins"))}
	return result


func can_purchase(item_id: String, quantity: int = 1) -> Dictionary:
	var admitted := _admit_session()
	if not admitted.get("ok", false):
		return admitted
	if item_id not in _PUBLIC_ORDER and item_id != "supportz":
		return _fail(&"unregistered_shop_item")
	var source_id := str(_PUBLIC_TO_SOURCE.get(item_id, item_id))
	var preview: Variant = _game_state.call(&"preview_scene_shop_purchase", source_id, quantity)
	return preview if preview is Dictionary else _fail(&"shop_preview_result_malformed")


func has_pending_purchase() -> bool:
	return not _pending_purchase.is_empty()


func purchase(item_id: String, quantity: int) -> Dictionary:
	var admitted := _admit_session()
	if not admitted.get("ok", false): return admitted
	if not _pending_purchase.is_empty():
		if item_id != str(_pending_purchase.get("item_id", "")) or quantity != int(_pending_purchase.get("quantity", 1)):
			return _fail(&"shop_purchase_pending")
		return _retry_purchase()
	var eligible := can_purchase(item_id, quantity)
	if not eligible.get("ok", false):
		return eligible
	var source: Variant = _game_state.call(&"capture_scene_shop_context")
	if not source is Dictionary or not source.get("ok", false):
		return source if source is Dictionary else _fail(&"shop_source_context_malformed")
	if not source.get("value") is Dictionary:
		return _fail(&"shop_source_context_malformed")
	var issued := _issue_transaction()
	if not issued.get("ok", false):
		return issued
	_pending_purchase = {
		"item_id": item_id, "quantity": quantity,
		"source_context": source.value,
		"issuer_receipt": issued.value,
	}
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(_pending_purchase)
	return _retry_purchase()


func _retry_purchase() -> Dictionary:
	var admitted := _admit_session()
	if not admitted.get("ok", false): return admitted
	var item_id: String = _pending_purchase.item_id
	var receipt: Dictionary = _pending_purchase.issuer_receipt
	var committed: Variant = _game_state.call(&"commit_scene_shop_purchase",
		str(_PUBLIC_TO_SOURCE.get(item_id, item_id)), int(_pending_purchase.quantity),
		str(receipt.token), receipt, _pending_purchase.source_context)
	if not committed is Dictionary:
		return _fail(&"shop_scene_commit_result_malformed")
	if committed.get("ok", false):
		_pending_purchase = {}
		catalog_changed.emit()
	elif committed.get("code") == &"scene_shop_source_changed":
		_pending_purchase = {}
	return committed


func _issue_transaction() -> Dictionary:
	var issued: Variant = _identity_issuer.call(&"issue", &"transaction_id")
	if typeof(issued) != TYPE_DICTIONARY or not (issued as Dictionary).get("ok", false):
		return issued if typeof(issued) == TYPE_DICTIONARY else _fail(&"shop_transaction_issue_malformed")
	var value: Variant = (issued as Dictionary).get("value")
	if typeof(value) != TYPE_DICTIONARY or typeof((value as Dictionary).get("issuer_receipt")) != TYPE_DICTIONARY:
		return _fail(&"shop_transaction_issue_malformed")
	var transaction_id := str((value as Dictionary).get("token", ""))
	var receipt: Dictionary = (value as Dictionary)["issuer_receipt"]
	if transaction_id.is_empty() or receipt.get("token") != transaction_id \
			or (issued as Dictionary).get("receipt") != receipt:
		return _fail(&"shop_transaction_issue_malformed")
	var verified: Variant = _identity_issuer.call(&"verify_issued", receipt, &"transaction_id")
	if typeof(verified) != TYPE_DICTIONARY or not (verified as Dictionary).get("ok", false):
		return _fail(&"shop_transaction_issue_unverified")
	return _ok(receipt)


static func _ownership_key(maximum: int, effects: Array) -> Variant:
	if maximum == 1:
		for value: Variant in effects:
			var effect := str(value)
			if effect.begins_with("inventory:add:"):
				return effect.trim_prefix("inventory:add:")
	return null


func _admit_session() -> Dictionary:
	if _game_state == null:
		return _fail(&"shop_presentation_port_unconfigured")
	var admitted: Variant = _game_state.call(&"validate_live_session", _session_handle)
	return admitted if typeof(admitted) == TYPE_DICTIONARY \
		else _fail(&"shop_session_admission_malformed")


func _texture(item_id: String, size: int) -> Texture2D:
	var textures: Dictionary = _art[size]
	if textures.has(item_id):
		return textures[item_id]
	var role := "card" if size == 28 else "inspector"
	var art_id: String = {"lucky_charm": "weighted_plush", "debug_key": "bandage_pack"}.get(item_id, item_id)
	var placed := ART_MANIFEST.get_texture("shop.%s.%s" % [art_id, role], Vector2i(size, size))
	if placed == null:
		placed = ITEM_ART.texture(item_id, size)
	textures[item_id] = placed
	return placed


static func _owns(value: Variant) -> bool:
	return bool(value) if typeof(value) == TYPE_BOOL else float(value) > 0.0 \
		if typeof(value) in [TYPE_INT, TYPE_FLOAT] else false


static func _has_methods(target: Object, methods: Array) -> bool:
	if not is_instance_valid(target):
		return false
	for method: String in methods:
		if not target.has_method(method):
			return false
	return true


static func _ok(value: Variant) -> Dictionary:
	return {"ok": true, "code": &"ok", "value": value, "receipt": {}}


static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "message": "", "details": {}}

