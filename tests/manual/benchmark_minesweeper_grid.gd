extends GutTest
## Use the same Godot 4.6.3 debug editor and isolated GUT root on both revisions.
## Sample zero warms the mounted grid. Timings exclude rendering and board generation.
const GRID := preload("res://scripts/ui/minesweeper/MinesweeperGrid.gd")
const FREEZE := preload("res://scripts/domain/ReadOnlyData.gd")

func _board(width: int, revision: int) -> Dictionary:
	var cells := []
	for index in width * width:
		var flagged := index == 1 and revision == 1
		var revealed := index % 4 == 0
		cells.append({
			"index": index, "face": "revealed" if revealed else "covered",
			"mark": "flag" if flagged else "none", "number": 1 if revealed else 0,
			"bracketed": false, "inspectable": true, "pressable": not revealed,
			"actions": [] if revealed else (["unflag"] if flagged else ["reveal", "flag"]),
		})
	var board := {"width": width, "height": width, "revision": revision,
		"mine_estimate": 10 - revision, "terminal": false, "custody": false, "cells": cells}
	FREEZE.freeze(board)
	return board

func test_mounted_grid_updates() -> void:
	_measure(false)

func test_repeated_frozen_grid_updates() -> void:
	_measure(true)

func _measure(repeat_board: bool) -> void:
	var grid := GRID.new()
	add_child_autofree(grid)
	assert_true(grid.configure())
	for width: int in [8, 16, 22]:
		var boards := [_board(width, 0), _board(width, 1)]
		assert_true(grid.present(boards[0]))
		for sample in 11:
			var validation := 0
			var presentation := 0
			for iteration in 15:
				var board: Dictionary = boards[0 if repeat_board else iteration % 2]
				var start := Time.get_ticks_usec()
				var valid := grid.can_present(board)
				var mid := Time.get_ticks_usec()
				var applied := grid.present(board)
				var end := Time.get_ticks_usec()
				validation += mid - start
				presentation += end - mid
				assert_true(valid and applied)
				assert_eq(grid.cell_nodes[1].public_cell.mark, board.cells[1].mark)
			print("width=%d sample=%d updates=15 validate_us=%d present_us=%d" % [
				width, sample, validation, presentation])
