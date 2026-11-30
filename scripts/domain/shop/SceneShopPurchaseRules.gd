extends RefCounted
const GAMEPLAY_KEYS := ["money", "coins", "minesweeper_round_floor", "stats", "inventory"]
const MAX_INTEGER: int = 9223372036854775807
const SPECIAL_IDS: Array[String] = ["supportz", "lucky_charm", "debug_key"]


static func prepare_purchase(gameplay: Dictionary, item_record: Dictionary, quantity: Variant,
		supportz_effect: Dictionary = {}) -> Dictionary:
	if typeof(quantity) != TYPE_INT or quantity < 1:
		return _fail(&"invalid_quantity")
	for key: String in ["id", "currency"]:
		if typeof(item_record.get(key)) != TYPE_STRING or item_record[key].is_empty():
			return _fail(&"invalid_shop_item")
	if typeof(item_record.get("price")) != TYPE_INT or item_record.price <= 0 \
			or typeof(item_record.get("max_purchases")) != TYPE_INT or item_record.max_purchases < 0 \
			or not item_record.get("effect_ids") is Array or item_record.effect_ids.is_empty():
		return _fail(&"invalid_shop_item")
	var item_id: String = item_record.id
	if (item_id in SPECIAL_IDS and quantity != 1) \
			or (item_record.max_purchases == 0 and quantity != 1) \
			or (item_record.max_purchases > 0 and quantity > item_record.max_purchases):
		return _fail(&"invalid_quantity")
	@warning_ignore("integer_division")
	var maximum_price: int = MAX_INTEGER / quantity
	if item_record.price > maximum_price:
		return _fail(&"invalid_shop_price")
	var total: int = item_record.price * quantity
	for key: String in ["money", "coins", "minesweeper_round_floor"]:
		if typeof(gameplay.get(key)) != TYPE_INT:
			return _fail(&"invalid_shop_gameplay")
	if gameplay.money < -30 or gameplay.coins < 0 \
			or gameplay.minesweeper_round_floor < -3 or gameplay.minesweeper_round_floor > 0 \
			or not gameplay.get("stats") is Dictionary or not gameplay.get("inventory") is Dictionary:
		return _fail(&"invalid_shop_gameplay")
	if typeof(gameplay.stats.get("pressure")) != TYPE_INT \
			or gameplay.stats.pressure < 0 or gameplay.stats.pressure > 12:
		return _fail(&"invalid_shop_gameplay")
	for key: Variant in gameplay.inventory:
		if typeof(key) != TYPE_STRING or typeof(gameplay.inventory[key]) != TYPE_INT or gameplay.inventory[key] < 0:
			return _fail(&"invalid_shop_gameplay")
	var changes := {}
	match item_record.currency:
		"money":
			if gameplay.money < 0 or (total > gameplay.money and total - gameplay.money > 30):
				return _fail(&"insufficient_funds")
			changes.money = gameplay.money - total
		"minesweeper_coin":
			if gameplay.coins < total: return _fail(&"insufficient_funds")
			changes.coins = gameplay.coins - total
		_:
			return _fail(&"invalid_shop_currency")
	var applied_effects: Array[String] = []
	for raw: Variant in item_record.effect_ids:
		if typeof(raw) != TYPE_STRING or raw in applied_effects: return _fail(&"invalid_shop_effect")
		var effect_id: String = raw
		if effect_id in ["pressure:-1", "pressure:-2", "pressure:-3", "pressure:-4"]:
			var reduction: int = int(effect_id.get_slice(":", 1))
			var pressure: int = changes.get("stats", gameplay.stats).pressure
			changes.stats = gameplay.stats.merged({"pressure": maxi(0, pressure + reduction * mini(quantity, 12))}, true)
		elif effect_id == "inventory:add:" + item_id:
			var owned: int = gameplay.inventory.get(item_id, 0)
			if item_record.max_purchases == 1 and owned > 0: return _fail(&"item_already_owned")
			if owned > MAX_INTEGER - quantity: return _fail(&"inventory_overflow")
			changes.inventory = gameplay.inventory.merged({item_id: owned + quantity}, true)
		elif effect_id == "minesweeper:round_floor:-1" and item_id == "supportz":
			if not _supportz_effect_valid(supportz_effect, gameplay.minesweeper_round_floor):
				return _fail(&"invalid_supportz_effect")
			changes.minesweeper_round_floor = supportz_effect.new_round_floor
		else:
			return _fail(&"invalid_shop_effect")
		applied_effects.append(effect_id)
	if item_id == "supportz" and applied_effects != ["minesweeper:round_floor:-1"]:
		return _fail(&"invalid_supportz_effect")
	if item_id != "supportz" and not supportz_effect.is_empty(): return _fail(&"invalid_supportz_effect")
	return {"ok": true, "code": &"ok", "value": {"gameplay": changes,
		"purchase": {"item_id": item_id, "quantity": quantity, "currency": item_record.currency,
			"unit_price": item_record.price, "effect_ids": applied_effects}}}


static func _supportz_effect_valid(effect: Dictionary, current_floor: int) -> bool:
	if effect.size() != 5: return false
	for key: String in ["effect_id", "previous_round_floor", "new_round_floor", "causal_day_instance", "transaction_id"]:
		if not effect.has(key): return false
	return effect.effect_id == "minesweeper:round_floor:-1" \
		and typeof(effect.previous_round_floor) == TYPE_INT and effect.previous_round_floor == current_floor \
		and typeof(effect.new_round_floor) == TYPE_INT and effect.new_round_floor == current_floor - 1 \
		and effect.new_round_floor >= -3 \
		and typeof(effect.causal_day_instance) == TYPE_STRING and not effect.causal_day_instance.strip_edges().is_empty() \
		and typeof(effect.transaction_id) == TYPE_STRING and not effect.transaction_id.strip_edges().is_empty()


static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "value": {}}
