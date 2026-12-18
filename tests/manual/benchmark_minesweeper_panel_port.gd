extends "res://tests/unit/test_minesweeper_panel_port.gd"


func test_repeated_active_panel_reads() -> void:
	var initial: Dictionary = port.pull()
	assert_true(initial.ok)
	if not initial.ok: return
	var active: Dictionary = port.dispatch("reveal", 0, initial.value.board.revision)
	assert_true(active.ok)
	if not active.ok: return
	for sample in 64:
		var start := Time.get_ticks_usec()
		var view: Dictionary = port.pull()
		var elapsed := Time.get_ticks_usec() - start
		assert_true(view == active)
		print("sample=%d us=%d sha256=%s" % [sample, elapsed, JSON.stringify(view).sha256_text()])
