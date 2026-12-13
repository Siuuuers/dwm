extends Node

const _FRIEND_IDS := ["priscilla", "lavinia", "sylvia"]
const _ATTITUDES := ["impressed", "amused", "concerned", "upset", "mad", "lovely"]
const _INVENTORY_ITEMS := [
	"crystal_stutters", "inked_silk_string", "letter_with_wax_seal",
	"pineapple_bun", "quiet_tea", "lucky_charm", "debug_key",
	"priscilla_gift", "lavinia_gift", "sylvia_gift",
]

static var _compound_effect_ids := {
	"inter_friend_affection:priscilla:lavinia:+1": true,
	"inter_friend_affection:priscilla:lavinia:-1": true,
	"inter_friend_affection:lavinia:priscilla:+1": true,
	"inter_friend_affection:lavinia:priscilla:-1": true,
	"minesweeper:round_floor:-1": true,
	"minesweeper:max_rounds:+1": true,
}

var _fixed_effects: Dictionary = {}


static func _static_init() -> void:
	for item in _INVENTORY_ITEMS:
		_compound_effect_ids["inventory:add:%s" % item] = true
	for friend in _FRIEND_IDS:
		for delta in ["+1", "+2", "-1"]:
			_compound_effect_ids["affection:%s:%s" % [friend, delta]] = true
		for attitude in _ATTITUDES:
			_compound_effect_ids["friend_attitude:%s:%s" % [friend, attitude]] = true
	_compound_effect_ids.make_read_only()


func _ready() -> void:
	_build_fixed_effects()


func _build_fixed_effects() -> void:
	for delta in [1, 2, 3, 4]:
		_fixed_effects["pressure:+%d" % delta] = {"kind": "stat", "stat": "pressure", "delta": delta}
		_fixed_effects["pressure:-%d" % delta] = {"kind": "stat", "stat": "pressure", "delta": -delta}
	for amt in [1, 5, 6, 9, 10, 12, 20, 27, 30, 45, 54]:
		_fixed_effects["money:+%d" % amt] = {"kind": "money", "delta": amt}
	for amt in [5, 10, 15, 20, 25, 30, 35, 40, 45]:
		_fixed_effects["money:-%d" % amt] = {"kind": "money", "delta": -amt}
	_fixed_effects["coin:+1"] = {"kind": "coin", "delta": 1}
	_fixed_effects["coin:-1"] = {"kind": "coin", "delta": -1}
	_fixed_effects["coin:-2"] = {"kind": "coin", "delta": -2}
	_fixed_effects["coin:-3"] = {"kind": "coin", "delta": -3}


func _normalize(effect_id: String) -> String:
	return effect_id.strip_edges().to_lower()


func is_effect_known(effect_id: String) -> bool:
	var id := _normalize(effect_id)
	return _fixed_effects.has(id) or _compound_effect_ids.has(id)


func are_effect_ids_known(effect_ids: Array) -> bool:
	for raw in effect_ids:
		if typeof(raw) != TYPE_STRING:
			return false
		if not is_effect_known(raw):
			return false
	return true


func resolve_effects(effect_ids: Array) -> Dictionary:
	var descriptors: Array = []
	for raw in effect_ids:
		if typeof(raw) != TYPE_STRING:
			return {"ok": false, "code": &"invalid_effect_ids", "message": "every effect id must be a String", "details": {}}
		var id := _normalize(raw)
		if not is_effect_known(id):
			return {"ok": false, "code": &"unknown_effect_id", "message": id, "details": {}}
		descriptors.append({"effect_id": id})
	return {"ok": true, "code": &"ok", "value": {"descriptors": descriptors}, "receipt": {}}


func apply_resolved_descriptors(target: Object, descriptors: Array) -> Dictionary:
	if target == null:
		return {"ok": false, "code": &"invalid_apply_target", "message": "target is required", "details": {}}
	for descriptor in descriptors:
		if typeof(descriptor) != TYPE_DICTIONARY or not (descriptor as Dictionary).has("effect_id"):
			return {"ok": false, "code": &"invalid_descriptor", "message": str(descriptor), "details": {}}
		var effect_id: Variant = (descriptor as Dictionary)["effect_id"]
		if typeof(effect_id) != TYPE_STRING or not is_effect_known(effect_id):
			return {"ok": false, "code": &"unknown_effect_id", "message": str(effect_id), "details": {}}
	for descriptor in descriptors:
		_apply_single(target, _normalize(str((descriptor as Dictionary)["effect_id"])))
	return {"ok": true, "code": &"ok", "value": {"applied": descriptors.size()}, "receipt": {}}


func apply_effect_ids(effect_ids: Array, source: String = "") -> bool:
	if not are_effect_ids_known(effect_ids):
		push_warning("EffectResolver: unknown effect id(s) in %s; applying nothing. Source: %s" % [str(effect_ids), source])
		return false
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		push_warning("EffectResolver: GameState autoload not found; cannot apply effects.")
		return false
	for raw in effect_ids:
		_apply_single(gs, _normalize(raw))
	return true


func _apply_single(gs: Node, id: String) -> void:
	if _fixed_effects.has(id):
		var d: Dictionary = _fixed_effects[id]
		match d["kind"]:
			"stat":
				gs.change_stat(d["stat"], d["delta"])
			"money":
				gs.change_money(d["delta"])
			"coin":
				gs.change_coins(d["delta"])
		return
	var parts := id.split(":")
	match parts[0]:
		"inventory":
			gs.add_inventory(parts[2], 1)
		"affection":
			gs.change_affection(parts[1], int(parts[2]))
		"friend_attitude":
			gs.set_friend_attitude(parts[1], parts[2])
		"inter_friend_affection":
			gs.change_inter_friend_affection(parts[1], parts[2], int(parts[3]))
		"minesweeper":
			gs.change_minesweeper_round_floor(-1)
