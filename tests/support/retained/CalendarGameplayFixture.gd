extends RefCounted
## Calendar-world fields for retained condition, effect and Shop diagnostics.

const GAME := preload("res://autoload/GameState.gd")

static func capture(game: Node) -> Dictionary:
	var out: Dictionary = {}
	for key in GAME._SAVE_WHITELIST:
		var v = game.get(key)
		if v == null:
			continue
		if v is Dictionary or v is Array:
			out[key] = v.duplicate()
		else:
			out[key] = v
	return out


static func apply(game: Node, data: Dictionary) -> Dictionary:
	for key in GAME._SAVE_WHITELIST:
		if not data.has(key):
			continue
		var v = data[key]
		if v == null:
			continue
		if key == "day":
			game._lifecycle_set_playing_day(clampi(int(v), 1, 7))
		elif key == "minesweeper_round_floor":
			game.minesweeper_round_floor = clampi(int(v), GAME.MINESWEEPER_ROUND_FLOOR_MIN, GAME.MINESWEEPER_ROUND_FLOOR_MAX)
		elif key == "minesweeper_rounds_left":
			game.minesweeper_rounds_left = clampi(int(v), -3, GAME.MINESWEEPER_ROUND_CAP)
		elif key in GAME._TYPED_STRING_ARRAY_KEYS:
			var typed: Array[String] = []
			if v is Array:
				for item in v:
					typed.append(str(item))
			game.set(key, typed)
		elif v is Dictionary or v is Array:
			game.set(key, v.duplicate())
		else:
			game.set(key, v)
	game.emit_signal("save_relevant_state_changed")
	return {"ok": true}
