extends SceneTree

const SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
const KERNEL := preload("res://scripts/domain/minesweeper/MinesweeperGeneratorKernel.gd")


func _initialize() -> void:
	for width: int in [8, 16, 18, 22]:
		var baseline := OS.get_static_memory_usage()
		var first := Time.get_ticks_usec()
		var rows := SCHEMA.neighbor_rows(width, width)
		var elapsed := Time.get_ticks_usec() - first
		var allocated := OS.get_static_memory_usage() - baseline
		if rows.size() != width * width or not is_same(rows, SCHEMA.neighbor_rows(width, width)):
			push_error("Missing or rebuilt neighbor rows")
			quit(1)
			return
		print("width=%d rows_us=%d rows_bytes=%d" % [width, elapsed, allocated])
		for sample in 7:
			var start := Time.get_ticks_usec()
			for i in 3000:
				KERNEL.placement_pool(i % (width * width), true, width, width)
			print("width=%d sample=%d us=%d" % [width, sample, Time.get_ticks_usec() - start])
		var pool := KERNEL.placement_pool(0, true, width, width)
		var copies := []
		copies.resize(200)
		var before := OS.get_static_memory_usage()
		for i in copies.size():
			var retry := pool.duplicate()
			retry[0] = i
			copies[i] = retry
		var retained := OS.get_static_memory_usage() - before
		if pool.size() != width * width - 4 or pool[0] != 2 or retained <= 0:
			push_error("Invalid placement pool or memory reading")
			quit(1)
			return
		for i in copies.size():
			if copies[i][0] != i:
				push_error("Retry changed another pool")
				quit(1)
				return
		print("width=%d cells=%d bytes_per_retry=%.2f" % [width, pool.size(), float(retained) / copies.size()])
	_finish.call_deferred()


func _finish() -> void:
	await root.get_node("ApplicationBootstrap").request_quit()
