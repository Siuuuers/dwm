extends SceneTree

const CELL := preload("res://scripts/ui/minesweeper/MinesweeperCell.gd")
const ZOOM := [0.375,0.5,0.625,0.75,0.875,1.0,1.125,1.25,1.5,1.75,2.0]
const MARKS := ["flag","correct_flag","incorrect_flag","marked_flag"]

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(768, 580)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var board := Node2D.new()
	vp.add_child(board)
	var hashes := {}
	for large in [false,true]:
		for index in 16:
			var cell: Control = CELL.new()
			board.add_child(cell)
			var palette: StringName = &"midnight" if index%2 else &"after_hours"
			var contrast := index%4>=2
			var mark: String = MARKS[index/4]
			var actions := ["unflag"] if mark=="flag" else (["activate"] if mark=="marked_flag" else [])
			var value := {"index":index,"face":"covered","mark":mark,"number":0,"bracketed":mark=="flag","inspectable":true,"pressable":not actions.is_empty(),"actions":actions}
			if not cell.configure("en",125,large,palette,contrast) or not cell.present(value):
				quit(42)
				return
			cell.position=Vector2(65*(index%4),65*(index/4))
		for zoom: float in ZOOM:
			board.scale = Vector2.ONE * zoom
			for phase in [Vector2.ZERO,Vector2(0.25,0.75),Vector2(0.5,0.5)]:
				board.position = Vector2(11,13) + phase
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var key := "%s/%s/%s" % [large,zoom,phase]
				hashes[key] = vp.get_texture().get_image().get_data().hex_encode().sha256_text()
		for cell in board.get_children(): cell.free()
	var out := FileAccess.open(OS.get_environment("DWM_ZOOM_OUTPUT"),FileAccess.WRITE)
	out.store_string(JSON.stringify(hashes))
	out.close()
	quit(0)
