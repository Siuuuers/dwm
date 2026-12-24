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
	var width := int(board.width)
	var height := int(board.height)
	var cells := PackedByteArray(board.adjacency_counts)
	for mine: int in board.mine_indices:
		cells[mine] = VISITED
	var rows := SCHEMA.neighbor_rows(width, height)
	var openings := 0
	var stack: Array[int] = []
	var index := cells.find(0)
	while index >= 0:
		openings += 1
		stack.append(index)
		cells[index] = VISITED
		while not stack.is_empty():
			var cell: int = stack.pop_back()
			var nearby: Array[int] = rows[cell] if not rows.is_empty() else SCHEMA.neighbors(cell, width, height)
			for neighbor in nearby:
				if cells[neighbor] == 0: stack.append(neighbor)
				cells[neighbor] = VISITED
		index = cells.find(0, index + 1)
	return openings + cells.size() - cells.count(VISITED)
