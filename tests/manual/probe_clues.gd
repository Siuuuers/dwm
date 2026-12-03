extends "res://addons/gut/test.gd"

const BOARD := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")

func reference(mines: Dictionary, width: int, height: int) -> Array[int]:
	var result: Array[int] = []
	for index in width * height:
		var count := 0
		if not mines.has(index):
			for other: int in BOARD.neighbors(index, width, height):
				if mines.has(other): count += 1
		result.append(count)
	return result

func test_small_layouts() -> void:
	for width: int in [1, 2, 3]:
		for height: int in [1, 2, 3]:
			for bits: int in 1 << (width * height):
				var mines := {}
				for index in width * height:
					if bits & (1 << index): mines[index] = true
				assert_eq(BOARD.adjacency_counts(mines, width, height), reference(mines, width, height))

func test_timed_layouts() -> void:
	for size: Vector2i in [Vector2i(9,9), Vector2i(18,18), Vector2i(30,16)]:
		var mines := {}
		for index in size.x * size.y:
			if (index * 37) % 101 < 21: mines[index] = true
		var expected := reference(mines, size.x, size.y)
		assert_eq(BOARD.adjacency_counts(mines, size.x, size.y),expected)
		var last: Array[int]
		var start := Time.get_ticks_usec()
		for i: int in 500:
			last = BOARD.adjacency_counts(mines, size.x, size.y)
		var elapsed := Time.get_ticks_usec() - start
		assert_eq(last, expected)
		print("CLUES ",JSON.stringify({"width":size.x,"height":size.y,"mines":mines.size(),"calls":500,"elapsed_us":elapsed}))
