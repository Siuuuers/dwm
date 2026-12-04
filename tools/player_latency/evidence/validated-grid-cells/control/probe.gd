extends SceneTree

const Grid := preload("res://scripts/ui/minesweeper/MinesweeperGrid.gd")

func _initialize() -> void:
	call_deferred("run")

func board(step: int, mode: String) -> Dictionary:
	var cells := []
	for index in 256:
		var marked: bool = index <= step
		var actions := ["unflag"] if marked else ["reveal","flag"]
		var cell := {"index":index,"face":"covered","mark":"flag" if marked else "none","number":0,
				"bracketed":false,"inspectable":true,"pressable":true,"actions":actions}
		if mode == "frozen": actions.make_read_only()
		if mode != "mutable": cell.make_read_only()
		cells.append(cell)
	var result := {"width":16,"height":16,"revision":step+2,"mine_estimate":40-step-1,"terminal":false,"custody":false,"cells":cells}
	if mode != "mutable":
		cells.make_read_only()
		result.make_read_only()
	return result

func run() -> void:
	for mode: String in ["mutable","shallow","frozen"]:
		var grid: Control = Grid.new()
		root.add_child(grid)
		if not grid.configure() or not grid.present(board(-1,mode)):
			quit(1)
			return
		var times := []
		for index in 32:
			var value := board(index,mode)
			var start := Time.get_ticks_usec()
			var valid: bool = grid.can_present(value) and grid.present(value)
			times.append(Time.get_ticks_usec()-start)
			if not valid or grid.projection != value or grid.cell_nodes[index].accessibility_name != "Flag":
				quit(2)
				return
		grid.free()
		print("GRID_CONTROL ",mode," ",JSON.stringify(times))
	quit(0)
