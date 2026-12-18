extends "res://addons/gut/test.gd"

const CELL := preload("res://scripts/ui/minesweeper/MinesweeperCell.gd")
const MS_THEME := preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd")

func _cell(large: bool = false, palette: StringName = &"after_hours") -> Control:
	var cell: Control = CELL.new()
	add_child_autofree(cell)
	assert_true(cell.configure("en",100,large,palette))
	return cell

func _public(overrides: Dictionary = {}) -> Dictionary:
	var value := {"index":0,"face":"covered","mark":"none","number":0,"bracketed":false,"inspectable":true,"pressable":true,"actions":["reveal","flag"]}
	value.merge(overrides,true)
	return value

func test_fixed_geometry_and_inert_grid_owned_input() -> void:
	var ordinary := _cell()
	var large := _cell(true)
	assert_eq(ordinary.size,Vector2(48,48))
	assert_eq(ordinary._aperture(),Rect2(12,12,24,24))
	assert_eq(large.size,Vector2(64,64))
	assert_eq(large._aperture(),Rect2(16,16,32,32))
	assert_eq(ordinary.mouse_filter,Control.MOUSE_FILTER_IGNORE)
	assert_eq(ordinary.focus_mode,Control.FOCUS_NONE)
	assert_true(ordinary.configure("en",150,false))
	assert_eq(ordinary.size,Vector2(48,48),"Text scale never changes cell geometry.")
	assert_eq(ordinary._numeral_font_size(),36,"Numerals retain the configured 150-percent preset without shrinking to the aperture.")

func test_exact_public_shape_and_contradictions_refuse_atomically() -> void:
	var cell := _cell()
	assert_true(cell.present(_public({"mark":"flag","bracketed":true,"actions":["unflag"]})))
	var retained: Dictionary = cell.public_cell
	for invalid: Dictionary in [
		_public({"private_mine":true}), _public({"face":"covered","number":2}), _public({"actions":["unflag"]}),
		_public({"face":"revealed","mark":"flag"}), _public({"face":"revealed","number":0,"pressable":true}),
		_public({"inspectable":false,"pressable":true}), _public({"mark":"mine","pressable":true}),
	]:
		assert_false(cell.present(invalid))
		assert_eq(cell.public_cell,retained)

func test_private_field_cannot_replace_any_required_cell_field() -> void:
	var valid := _public()
	assert_true(CELL.validate(valid))
	for key: String in valid:
		var replaced := valid.duplicate()
		replaced.private_mine = replaced[key]
		replaced.erase(key)
		assert_false(CELL.validate(replaced), key)

func test_unrecognized_names_and_misplaced_terminal_marks_are_refused() -> void:
	for overrides: Dictionary in [
		{"face":"unknown","actions":[],"pressable":false},
		{"mark":"unknown","actions":[],"pressable":false},
		{"face":"revealed","mark":"unknown","actions":[],"pressable":false},
		{"actions":["unknown"]}, {"actions":[&"reveal"]}, {"actions":["flag","reveal"]},
		{"mark":"correct_flag","bracketed":true,"actions":[],"pressable":false},
		{"mark":"marked_flag","bracketed":true,"actions":["activate"]},
		{"face":"revealed","mark":"marked_mine","number":1,"actions":["activate"]},
	]:
		assert_false(CELL.validate(_public(overrides)), str(overrides))
	var missing := _public()
	missing.erase("bracketed")
	missing.private_mine = false
	assert_false(CELL.validate(missing))

func test_closed_visible_alphabet_accepts_lawful_forms() -> void:
	var cell := _cell()
	for public: Dictionary in [
		_public(), _public({"actions":["flag"]}), _public({"bracketed":true,"actions":["reveal","flag"]}),
		_public({"bracketed":true,"actions":["flag"]}), _public({"mark":"flag","actions":["unflag"]}), _public({"bracketed":true,"actions":["reveal"]}), _public({"mark":"flag","bracketed":true,"actions":["unflag"]}),
		_public({"face":"revealed","pressable":false,"actions":[]}), _public({"face":"revealed","number":8,"actions":["chord"]}),
		_public({"face":"revealed","mark":"mine","pressable":false,"actions":[]}), _public({"face":"revealed","mark":"exploded","pressable":false,"actions":[]}),
		_public({"mark":"correct_flag","pressable":false,"actions":[]}), _public({"mark":"incorrect_flag","pressable":false,"actions":[]}),
		_public({"face":"revealed","mark":"marked_mine","actions":["activate"]}), _public({"mark":"marked_flag","actions":["activate"]}),
	]: assert_true(cell.present(public),str(public))

func test_contact_gates_and_press_supersedes_hover() -> void:
	var cell := _cell()
	assert_true(cell.present(_public()))
	cell.set_contact(true,true,true)
	assert_true(cell.focused)
	assert_true(cell.pressed)
	assert_false(cell.hovered)
	assert_true(cell.present(_public({"inspectable":false,"pressable":false,"actions":[]})))
	cell.set_contact(true,true,true)
	assert_false(cell.focused)
	assert_false(cell.hovered)
	assert_false(cell.pressed)

func test_palette_roles_and_invalid_configuration_are_atomic() -> void:
	var cell := _cell(false,&"midnight")
	var retained_theme: Theme = cell.theme
	assert_eq(cell.get_theme_color("habitat","Minesweeper"),Color("0d1514"))
	assert_eq(cell.get_theme_color("controlled_face","Minesweeper"),Color("14201d"))
	assert_eq(cell.get_theme_color("paper","Minesweeper"),Color("c3baa3"))
	assert_eq(cell.get_theme_color("dark_focus_inner","Minesweeper"),Color("a9935f"))
	assert_eq(cell.get_theme_color("paper_focus_inner","Minesweeper"),Color("644000"))
	assert_false(cell.configure("en",100,false,&"unsupported"))
	assert_same(cell.theme,retained_theme)
	assert_null(MS_THEME.build("unknown",100,&"after_hours"))

func test_accessibility_exposes_only_current_public_mark_and_number() -> void:
	var cell := _cell()
	assert_true(cell.present(_public({"face":"revealed","number":3,"pressable":false,"actions":[],"index":47})))
	assert_eq(cell.accessibility_name,"3")
	assert_false(cell.accessibility_name.contains("47"))
	assert_true(cell.present(_public({"mark":"flag","bracketed":true,"actions":["unflag"],"index":99})))
	assert_eq(cell.accessibility_name,"Flag")
	assert_true(cell.configure("zh-HK",100,false))
	assert_eq(cell.accessibility_name,"旗幟","A retained public cell refreshes accessibility copy after locale change.")

func test_provisional_glyph_geometry_uses_whole_native_pixels_inside_aperture() -> void:
	var cell := _cell()
	for large: bool in [false,true]:
		assert_true(cell.configure("en",100,large))
		var aperture: Rect2 = cell._aperture()
		for rect: Rect2 in [Rect2(1,1,(16 if large else 12)-2,(16 if large else 12)-2),Rect2(3,3,(16 if large else 12)-6,(16 if large else 12)-6)]:
			var logical: Rect2 = cell._native_rect(aperture,rect)
			assert_true(aperture.encloses(logical))
			assert_eq(logical.position,logical.position.round())
			assert_eq(logical.size,logical.size.round())

func test_equal_presentation_retains_the_new_cell_and_mutable_updates_refresh_its_label() -> void:
	var cell := _cell()
	var original := _public()
	original.make_read_only()
	assert_true(cell.present(original))
	var replacement := _public()
	assert_true(cell.present(replacement))
	assert_same(cell.public_cell, replacement)
	replacement.mark = "flag"
	replacement.actions = ["unflag"]
	assert_true(cell.present(replacement))
	assert_eq(cell.accessibility_name, "Flag")


func test_equal_frozen_cell_keeps_contact_until_permissions_change() -> void:
	var cell := _cell()
	var original := _public()
	original.make_read_only()
	assert_true(cell.present(original))
	cell.set_contact(true, false, true)
	var replacement := _public()
	replacement.make_read_only()
	assert_true(cell.present(replacement))
	assert_same(cell.public_cell, replacement)
	assert_true(cell.focused)
	assert_true(cell.pressed)
	assert_true(cell.present(_public({"inspectable":false,"pressable":false,"actions":[]})))
	assert_false(cell.focused)
	assert_false(cell.pressed)
