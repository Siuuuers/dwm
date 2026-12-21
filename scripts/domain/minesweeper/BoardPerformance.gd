extends RefCounted

const VISITED := 255
const SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")

static func click_count(board: Dictionary) -> int:
	var clicks: int = board.actions.size() + 1
	for action: Dictionary in board.actions:
		if action.get("kind") != "set_flag": break
		if str(action.get("transaction_id", "")).begins_with(SCHEMA.DEBUG_CLEAR_PREFIX):
			clicks -= 1
	return clicks

static func foresight_percent(board: Dictionary) -> float:
	return float(three_bv(board)) / float(click_count(board)) * 100.0

static func display_percent(board: Dictionary) -> int:
	return floori(foresight_percent(board))

static func perfect_reasons(board: Dictionary) -> Array:
	if not bool(board.terminal) or str(board.outcome) != "cleared": return []
	var reasons: Array = []
	if three_bv(board) >= click_count(board):
		reasons.append("efficiency_gte_100")
	var flagged: bool = false
	for action: Dictionary in board.actions:
		if str(action.kind) == "set_flag" and bool(action.get("flagged", false)): flagged = true
	if not flagged: reasons.append("no_flag")
	return reasons

static func three_bv(board: Dictionary) -> int:
	var stride := int(board.width) + 2
	var padded := _bordered_counts(board)
	var steps: Array[int] = [-stride - 1, -stride, -stride + 1, -1, 1, stride - 1, stride, stride + 1]
	var openings := 0
	var stack: Array[int] = []
	var index := padded.find(0)
	while index >= 0:
		openings += 1
		stack.append(index)
		padded[index] = VISITED
		while not stack.is_empty():
			var cell: int = stack.pop_back()
			for step: int in steps:
				var neighbor := cell + step
				if padded[neighbor] == 0: stack.append(neighbor)
				padded[neighbor] = VISITED
		index = padded.find(0, index + 1)
	var isolated_numbers := padded.size() - padded.count(VISITED)
	return openings + isolated_numbers

static func _bordered_counts(board: Dictionary) -> PackedByteArray:
	var width: int = int(board.width)
	var height: int = int(board.height)
	var cells := PackedByteArray(board.adjacency_counts)
	for mine: int in board.mine_indices:
		cells[mine] = VISITED
	var border := PackedByteArray()
	border.resize(width + 2)
	border.fill(VISITED)
	var padded := border.duplicate()
	for row in height:
		padded.append(VISITED)
		padded.append_array(cells.slice(row * width, (row + 1) * width))
		padded.append(VISITED)
	padded.append_array(border)
	return padded
