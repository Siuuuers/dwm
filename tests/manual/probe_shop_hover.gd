extends GutTest
## Production Desktop and ShopApp over a strict public-catalog provider. Art uses generated
## dimension fixtures, except the appearance-refresh case uses production procedural item art.

const DESKTOP := preload("res://scenes/desktop/ComputerDesktop.tscn")
const HOST := preload("res://scripts/domain/desktop/DesktopAppHostState.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const LOCALIZATION := preload("res://autoload/LocalizationManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const COPY := preload("res://scripts/ui/shop/ShopCopy.gd")
const SHOP_THEME := preload("res://scripts/ui/shop/ShopTheme.gd")
const BACKUP_THEME := preload("res://scripts/ui/backup/BackupTheme.gd")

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


class IsolatedDesktop extends "res://scripts/ui/ComputerDesktop.gd":
	func _configure_from_bootstrap() -> void:
		pass


class ContactsPort extends RefCounted:
	func get_projection(_friend_id: String, _primary: String = "en", _secondary: String = "") -> Dictionary:
		return {"ok":true,"value":{"friends":[],"group":{},"unread":{}}}
	func open_friend(_friend_id: String) -> Dictionary:
		return {"ok":false,"code":&"fixture_command_unavailable"}
	func reply_to_group(_choice_id: String) -> Dictionary:
		return {"ok":false,"code":&"fixture_command_unavailable"}


class CatalogProvider extends RefCounted:
	signal catalog_changed
	var rows: Array = []
	var failure_code := ""
	var calls: Array[String] = []
	var supportz_available := false
	var purchase_calls: Array[Dictionary] = []

	func get_catalog(locale: String) -> Dictionary:
		calls.append(locale)
		if not failure_code.is_empty():
			return {"ok":false,"code":StringName(failure_code),"value":[]}
		var value: Array = rows.duplicate(true)
		var copy_locale := locale.replace("-","_")
		for row: Dictionary in value:
			row.name = COPY.item_name(copy_locale,row.id)
		return {"ok":true,"code":&"ok","value":value}

	func can_purchase(item_id: String, quantity: int) -> Dictionary:
		return {"ok":supportz_available and item_id == "supportz" and quantity == 1}

	func purchase(item_id: String, quantity: int) -> Dictionary:
		purchase_calls.append({"id":item_id,"quantity":quantity})
		return {"ok":false,"code":&"fixture_purchase_not_authorized"}

class InvalidSignalProvider extends RefCounted:
	signal catalog_changed(_payload: Dictionary)
	func get_catalog(_locale: String) -> Dictionary:
		return {"ok":true,"code":&"ok","value":[]}


var _viewport: SubViewport
var _profile: Node
var _localization: Node
var _host: RefCounted
var _contacts: RefCounted
var _provider: CatalogProvider
var _accepted := 0
var _cancelled := 0


func before_each() -> void:
	_accepted = 0
	_cancelled = 0
	var files := FILES.new()
	_profile = PROFILE.new()
	add_child_autofree(_profile)
	assert_true(_profile.initialize(STORAGE.new("memory/shop-desktop/profile",files)).ok)
	_localization = LOCALIZATION.new()
	add_child_autofree(_localization)
	assert_true(_localization.initialize(_profile).ok)
	_host = HOST.new()
	_host.reset(3)
	_contacts = ContactsPort.new()
	_provider = CatalogProvider.new()
	_provider.rows = _valid_rows()
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1024,720)
	_viewport.handle_input_locally = true
	_viewport.gui_disable_input = false
	add_child_autofree(_viewport)


func _texture(width: int, height: int) -> ImageTexture:
	var image := Image.create(width,height,false,Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(image)


func _valid_rows() -> Array:
	var rows: Array = []
	var card_art := _texture(28,28)
	var inspector_art := _texture(56,56)
	for item_id: String in ORDER:
		if item_id == "supportz": continue
		var spec: Array = SPECS[item_id]
		rows.append({
			"id":item_id,"name":item_id.capitalize(),"description":"Public fixture description.",
			"unit_price":spec[0],"currency":spec[1],"available":true,
			"batchable":spec[2],"legal_max":1,
			"card_art":card_art,"inspector_art":inspector_art,
		})
	return rows


func _desktop_same_frame() -> Control:
	var desktop: Control = DESKTOP.instantiate()
	desktop.set_script(IsolatedDesktop)
	_viewport.add_child(desktop)
	assert_true(desktop.configure_contacts(_contacts,_localization,_profile,_host,3).ok)
	return desktop


func _desktop_on_tree() -> Control:
	var desktop := _desktop_same_frame()
	# Most owner-event tests isolate their signal boundary after startup settles.
	await get_tree().process_frame
	return desktop


func _configure_shop(desktop: Control) -> Dictionary:
	return desktop.configure_shop(_provider,_localization,_profile,_host,3)


func _open_shop(desktop: Control) -> Control:
	desktop.launcher_buttons[&"shop"].pressed.emit()
	var app: Control = desktop._cached_app_windows.get(&"shop") as Control
	assert_not_null(app)
	if app != null:
		assert_true(app.is_visible_in_tree())
		assert_eq(desktop._active_id,&"shop")
		assert_eq(_host.get_state().active_app_id,&"shop")
		assert_false(desktop.icon_grid.visible)
	return app


func _settle() -> void:
	for frame in 5:
		await get_tree().process_frame


func _tap(code: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		_viewport.push_input(event,true)
		await get_tree().process_frame


func _record(item_id: String) -> Dictionary:
	for row: Dictionary in _provider.rows:
		if row.id == item_id: return row
	return {}


func _ids(records: Array) -> Array:
	var result: Array = []
	for record: Dictionary in records:
		result.append(record.id)
	return result


func _accept_confirmation() -> void:
	_accepted += 1


func _cancel_confirmation() -> void:
	_cancelled += 1


var card_draws := 0

func count_draw() -> void:
	card_draws += 1

func test_browse_cards() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var desktop := await _desktop_on_tree()
	desktop.configure_clock(func(): return {"hour":12,"minute":34,"second":0})
	desktop.size = Vector2(800, 720)
	assert_true(_configure_shop(desktop).ok)
	var app := _open_shop(desktop)
	await _settle()
	for card: Button in app.cards.values():
		card.draw.connect(count_draw)
	var previous_point := Vector2.ZERO
	var catalog_calls: int = _provider.calls.size()
	for step in 48:
		var item := "inked_silk_string" if (step / 8) % 2 == 0 else "crystal_stutters"
		var card: Button = app.cards[item]
		var point := card.get_global_rect().get_center() + Vector2(step % 8 - 4, 0)
		var motion := InputEventMouseMotion.new()
		motion.relative = point - previous_point
		previous_point = point
		motion.position = point
		motion.global_position = point
		await RenderingServer.frame_post_draw
		card_draws = 0
		var start := Time.get_ticks_usec()
		_viewport.push_input(motion, true)
		var dispatch := Time.get_ticks_usec() - start
		await RenderingServer.frame_post_draw
		var frame := Time.get_ticks_usec() - start
		assert_eq(app.selected_id, item)
		assert_true(card.selected)
		assert_true(card._hover)
		assert_eq(app._name_label.text, COPY.item_name("en",item))
		assert_true(card.accessibility_name.contains(app._name_label.text))
		var first_draws := card_draws
		await RenderingServer.frame_post_draw
		var digest := ""
		if step < 16 and step % 8 == 7:
			var image := _viewport.get_texture().get_image()
			assert_false(image.is_invisible())
			digest = image.get_data().hex_encode().sha256_text()
		print("BROWSE ",JSON.stringify([step,item,dispatch,frame,first_draws,card_draws,digest]))
	assert_eq(_provider.calls.size(),catalog_calls)
	assert_true(_provider.purchase_calls.is_empty())
