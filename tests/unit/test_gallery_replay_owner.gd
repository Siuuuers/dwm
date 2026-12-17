extends GutTest


const ARCHIVE := preload("res://tests/support/ArchivedProfile.gd")
const REPLAY := preload("res://scripts/application/ending/GalleryReplayOwner.gd")
const SIGNATURE := preload("res://scripts/domain/narrative/PresentationSignature.gd")

class QueryProfile extends "res://autoload/ProfileManager.gd":
	var queries := 0
	func get_reached_presentations(entry_id: String = "") -> Dictionary:
		queries += 1
		return super.get_reached_presentations(entry_id)

class Bridge extends Node:
	signal reached_replay_finished(result: Dictionary)
	func configure_reached_replay(_profile: Object) -> Dictionary: return {"ok": true}

var profile: Node
var bridge: Node
var replay: RefCounted

func before_each() -> void:
	profile = QueryProfile.new()
	add_child_autofree(profile)
	var storage := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new("replay-memory", preload("res://tests/support/FakeFileOps.gd").new())
	assert_true(profile.initialize(storage).ok)
	bridge = Bridge.new()
	add_child_autofree(bridge)
	replay = REPLAY.new()
	assert_true(replay.configure(profile,bridge).ok)

func after_each() -> void:
	await get_tree().process_frame

func _alone(form: String = "alone_normal") -> Dictionary:
	return {"entry_id":"ending.alone.normal" if form == "alone_normal" else "ending.alone.dark_mode",
		"schema_version":1,"fields":{"ending_role":"core","ending_form":form}}

func _record(signature: Dictionary) -> String:
	var recorded: Dictionary = ARCHIVE.presentation(profile, signature)
	assert_true(recorded.get("ok",false),str(recorded))
	return ARCHIVE.SIGNATURE.signature_id(signature).value

func test_gallery_exceptional_variants_are_full_and_pair_alone_reject_solo_fields() -> void:
	var solo := {"tier":"ambiguous","tone":"sweet","attitude":"neutral","echo_ids":[],"miss_reasons":[],"ending_role":"observer_coda","ending_form":"observer_full","residue":false}
	var full := {"entry_id":"ending.priscilla.observer.full","schema_version":1,"fields":solo}
	var residue := full.duplicate(true)
	residue.entry_id = "ending.priscilla.observer.residue"
	residue.fields.ending_form = "observer_residue"
	residue.fields.residue = true
	var full_id := _record(full)
	var residue_id := _record(residue)
	var discovered: Dictionary = ARCHIVE.ending(profile, "ending.priscilla.observation","fixture:observer")
	assert_true(discovered.get("ok",false),str(discovered))
	if not discovered.get("ok",false): return
	var variants: Dictionary = replay.get_variants("ending.priscilla.observer")
	assert_true(variants.get("ok",false),str(variants))
	if not variants.get("ok",false): return
	assert_eq(variants.value.records.size(),1)
	assert_eq(variants.value.records[0].signature_id,full_id)
	assert_eq(replay.begin(residue_id).get("code"),&"gallery_record_unavailable")
	var alone := _alone()
	alone.fields.tier = "friend"
	assert_false(SIGNATURE.validate(alone).ok)
	var pair := {"entry_id":"ending.priscilla_lavinia.sweet","schema_version":1,"fields":{"pair_form":"love_sweet","ending_role":"pair_coda","ending_form":"deck_sweet","residue":false}}
	assert_true(SIGNATURE.validate(pair).ok)
	pair.fields.attitude = "neutral"
	assert_false(SIGNATURE.validate(pair).ok)

func test_public_record_titles_preserve_chinese_characters() -> void:
	var catalog := preload("res://scripts/ui/gallery/GalleryRecordCatalog.gd")
	assert_eq(catalog.TITLES.size(),13)
	for identity: String in catalog.TITLES:
		var caption: String = catalog.title(identity,"zh_CN")
		assert_false(caption.is_empty())
		assert_false(caption.contains("?"),"UTF-8 title must not be shell replacement characters")
		assert_ne(caption,catalog.title(identity,"en"))

func test_public_gallery_displays_archived_versions_without_a_replay_action() -> void:
	_record(_alone())
	_record(_alone("alone_dark_mode"))
	assert_true(ARCHIVE.ending(profile, "ending.alone","fixture:discovery").ok)
	var home := Button.new()
	add_child_autofree(home)
	var gallery: Control = preload("res://scenes/menu/GalleryScene.tscn").instantiate()
	assert_true(gallery.configure_title_host(home,null,profile).ok)
	assert_true(gallery.configure_replay(bridge).ok)
	add_child_autofree(gallery)
	gallery.open_in_title_host()
	assert_eq(gallery.get_node("%EndingTileGrid").get_child_count(),1)
	assert_eq(gallery.get_node("%EndingTileGrid").get_child(0).text,"A Quiet Morning")
	assert_eq(gallery._version_selector.item_count,2)
	assert_true(gallery._version_selector.visible)
	assert_false(gallery.get_node("%ReplayButton").visible)
	assert_eq(gallery.get_node("%ReplayButton").focus_mode, Control.FOCUS_NONE)
	var before: Dictionary = profile.get_profile_snapshot()
	gallery._version_selector.item_selected.emit(1)
	assert_eq(replay.begin(gallery._selected_signature_id()).code, &"gallery_record_unavailable")
	assert_true(gallery.close_for_title_host())
	assert_false(gallery.visible)
	assert_eq(profile.get_profile_snapshot(),before)

func _date(post: bool = false, pair: bool = false) -> Dictionary:
	var fields := {"pair_mode":"group", "pair_form":"love_sweet"} if pair else {
		"tier":"ambiguous", "tone":"sweet", "attitude":"neutral", "echo_ids":[]}
	if post:
		fields.merge({"board_result":"perfect", "perfect_reasons":["no_flag"]})
		if not pair: fields.merge({"relationship_outcome":"dark", "special_mine_phase":"detonated", "promotion_result":"none"})
	return {"entry_id": ("dating.group.priscilla_lavinia.day2." if pair else "dating.solo.lavinia.day2.") + ("post_challenge" if post else "pre_challenge"),
		"schema_version":1, "fields":fields}

func test_ending_versions_keep_first_witness_order_when_inspected() -> void:
	var oldest := _record(_alone())
	var newest := _record(_alone("alone_dark_mode"))
	assert_true(ARCHIVE.ending(profile, "ending.alone", "fixture:discovery").ok)
	var variants: Dictionary = replay.get_variants("ending.alone")
	assert_eq(variants.value.records[0].signature_id, newest)
	assert_eq(variants.value.records[1].signature_id, oldest)
	assert_eq(variants.value.chronology, {"first_witnessed": [oldest, newest], "legacy_unordered": []})
	var before: Dictionary = profile.get_profile_snapshot()
	assert_false(replay.begin(oldest).ok)
	assert_eq(profile.get_profile_snapshot(), before)
	assert_eq(replay.get_variants("ending.alone"), variants)

func test_gallery_index_keeps_distinct_dates_in_order_after_unlock() -> void:
	_record(_date())
	var other := _date()
	other.fields.tone = "dark"
	_record(other)
	_record(_date(true, true))
	_record(_alone())
	assert_true(replay.get_reached_entry_ids().is_empty())
	assert_true(ARCHIVE.ending(profile, "ending.alone", "fixture:index").ok)
	var ids: Array[String] = replay.get_reached_entry_ids()
	assert_eq(ids, [_date(true, true).entry_id, _date().entry_id])
	assert_eq(ids, replay.get_reached_entry_variants().value.entry_ids)
	ids.clear()
	assert_eq(replay.get_reached_entry_ids().size(), 2)

func test_date_versions_preserve_owner_order_and_filter_chronology_by_exact_entry() -> void:
	var first := _date()
	var second := first.duplicate(true)
	second.fields.tone = "dark"
	var signatures: Array[Dictionary] = [first, second]
	signatures.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(SIGNATURE.validate(a).value.signature_id) < str(SIGNATURE.validate(b).value.signature_id))
	var oldest := _record(signatures[0])
	_record(_date(true, true))
	var newest := _record(signatures[1])
	assert_true(ARCHIVE.ending(profile, "ending.alone", "fixture:discovery").ok)
	var variants: Dictionary = replay.get_reached_entry_variants(first.entry_id)
	assert_eq(variants.value.records.size(), 2)
	assert_eq(variants.value.records[0].signature_id, newest, "Gallery cannot re-sort authoritative chronology by hash")
	assert_eq(variants.value.records[1].signature_id, oldest)
	assert_eq(variants.value.chronology, {"first_witnessed": [oldest, newest], "legacy_unordered": []})
	variants.value.chronology.first_witnessed.clear()
	assert_eq(replay.get_reached_entry_variants(first.entry_id).value.chronology.first_witnessed, [oldest, newest])

func test_gallery_refresh_retains_selected_identity_when_a_newest_version_is_added() -> void:
	var selected := _record(_alone())
	assert_true(ARCHIVE.ending(profile, "ending.alone", "fixture:discovery").ok)
	var home := Button.new()
	add_child_autofree(home)
	var gallery: Control = preload("res://scenes/menu/GalleryScene.tscn").instantiate()
	assert_true(gallery.configure_title_host(home, null, profile).ok)
	assert_true(gallery.configure_replay(bridge).ok)
	add_child_autofree(gallery)
	gallery.open_in_title_host()
	assert_eq(gallery._selected_signature_id(), selected)
	var newest := _record(_alone("alone_dark_mode"))
	var before: Dictionary = profile.get_profile_snapshot()
	gallery._refresh_replay_selection()
	assert_eq(gallery._versions[0].signature_id, newest)
	assert_eq(gallery._selected_signature_id(), selected, "reprojection follows signature identity, not prior row index")
	assert_eq(gallery._selected_version, 1)
	assert_eq(profile.get_profile_snapshot(), before)

func test_public_gallery_includes_reached_date_stages_without_new_ending_discoveries() -> void:
	_record(_alone())
	var date_id := _record(_date())
	_record(_date(true))
	assert_true(ARCHIVE.ending(profile, "ending.alone", "fixture:discovery").ok)
	var home := Button.new()
	add_child_autofree(home)
	var gallery: Control = preload("res://scenes/menu/GalleryScene.tscn").instantiate()
	assert_true(gallery.configure_title_host(home, null, profile).ok)
	assert_true(gallery.configure_replay(bridge).ok)
	add_child_autofree(gallery)
	gallery.open_in_title_host()
	var selected: Button
	for tile: Button in gallery.get_node("%EndingTileGrid").get_children():
		assert_false(tile.text.contains("dating."))
		assert_false(tile.text.contains("signature"))
		if tile.get_meta(&"gallery_record_id") == "dating.solo.lavinia.day2.pre_challenge": selected = tile
	assert_not_null(selected)
	if selected == null: return
	selected.pressed.emit()
	profile.queries = 0
	gallery._refresh_replay_selection()
	assert_eq(profile.queries, 1)
	assert_eq(gallery._record_title_label.text, selected.text)
	assert_eq(gallery._versions[0].signature_id, date_id)
	assert_false(gallery.get_node("%ReplayButton").visible)
	assert_false(replay.begin(date_id).ok)
	assert_true(gallery.close_for_title_host())
	assert_false(replay.is_playing())
	assert_eq(profile.get_gallery_discovery_snapshot().value.ending_ids, ["ending.alone"])
