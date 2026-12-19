class_name DataCatalog
extends RefCounted

const _SHOP_REGISTRY := preload("res://scripts/domain/shop/MinesweeperShopRegistry.gd")

const _KEEPSAKE := {"currency": "money", "price": 45}
const _GIFT := {"currency": "minesweeper_coin", "price": 3, "gift": true, "special": true}
const _SHOP_ROWS := {
	"crystal_stutters": _KEEPSAKE,
	"inked_silk_string": _KEEPSAKE,
	"letter_with_wax_seal": _KEEPSAKE,
	"lavinia_gift": _GIFT,
	"sylvia_gift": _GIFT,
	"priscilla_gift": _GIFT,
	"lucky_charm": {},
	"debug_key": {},
	"supportz": {"secret": true},
}

const MINESWEEPER_TASK_IDS := [
	"complete_beginner", "complete_intermediate", "complete_expert",
	"no_flag_finish", "foresight_finish",
	"perfect_beginner", "perfect_intermediate", "perfect_expert",
	"win_win_win",
]

func get_shop_records() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	for item_id: String in _SHOP_ROWS:
		var row := get_shop_item(item_id)
		if not row.is_empty():
			records.append(row)
	return records


func get_shop_items() -> Array:
	var out: Array = []
	for row: Dictionary in get_shop_records():
		var item_id: String = row.id
		var item := ShopItemData.new()
		item.id = item_id
		item.display_name = item_id.capitalize()
		item.localization_key = "shop.item." + item_id
		item.price = row.price
		item.currency = row.currency
		item.effect_ids = row.effect_ids
		item.max_purchases = row.max_purchases
		item.icon_text = item_id.substr(0, 1).to_upper()
		item.image_path = "res://art/shop/" + item_id + ".png"
		item.is_gift = row.is_gift
		item.is_special_gift = row.is_special_gift
		item.is_visible_in_shop = row.is_visible_in_shop
		item.is_secret_buy_button = row.is_secret_buy_button
		item.secret_accessibility_label_key = row.secret_accessibility_label_key
		out.append(item)
	return out


func get_shop_item(item_id: String) -> Dictionary:
	if not _SHOP_ROWS.has(item_id):
		return {}
	var row: Dictionary = _SHOP_ROWS[item_id]
	var currency: String
	var price: int
	var effects: Array[String] = []
	var maximum := 1
	if row.has("currency"):
		currency = row.currency
		price = row.price
		effects.append("inventory:add:" + item_id)
	else:
		var fetched := _SHOP_REGISTRY.get_record(item_id)
		if not fetched.ok:
			return {}
		var record: Dictionary = fetched.value.record
		currency = record.currency
		price = record.price
		effects.assign(record.effect_ids)
		maximum = record.cap.per_branch
	var secret: bool = row.get("secret", false)
	return {
		"id": item_id,
		"currency": currency,
		"price": price,
		"effect_ids": effects,
		"max_purchases": maximum,
		"is_gift": row.get("gift", false),
		"is_special_gift": row.get("special", false),
		"is_visible_in_shop": not secret,
		"is_secret_buy_button": secret,
		"secret_accessibility_label_key": "shop.secret_supportz.accessible_name" if secret else "",
	}


func get_minesweeper_tasks() -> Array:
	var out: Array = []
	for id in MINESWEEPER_TASK_IDS:
		out.append(_make_task(id))
	return out


func _make_task(task_id: String) -> MinesweeperTaskData:
	var t := MinesweeperTaskData.new()
	t.id = task_id
	t.display_name = task_id.capitalize()
	t.localization_key = "minesweeper.task.%s" % task_id
	t.reward_coins = 1
	t.icon_path = "res://art/minesweeper/task_%s.png" % task_id
	return t
