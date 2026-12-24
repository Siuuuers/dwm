extends "res://addons/gut/test.gd"

const PORT := preload("res://scripts/application/shop/ShopPresentationPort.gd")
const CATALOG := preload("res://scripts/data/DataCatalog.gd")
const GATE := preload("res://scripts/application/transaction/ApplicationMutationGate.gd")

class Issuer extends RefCounted:
	var next := 0

	func issue(purpose: StringName) -> Dictionary:
		next += 1
		var token := "shop-transaction-%d" % next
		var receipt := {"receipt_id": "receipt-%d" % next, "purpose": purpose, "token": token}
		return {"ok": true, "code": &"ok", "value": {"token": token, "issuer_receipt": receipt}, "receipt": receipt}

	func verify_issued(receipt: Dictionary, purpose: StringName) -> Dictionary:
		if receipt.get("purpose") != purpose:
			return {"ok": false, "code": &"wrong_purpose"}
		return {"ok": true, "code": &"ok", "value": {"receipt": receipt.duplicate(true)}}


class SceneOwner extends RefCounted:
	var inventory: Dictionary = {}
	var money := 123
	var coins := 7
	var gate: RefCounted
	var generation := 1
	var previews: Array = []
	var commits: Array = []
	var commit_ok := false
	var occurrence := "scene-a"
	var source_captures := 0

	func _init(value: RefCounted) -> void:
		gate = value

	func get_mutation_gate_instance_id() -> int:
		return gate.get_instance_id()

	func capture_live_session() -> Dictionary:
		return {"ok": true, "value": {"generation": generation}}

	func validate_live_session(handle: Dictionary) -> Dictionary:
		var guarded: Dictionary = gate.guard_external(&"live_session")
		if not guarded.get("ok", false): return guarded
		return {"ok": handle == {"generation": generation}, "code": &"stale_live_session"}

	func capture_scene_shop_context() -> Dictionary:
		source_captures += 1
		return {"ok": true, "value": {"identity": {"generation": generation}, "scene_occurrence": occurrence}}

	func preview_scene_shop_purchase(source_id: String, quantity: int) -> Dictionary:
		previews.append([source_id, quantity])
		return {"ok": true, "value": {"eligible": true, "total": 45 * quantity}}

	func commit_scene_shop_purchase(source_id: String, quantity: int,
			transaction_id: String, issuer_receipt: Dictionary, source_context: Dictionary) -> Dictionary:
		commits.append([source_id, quantity, transaction_id, issuer_receipt, source_context])
		if source_context.scene_occurrence != occurrence:
			return {"ok": false, "code": &"scene_shop_source_changed"}
		return {"ok": commit_ok, "code": &"ok" if commit_ok else &"checkpoint_write_failed"}


func test_scene_retry_keeps_issued_request_and_does_not_requote() -> void:
	var gate := GATE.new()
	var owner := SceneOwner.new(gate)
	var catalog := CATALOG.new()
	var issuer := Issuer.new()
	var port := PORT.new()
	assert_true(port.configure_scene(owner, catalog, issuer, gate).ok)
	assert_false(port.purchase("bookend_keepsake", 1).ok)
	assert_true(port.has_pending_purchase())
	assert_eq(owner.previews, [["priscilla_gift", 1]])
	assert_eq(owner.commits[0][0], "priscilla_gift")
	assert_eq(issuer.next, 1)
	assert_eq(port.purchase("crystal_stutters", 1).code, &"shop_purchase_pending")
	assert_eq(owner.commits.size(), 1)
	owner.commit_ok = true
	assert_true(port.purchase("bookend_keepsake", 1).ok)
	assert_eq(owner.commits[1], owner.commits[0])
	assert_true(is_same(owner.commits[1][4], owner.commits[0][4]))
	assert_true(owner.commits[0][4].identity.is_read_only())
	assert_true(owner.commits[0][3].is_read_only())
	assert_eq(owner.previews.size(), 1)
	assert_eq(owner.source_captures, 1)
	assert_eq(issuer.next, 1)
	assert_false(port.has_pending_purchase())


func test_scene_pending_retry_cannot_cross_session() -> void:
	var gate := GATE.new()
	var owner := SceneOwner.new(gate)
	var catalog := CATALOG.new()
	var issuer := Issuer.new()
	var port := PORT.new()
	assert_true(port.configure_scene(owner, catalog, issuer, gate).ok)
	assert_false(port.purchase("crystal_stutters", 1).ok)
	owner.generation += 1
	assert_eq(port.purchase("crystal_stutters", 1).code, &"stale_live_session")
	assert_eq(owner.commits.size(), 1)
	assert_eq(issuer.next, 1)
	assert_true(port.has_pending_purchase())


func test_scene_configuration_requires_shared_gate_and_stable_owners() -> void:
	var gate := GATE.new()
	var other_gate := GATE.new()
	var owner := SceneOwner.new(gate)
	var catalog := CATALOG.new()
	var issuer := Issuer.new()
	var port := PORT.new()
	assert_eq(port.configure_scene(owner, catalog, issuer, other_gate).code, &"shop_mutation_gate_mismatch")
	assert_true(port.configure_scene(owner, catalog, issuer, gate).ok)
	assert_true(port.configure_scene(owner, catalog, issuer, gate).value.already_configured)
	assert_eq(port.configure_scene(SceneOwner.new(gate), catalog, issuer, gate).code,
		&"shop_presentation_port_already_configured")
	assert_eq(port.configure_scene(owner, CATALOG.new(), issuer, gate).code,
		&"shop_presentation_port_already_configured")
	assert_eq(port.configure_scene(owner, catalog, Issuer.new(), gate).code,
		&"shop_presentation_port_already_configured")


func test_changed_source_releases_refused_pending_without_retargeting_it() -> void:
	var gate := GATE.new()
	var owner := SceneOwner.new(gate)
	var catalog := CATALOG.new()
	var issuer := Issuer.new()
	var port := PORT.new()
	assert_true(port.configure_scene(owner, catalog, issuer, gate).ok)
	assert_false(port.purchase("crystal_stutters", 1).ok)
	owner.occurrence = "scene-b"
	assert_eq(port.purchase("crystal_stutters", 1).code, &"scene_shop_source_changed")
	assert_false(port.has_pending_purchase())
	assert_eq(owner.commits[1][4].scene_occurrence, "scene-a")
	assert_eq(issuer.next, 1)
	owner.commit_ok = true
	assert_true(port.purchase("crystal_stutters", 1).ok)
	assert_eq(owner.commits[2][4].scene_occurrence, "scene-b")
	assert_eq(issuer.next, 2)

func test_catalog_projects_current_balances_with_session_admission() -> void:
	var gate := GATE.new()
	var owner := SceneOwner.new(gate)
	var catalog := CATALOG.new()
	var port := PORT.new()
	assert_true(port.configure_scene(owner, catalog, Issuer.new(), gate).ok)
	assert_eq(port.get_catalog("en").balances, {"money": 123, "coins": 7})
	owner.money = 78
	assert_eq(port.get_catalog("en").balances.money, 78)
	assert_true(port.can_purchase("bookend_keepsake", 1).ok)
	assert_eq(owner.previews, [["priscilla_gift", 1]])
	owner.generation += 1
	assert_false(port.get_catalog("en").ok)


func test_catalog_rows_are_detached_and_ownership_tracks_source_items_across_locales() -> void:
	var gate := GATE.new()
	var owner := SceneOwner.new(gate)
	var port := PORT.new()
	assert_true(port.configure_scene(owner, CATALOG.new(), Issuer.new(), gate).ok)
	var first: Array = port.get_catalog("en").value
	var original: Dictionary = first[5].duplicate()
	assert_eq(original.id, "bookend_keepsake")
	assert_true(original.available)
	first[5].clear()
	first.clear()
	owner.inventory = {"priscilla_gift": 1}
	var owned: Array = port.get_catalog("en").value
	assert_eq(owned[5].name, original.name)
	assert_false(owned[5].available)
	assert_eq(owned[5].legal_max, 0)
	var translated: Array = port.get_catalog("ja").value
	assert_ne(translated[5].name, original.name)
	assert_false(translated[5].available)
	owner.inventory.clear()
	assert_eq(port.get_catalog("en").value[5], original)
	assert_true(port.get_catalog("ja").value[5].available)
	assert_false(owned[5].available)


func test_fixed_catalog_refresh_keeps_copy_detached_and_reads_current_purchase_state() -> void:
	var gate := GATE.new()
	var owner := SceneOwner.new(gate)
	var port := PORT.new()
	assert_true(port.configure_scene(owner, CATALOG.new(), Issuer.new(), gate).ok)
	var first: Dictionary = port.get_catalog("zh-HK")
	var original: Dictionary = first.value[0].duplicate()
	first.value[0].description = "edited"
	first.value[0].name = "edited"
	owner.inventory = {"crystal_stutters": 1}
	owner.money -= original.unit_price
	var refreshed: Dictionary = port.get_catalog("zh_HK")
	assert_eq(refreshed.value[0].name, original.name)
	assert_eq(refreshed.value[0].description, original.description)
	assert_eq(refreshed.balances.money, owner.money)
	assert_false(refreshed.value[0].available)
	assert_eq(refreshed.value[0].legal_max, 0)
	assert_ne(port.get_catalog("en").value[0].description, original.description)
	owner.inventory.clear()
	assert_eq(port.get_catalog("zh-HK").value[0], original)
	assert_false(refreshed.value[0].available)


class MutableCatalog extends RefCounted:
	var items := CATALOG.new().get_shop_items()

	func get_shop_items() -> Array:
		return items


func test_custom_catalog_revalidates_slots_and_replaces_ownership_rules() -> void:
	var gate := GATE.new()
	var owner := SceneOwner.new(gate)
	owner.inventory = {"crystal_stutters": true}
	var port := PORT.new()
	var catalog := MutableCatalog.new()
	assert_true(port.configure_scene(owner, catalog, Issuer.new(), gate).ok)
	catalog.items.reverse()
	var original: Array = port.get_catalog("zh-HK").value
	assert_eq(original[0].id, "crystal_stutters")
	assert_false(original[0].available)
	var crystal: Resource = catalog.items.back()
	catalog.items[-1] = catalog.items[-2]
	assert_eq(port.get_catalog("zh_HK").code, &"shop_catalog_unavailable")
	catalog.items[-1] = crystal
	crystal.max_purchases = 0
	var updated: Array = port.get_catalog("zh_HK").value
	assert_eq(updated[0].name, original[0].name)
	assert_true(updated[0].available)
	assert_eq(updated[0].legal_max, 1)
	assert_false(original[0].available)
	catalog.items[0] = crystal.duplicate()
	catalog.items[0].max_purchases = 1
	assert_true(port.get_catalog("en").value[0].available)


func test_keepsake_copy_overrides_only_the_three_localized_descriptions() -> void:
	var gate := GATE.new()
	var port := PORT.new()
	var catalog := MutableCatalog.new()
	for item: Resource in catalog.items:
		item.description = "custom " + item.id
	assert_true(port.configure_scene(SceneOwner.new(gate), catalog, Issuer.new(), gate).ok)
	for locale: String in ["en", "zh-CN", "zh_HK", "ja", "ko"]:
		var rows: Array = port.get_catalog(locale).value
		var description := ShopCopy.item_description(locale, "crystal_stutters")
		assert_false(description.is_empty())
		for index in 3:
			assert_eq(rows[index].description, description)
		assert_eq(rows[3].description, "custom lavinia_gift")
		assert_eq(rows[7].description, "custom debug_key")
		assert_eq(ShopCopy.item_description(locale, "debug_key"), "")
	assert_eq(ShopCopy.item_description("fr", "crystal_stutters"), "")
